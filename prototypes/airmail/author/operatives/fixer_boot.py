"""Fit the v158 boot skin to its rigid heel and flexible forefoot."""
import numpy as np
from scipy.spatial.transform import Rotation

from ground_stride import SoleFrame
from motion_rig import AXES
from stride import Rig


def ramp(value):
    t = np.clip(value, 0., 1.)
    return t*t*(3.-2.*t)


def fit_boots(asset):
    mesh = next(m for m in asset.doc["meshes"] if m.get("name") == "Fixer uniform and protected face")
    if mesh.get("extras", {}).get("heelSkinFit") == 1:
        return
    node = next(n for n in asset.nodes if "mesh" in n and asset.doc["meshes"][n["mesh"]] is mesh)
    skin = asset.doc["skins"][node["skin"]]
    names = [asset.nodes[j]["name"] for j in skin["joints"]]
    inverse = asset.array(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    centres = np.linalg.inv(inverse)[:, :3, 3]
    for primitive in mesh["primitives"]:
        attr = primitive["attributes"]
        vertices = asset.array(attr["POSITION"])
        slots = asset.array_view(attr["JOINTS_0"])
        weights = asset.array_view(attr["WEIGHTS_0"])
        for side in ("Left", "Right"):
            shin, foot, toe = (names.index(side+n) for n in ("LowerLeg", "Foot", "Toes"))
            influence = (np.isin(slots, (shin, foot, toe))*weights).sum(1)
            cuff = centres[foot, 1]+.065
            select = (influence > .60) & (vertices[:, 1] < cuff)
            points = vertices[select]
            # The sole bends at the ball. Only the soft upper and collar can
            # follow the shin. Let the original cuff flow into the trousers.
            along = centres[toe]-centres[foot]
            along[1] = 0.
            along /= np.linalg.norm(along)
            ball = ramp(((points-centres[toe]) @ along+.025)/.070)
            fit = ramp((cuff-points[:, 1])/.080)
            dense = np.zeros((len(points), len(names)))
            np.add.at(dense, (np.arange(len(points))[:, None], slots[select]), weights[select])
            dense *= (1.-fit[:, None])
            dense[:, foot] += fit*(1.-ball)
            dense[:, toe] += fit*ball
            strongest = np.argsort(-dense, axis=1, kind="stable")[:, :4]
            used = np.take_along_axis(dense, strongest, axis=1)
            slots[select] = strongest
            weights[select] = used/used.sum(1)[:, None]
    mesh.setdefault("extras", {})["heelSkinFit"] = 1


def fit_standing_pose(asset):
    """Give the stationary take and the gestures built on it two planted heels."""
    clip = asset.clips["idle"]
    if clip.get("extras", {}).get("heelsPlanted") == 1:
        return
    rig = Rig(asset,"fixer")
    soles = [SoleFrame(rig,i) for i in range(2)]
    headings = np.deg2rad([7.,-7.])
    targets, reach = [], []
    for chain,shoe,yaw in zip(rig.legs,soles,headings):
        a,b,c = chain
        target = rig.idle.xyz[c].copy()
        target[1] = .002-shoe.points(0.,0.,yaw)[:,1].min()
        targets.append(target)
        lengths = np.linalg.norm(rig.idle.xyz[[a,b]]-rig.idle.xyz[[b,c]],axis=1)
        reach.append(np.dot(lengths,lengths)+2.*np.prod(lengths)*np.cos(np.deg2rad(9.)))
    tracks = asset.tracks("idle")
    times = np.unique(np.concatenate([t for t,_ in tracks.values()]))
    poses = []
    for t in times:
        p = asset.pose("idle",t)
        drop = 0.
        for chain,target,cap in zip(rig.legs,targets,reach):
            dx,dy,dz = p.xyz[chain[0]]-target
            drop = max(drop,dy-np.sqrt(max(.01,cap-dx*dx-dz*dz)))
        p.move(rig.hip,-drop*AXES[1])
        for chain,shoe,target,yaw in zip(rig.legs,soles,targets,headings):
            p.limb(chain,target,AXES[2])
            shoe.orient(p,0.,0.,yaw)
        poses.append(p)
    channels = {(c["target"]["node"],c["target"]["path"]): c for c in clip["channels"]}
    changed = [(joint,"rotation") for chain,shoe in zip(rig.legs,soles) for joint in (*chain,shoe.toe)]
    changed.append((rig.hip,"translation"))
    time_index = asset.put(times,"SCALAR")
    for joint, path in changed:
        if path=="rotation":
            values = Rotation.from_matrix([p.rot[joint] for p in poses]).as_quat()
            for i in range(1,len(values)):
                if values[i] @ values[i-1]<0.:
                    values[i] *= -1.
            output = asset.put(values,"VEC4")
        else:
            output = asset.put([p.pos[joint] for p in poses],"VEC3")
        sampler = len(clip["samplers"])
        clip["samplers"].append({"input":time_index,"output":output})
        channel = channels.get((joint,path))
        if channel is None:
            channel = {"target":{"node":joint,"path":path}}
            clip["channels"].append(channel)
        channel["sampler"] = sampler
    clip.setdefault("extras",{})["heelsPlanted"] = 1
    # This corrected idle belongs to the source rig. Subsequent bakes truncate
    # only the generated locomotion, leaving these source channels addressable.
    for key in ("accessors","bufferViews"):
        asset.base[key] = len(asset.doc[key])
    asset.base["length"] = len(asset.bin)
    asset.lookup.pop("idle")
