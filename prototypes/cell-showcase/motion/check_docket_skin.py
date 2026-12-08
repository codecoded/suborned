"""Check actual deformed arms against their wearer's body in every dispatch frame."""
import json
from pathlib import Path
import sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# The torso mesh is open at its armholes. A nearest normal alone mistakes the
# back of these openings for the inside of a coat. Require multiple exit rays.
RAYS=[Vector(v).normalized() for v in [(1,.075,.11),(-1,.109,-.071),(.041,-.067,.98),(-.092,.083,-1),(.025,-.99,-.02)]]
FINGERS=("Hand","Index","Middle","Ring","Thumb","Little")


def region(name):
    if "Leg" in name or name.endswith("Shoulder") or name in ("Hips","Spine","Spine1","Spine2","Chest","Neck","Head","Extra_12"):
        return "body"
    for side in ("Left","Right"):
        if not name.startswith(side): continue
        part=name[len(side):]
        if part in ("Arm","UpperArm"): return "upper sleeve"
        if part in ("ForeArm","LowerArm"): return "forearm"
        if part.startswith(FINGERS): return "hand"
    return ""


def check_actor(folder, actor, frames, fps):
    name=actor["name"]
    def read(suffix, kind="<f4"):
        return np.fromfile(folder/(name+"."+suffix),dtype=kind)
    rest=read("positions").reshape(-1,3)
    faces=read("triangles","<i4").reshape(-1,3)
    bones=actor["bones"]
    slots=read("joints","<i4").reshape(len(rest),-1)
    weights=read("weights").reshape(slots.shape)
    weights/=np.maximum(weights.sum(1,keepdims=True),1.e-9)
    labels=np.array([region(j) for j in bones])[slots[np.arange(len(rest)),weights.argmax(1)]]
    # All three corners must belong to the receiver. Fingers may reach ear
    # height, but cannot reach the crown of the head or shoes in this study.
    surface=faces[(labels[faces]=="body").all(1)&(rest[faces,1].min(1)<1.70)&(rest[faces,1].max(1)>.42)]
    ids, local=np.unique(surface,return_inverse=True)
    clockwise=local.reshape(-1,3)[:,::-1].tolist()
    def body_tree(vertices):
        return BVHTree.FromPolygons(vertices[ids].tolist(),clockwise,all_triangles=True)
    bind_tree=body_tree(rest)
    # An armhole is sewn to the shoulder. Test the separate moving sleeve below
    # it, the forearm and every digit, and weld duplicate probes on UV seams.
    cut=1.41 if "RightUpperArm" in bones else 1.284
    arm=np.isin(labels,["forearm","hand"])|((labels=="upper sleeve")&(rest[:,1]<cut))
    arm_ids=np.flatnonzero(arm)
    _,unique=np.unique(rest[arm_ids].round(5),axis=0,return_index=True)
    probes=[v for v in arm_ids[unique] if bind_tree.find_nearest(rest[v])[3]>.018]
    if not all(np.any(labels[probes]==part) for part in ("upper sleeve","forearm","hand")):
        raise ValueError(f"No probe coverage for {name}")
    # Only skin the vertices the audit reads. The close-up Fixer's hair and
    # most facial geometry can be skipped without changing any probe position.
    needed=np.union1d(ids,probes)
    influences=[]
    for joint in range(len(bones)):
        w=(weights[needed]*(slots[needed]==joint)).sum(1)
        active=w>0
        if active.any(): influences.append((joint,needed[active],w[active,None]))
    n=actor["morphs"]
    deltas=[read("shape"+str(i)).reshape(-1,3)-rest for i in range(n)]
    rows=read("pose").reshape(frames,len(bones)*12+n)
    if not np.isfinite(rows).all(): raise ValueError(f"Invalid joint pose for {name}")
    worst={part:(0.,0) for part in ["upper sleeve","forearm","hand"]}
    for frame,row in enumerate(rows):
        matrices=row[:len(bones)*12].reshape(-1,4,3)
        v=rest.copy()
        for amount,delta in zip(row[len(bones)*12:],deltas):
            if amount: v+=amount*delta
        posed=np.zeros_like(v)
        for joint,ix,w in influences:
            m=matrices[joint]
            posed[ix]+=(v[ix]@m[:3]+m[3])*w
        tree=body_tree(posed)
        for i in probes:
            point=Vector(posed[i])
            near,normal,_,depth=tree.find_nearest(point)
            kind=labels[i]
            if depth<=max(.001,worst[kind][0]) or (point-near).dot(normal)>-.001: continue
            exits=0
            for ray in RAYS:
                hit,norm,_,_=tree.ray_cast(point,ray,.70)
                if hit is not None and norm.dot(ray)>.0001: exits+=1
            if exits>=3: worst[kind]=(depth,frame)
    report=", ".join(f"{k} {depth*1000:.1f} mm at {f/fps:.2f}s" for k,(depth,f) in worst.items())
    print(f"{name}: {report}",flush=True)
    return max(v[0] for v in worst.values())


def main():
    folder=Path(sys.argv[sys.argv.index("--")+1])
    setup=json.loads((folder/"cast.json").read_text())
    peaks=[check_actor(folder,actor,setup["frames"],setup["fps"]) for actor in setup["actors"]]
    if max(peaks)>.005:
        raise ValueError(f"A moving arm penetrates its wearer by {1000*max(peaks):.1f} mm")
    print(f"ARM CLEARANCE PASS · {len(peaks)} characters, {setup['frames']} poses each")


if __name__=="__main__":
    main()
