"""Fit the action-study takes to staged copies of the shipping operatives."""
import json
from pathlib import Path
import re
import sys

import numpy as np
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "airmail/author/operatives"))
from motion_rig import AXES, Asset, align, turn, unit
from stride import Rig

SET = json.loads((HERE / "contacts.json").read_text())
TAKES = ("drive", "seated", "in_cover", "low_hold", "enter_car", "exit_car", "sit_down", "stand_up",
         "take_cover", "leave_cover", "low_enter", "low_leave")
CHAIR = ("sit_down", "seated", "stand_up")
CAR = ("enter_car", "drive", "exit_car")
COVER = ("take_cover","in_cover","leave_cover","low_enter","low_hold","low_leave")
X, Y, Z = AXES


def ease(a, b, t):
    s = np.clip((t-a)/(b-a), 0., 1.)
    return s*s*(3.-2.*s)


def blend(a, b, weight):
    """Blend local joint transforms, taking the short quaternion path."""
    qa, qb = (Rotation.from_matrix(p.rot).as_quat() for p in (a,b))
    qb[(qa*qb).sum(axis=1) < 0] *= -1
    return type(a)(a.asset, a.pos*(1-weight)+b.pos*weight,
                   Rotation.from_quat(qa*(1-weight)+qb*weight).as_matrix(), a.scale.copy())


def donor_name(name):
    if name == "Chest":
        return "Spine2"
    pieces = re.fullmatch(r"(Left|Right)(.*)", name)
    if not pieces:
        return name
    side, limb = pieces.groups()
    digit = re.fullmatch(r"(Thumb|Index|Middle|Ring|Little)(Proximal|Intermediate|Distal)", limb)
    if digit:
        joint = ("Proximal", "Intermediate", "Distal").index(digit[2])+1
        limb = f"Hand{digit[1].replace('Little','Pinky')}{joint}"
    else:
        limb = {"UpperArm":"Arm", "LowerArm":"ForeArm", "UpperLeg":"UpLeg",
                "LowerLeg":"Leg", "Toes":"ToeBase"}.get(limb,limb)
    return side+limb


def palm_basis(wrist, index, little):
    across = unit(index-little)
    forward = unit((index+little)*.5-wrist)
    normal = unit(np.cross(across, forward))
    return np.column_stack((across, np.cross(normal,across), normal))


class FittedTake:
    def __init__(self, rig, data, action):
        self.rig, self.action = rig, action
        asset = rig.asset
        self.bind = asset.pose(None)
        names = list(data["names"])
        self.joints = {names.index(donor_name(asset.nodes[j]["name"])):j for j in asset.joints
                       if donor_name(asset.nodes[j]["name"]) in names}
        rest = data[action+"_rest"]
        self.rest = rest
        self.hips = data[action+"_hip"]
        raw = data[action+"_rot"]
        self.rotation = Rotation.from_quat(raw.reshape(-1,4)).as_matrix().reshape(*raw.shape[:2],3,3)
        self.yaw = turn(Y, {"take_cover":np.pi, "leave_cover":np.deg2rad(-73.), "low_enter":np.pi,
                            "low_leave":np.pi, "enter_car":-np.pi/2}.get(action,0.))
        self.scale = np.linalg.norm(self.bind.xyz[rig.hip]-self.bind.xyz[rig.legs[0][2]])/np.linalg.norm(rest[0]-rest[names.index("LeftFoot")])
        self.axes = {}
        self.height = rig.idle.xyz[rig.hip,1]
        self.hold = rig.asset.pose("stride_walk_armed",.18) if action in COVER else None
        for k,j in self.joints.items():
            self.axes[j] = (k, self.bind.basis[j])
        for side in ("Left", "Right"):
            def key(part):
                return names.index(side+part)
            for a,b in (("Shoulder","Arm"),("Arm","ForeArm"),("ForeArm","Hand"),
                        ("UpLeg","Leg"),("Leg","Foot"),("Foot","ToeBase")):
                k, end = key(a), key(b)
                j, child = self.joints[k], self.joints[end]
                correction = align(self.bind.xyz[child]-self.bind.xyz[j],rest[end]-rest[k])
                self.axes[j] = (k, correction @ self.bind.basis[j])
            palm = [key(s) for s in ("Hand","HandIndex1","HandPinky1")]
            rest_palm = palm_basis(*rest[palm])
            bind_palm = palm_basis(*self.bind.xyz[[self.joints[k] for k in palm]])
            for k,j in self.joints.items():
                if names[k].startswith(side+"Hand"):
                    self.axes[j] = (k,rest_palm @ bind_palm.T @ self.bind.basis[j])

    def pose(self, i, seated_height):
        rig, action = self.rig, self.action
        p = self.bind.clone()
        for j in p.asset.order:
            if j in self.axes:
                k, axes = self.axes[j]
                p.rot[j] = p.basis[p.asset.parent[j]].T @ self.yaw @ self.rotation[i,k] @ axes
            p.update(j)
        t = i/(len(self.hips)-1)
        end = -1 if action in ("sit_down","enter_car","take_cover","low_enter") else 0
        target = self.yaw @ (self.hips[i]-self.hips[end])*self.scale
        target[1] = self.height + (self.hips[i,1]-self.rest[0,1])*self.scale
        contact = 0.
        if action in CAR+CHAIR:
            if action in CAR:
                target[[0,2]] += np.array(SET["seat"])[[0,2]]
            contact = {"enter_car":ease(.43,.68,t), "exit_car":1-ease(.22,.50,t),
                       "sit_down":ease(.3,.82,t), "stand_up":1-ease(.10,.64,t)}.get(action,1.)
            seat_at = self.height+(self.hips[end,1]-self.rest[0,1])*self.scale
            target[1] += contact*(seated_height-seat_at)
        p.move(rig.hip,target-p.xyz[rig.hip])
        soles = np.array([shoe.vertices(p)[:,1].min() for shoe in rig.shoes])
        standing = .006-min(soles)
        lift=standing*(1.-contact)
        p.move(rig.hip,Y*lift)
        if action in CHAIR:
            # Keep the seat loaded while the two feet settle independently.
            for side,chain in enumerate(rig.legs):
                delta = (.006-soles[side])*contact
                if abs(delta) > .001:
                    ankle = chain[-1]
                    direction = p.basis[ankle].copy()
                    rig_target = p.xyz[ankle]+Y*delta
                    p.limb(chain,rig_target,p.xyz[chain[1]]-p.xyz[chain[0]])
                    p.orient(ankle,direction)
        if action in CAR:
            for side,chain in enumerate(rig.legs):
                ankle=chain[-1]
                # Lift each boot independently as it crosses the doorsill. The
                # inside foot can occupy the footwell while the outside foot is planted.
                inside=1-ease(.78,1.13,p.xyz[ankle,0])
                threshold=4*inside*(1-inside)*.105
                surface=inside*(SET["footwell"]+.006)+threshold
                delta=surface-(soles[side]+lift)
                if delta>0:
                    direction=p.basis[ankle].copy()
                    p.limb(chain,p.xyz[ankle]+Y*delta,p.xyz[chain[1]]-p.xyz[chain[0]])
                    p.orient(ankle,direction)
        if action == "drive":
            self.steer(p,t)
        elif action in ("enter_car","exit_car"):
            self.door_grip(p,t)
        if self.hold is not None:
            # The capture uses a different prop. Retain each operative's own
            # carry pose and two-hand spacing under the captured torso motion.
            for j in p.asset.order:
                name=p.asset.nodes[j].get("name","")
                if re.match(r"(Left|Right)(Shoulder|Arm|UpperArm|LowerArm|ForeArm|Hand|Thumb|Index|Middle|Ring|Little)",name):
                    p.rot[j]=self.hold.rot[j]
                p.update(j)
            # Lower the complete grip around the shoulders; both hands keep
            # their spacing as the operator turns into the wall.
            shoulders=np.array([p.xyz[arm[0]] for arm in rig.arms])
            pivot=shoulders.mean(axis=0)
            down=turn(shoulders[0]-shoulders[1],np.deg2rad(34.))
            for chain in rig.arms:
                wrist=chain[-1]
                target=pivot+down @ (p.xyz[wrist]-pivot)
                orientation=down @ p.basis[wrist]
                pole=down @ (p.xyz[chain[1]]-p.xyz[chain[0]])
                p.limb(chain,target,pole)
                p.orient(wrist,orientation)
        return p

    def door_grip(self,p,t):
        enter=self.action=="enter_car"
        a,b,c,d=SET["door_enter" if enter else "door_exit"]
        opened=ease(a,b,t)*(1-ease(c,d,t))
        yaw=turn(Y,np.deg2rad(SET["door_degrees"])*opened)
        hinge=np.array(SET["door_hinge"])
        outer=ease(.105,.155,t)*(1-ease(.285,.36,t)) if enter else ease(.60,.68,t)*(1-ease(.79,.87,t))
        inner=ease(.64,.70,t)*(1-ease(.84,.90,t)) if enter else ease(.055,.11,t)*(1-ease(.23,.30,t))
        chain=self.rig.arms[0]
        wrist=chain[-1]
        knuckle=self.rig.knuckles[0]
        original=p.basis[wrist].copy()
        direction=p.xyz[knuckle]-p.xyz[wrist]
        handle=hinge+yaw @ (np.array(SET["door_handle"])-hinge)
        # Pick the nearest point along the inside window rail for the push/pull.
        rail=yaw.T @ (p.xyz[knuckle]-hinge)
        rail=hinge+yaw @ np.array([-.043,.269,np.clip(rail[2],-1.37,-.08)])
        delta=outer*(handle-p.xyz[knuckle])+inner*(rail-p.xyz[knuckle])
        if np.linalg.norm(delta)>.0001:
            p.limb(chain,p.xyz[knuckle]+delta-direction,p.xyz[chain[1]]-p.xyz[chain[0]])
            p.orient(wrist,original)

    def steer(self, p, phase):
        rotation = turn(Z, np.deg2rad(SET["steer_degrees"])*np.sin(phase*2*np.pi))
        for side,chain in enumerate(self.rig.arms):
            sign = 1 if side==0 else -1
            contact = np.array(SET["wheel"])+rotation @ (np.array([.94*sign,.34,0])*SET["wheel_radius"])
            wrist = chain[-1]
            original = p.basis[wrist].copy()
            grip = p.xyz[self.rig.knuckles[side]]-p.xyz[wrist]
            p.limb(chain,contact-grip,p.xyz[chain[1]]-p.xyz[chain[0]])
            p.orient(wrist,original)


def underside(p, hip):
    """Sample the lower seat-bearing skin under the pelvis, excluding coat hems and feet."""
    samples = []
    for n in p.asset.nodes:
        if "mesh" not in n or "skin" not in n:
            continue
        skin = p.asset.doc["skins"][n["skin"]]
        joints = skin["joints"]
        inv = p.asset.array(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
        world = np.repeat(np.eye(4)[None],len(joints),axis=0)
        world[:,:3,:3] = p.basis[joints]*p.size[joints,None,:]
        world[:,:3,3] = p.xyz[joints]
        matrices = world @ inv
        for prim in p.asset.doc["meshes"][n["mesh"]]["primitives"]:
            attr = prim["attributes"]
            if "JOINTS_0" not in attr:
                continue
            slots = p.asset.array(attr["JOINTS_0"])
            weights = p.asset.array(attr["WEIGHTS_0"])
            pelvis = [i for i,j in enumerate(joints) if j==hip or
                      donor_name(p.asset.nodes[j]["name"]) in ("LeftUpLeg","RightUpLeg")]
            mask = (np.isin(slots,pelvis)*weights).sum(axis=1)>.60*weights.sum(axis=1)
            if not mask.any():
                continue
            points = p.asset.array(attr["POSITION"])[mask]
            w = weights[mask]
            xyz = np.einsum("njik,nk,nj->ni",matrices[slots[mask]],np.c_[points,np.ones(len(points))],
                            w/np.maximum(.001,w.sum(axis=1,keepdims=True)))[:,:3] - p.xyz[hip]
            region = (np.abs(xyz[:,0])<.18) & (xyz[:,2]>-.16) & (xyz[:,2]<.10) & (xyz[:,1]>-.26)
            samples.extend(xyz[region,1])
    return float(np.clip(-np.percentile(samples,3),.07,.20)) if samples else .12


def moving_fire(rig, action):
    asset = rig.asset
    base = {"walk_fire":"stride_walk_armed","run_fire":"run_armed"}[action]
    period = max(float(t[-1]) for t,_ in asset.tracks(base).values())
    length = period*2
    times = np.linspace(0,length,round(length*40)+1)
    fire_length = max(float(t[-1]) for t,_ in asset.tracks("fire").values())
    arms = set()
    def include(j):
        arms.add(j)
        for child in asset.nodes[j].get("children",[]): include(child)
    for side in ("Left","Right"):
        include(asset.names[side+"Shoulder"])
    base_ref = asset.pose(base,0.)
    poses = []
    for t in times:
        p = asset.pose(base, t%period)
        age = min((t-phase*length)%length for phase in SET["shot_phases"])
        firing = min(1.,age/min(.47,.41*length))*fire_length
        upper = asset.pose("fire",firing)
        # Stabilise the shoulders and hands as a unit while keeping some natural torso sway.
        sway = Rotation.from_matrix(p.basis[rig.chest] @ base_ref.basis[rig.chest].T).as_rotvec()
        chest = Rotation.from_rotvec(sway*.25).as_matrix() @ upper.basis[rig.chest]
        p.orient(rig.chest,chest)
        for j in asset.order:
            if j in arms:
                p.rot[j] = upper.rot[j].copy()
            p.update(j)
        poses.append(p)
    return poses,times


def bake(path,role,captures):
    asset = Asset(path,authoring=False)
    rig = Rig(asset,role.lower())
    clips = {}
    with np.load(captures) as data:
        for action in TAKES:
            take = FittedTake(rig,data,action)
            seat_y = SET["seat"][1] if action in CAR else .52
            if action in ("drive","seated"):
                sample = take.pose(0,seat_y+.12)
                depth = underside(sample,rig.hip)
                clips[action+"_height"] = seat_y+depth
            target = clips.get("drive_height" if action in CAR else "seated_height",seat_y+.12)
            frames = [take.pose(i,target) for i in range(len(take.hips))]
            if action in ("drive","seated","in_cover","low_hold"):
                # Close the tiny capture mismatch across the last fifth of a second.
                for k in range(1,7):
                    frames[-7+k] = blend(frames[-7+k],frames[0],ease(0,6,k))
            destination = {"enter_car":"drive","exit_car":"drive","sit_down":"seated",
                           "stand_up":"seated","take_cover":"in_cover","leave_cover":"in_cover",
                           "low_enter":"low_hold","low_leave":"low_hold"}.get(action)
            if destination:
                reverse = action in ("exit_car","stand_up","leave_cover","low_leave")
                for k in range(10):
                    idx = k if reverse else -k-1
                    frames[idx] = blend(frames[idx],clips[destination][0],1-ease(0,9,k))
            clips[action] = frames
            asset.animation(action,frames,np.arange(len(frames))/30.)
    for action in ("walk_fire","run_fire"):
        poses,times = moving_fire(rig,action)
        asset.animation(action,poses,times)
    asset.save()
    print(f"{role} fitted seated pelvis at chair {clips['seated_height']:.3f} m, driver {clips['drive_height']:.3f} m",flush=True)
