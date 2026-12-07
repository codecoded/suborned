"""Plant the feet in metres on each operative's own skeleton, then bake conventional glTF tracks."""
from dataclasses import dataclass
import numpy as np
from motion_rig import AXES, align, turn, unit

X, Y, Z = AXES
TAU = 2*np.pi


@dataclass(frozen=True)
class Gait:
    walk: float          # Seconds per full left/right stride at the reference velocity
    run: float
    width: float         # Half the distance between heels
    lean: float          # Forward chest angle in degrees
    bob: float           # Pelvis excursion in metres
    swing: float         # Fore/aft hand excursion in metres
    turnout: float       # Degrees
    stance: float        # Fraction of the running cycle with the foot planted


PROFILES = {
    "scout": Gait(.84, .56, .089, 9., .034, .205, 2., .35),
    "fixer": Gait(1.04, .69, .083, 2., .021, .144, 3., .345),
    "tech": Gait(.91, .62, .094, 12., .026, .142, 6., .365),
    "enforcer": Gait(1.12, .74, .149, 5., .047, .190, 9., .35),
}
SPEED = {"walk": 1.65, "run": 3.8, "step_up": 1.33, "step_down": 1.42}


def foot_vertices(asset, pose):
    """Sample the actual weighted boots. FK ankle height alone loses the Fixer's heels."""
    result = [[], []]
    for node in asset.nodes:
        if "skin" not in node or "mesh" not in node:
            continue
        skin = asset.doc["skins"][node["skin"]]
        joints = np.array(skin["joints"])
        inv = asset.array(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
        world = np.repeat(np.eye(4)[None], len(joints), axis=0)
        world[:, :3, :3] = pose.basis[joints]*pose.size[joints, None, :]
        world[:, :3, 3] = pose.xyz[joints]
        skin_matrices = world @ inv
        for prim in asset.doc["meshes"][node["mesh"]]["primitives"]:
            attrs = prim["attributes"]
            if "JOINTS_0" not in attrs:
                continue
            slots, weights = asset.array(attrs["JOINTS_0"]), asset.array(attrs["WEIGHTS_0"])
            weights = weights/np.maximum(weights.sum(1)[:, None], .0001)
            vertices = asset.array(attrs["POSITION"])
            deformed = np.einsum("njik,nk,nj->ni", skin_matrices[slots], np.c_[vertices,np.ones(len(vertices))], weights)[:, :3]
            for s, side in enumerate(("Left","Right")):
                ids = [i for i, joint in enumerate(joints) if asset.nodes[joint].get("name","").startswith((side+"Foot", side+"Toe"))]
                mask = (np.isin(slots, ids)*weights).sum(1) > .48
                result[s].extend(deformed[mask])
    if any(len(v)<8 for v in result):
        raise ValueError("Skin has no weighted boot on one side")
    return [np.asarray(v) for v in result]


class Rig:
    def __init__(self, asset, role):
        self.asset, self.role, self.gait = asset, role, PROFILES[role]
        self.idle, self.aim = asset.pose(), asset.pose("aim")
        n = asset.names
        self.spine = n["Spine"]
        self.hip, self.chest, self.head = n["Hips"], n.get("Chest", n.get("Spine2")), n["Head"]
        self.legs, self.arms, self.knuckles = [], [], []
        self.feet = foot_vertices(asset, self.idle)
        for side in ("Left","Right"):
            def part(a, b):
                return n.get(side+a, n.get(side+b))
            self.legs.append((part("UpperLeg","UpLeg"),part("LowerLeg","Leg"),n[side+"Foot"]))
            self.arms.append((part("UpperArm","Arm"),part("LowerArm","ForeArm"),n[side+"Hand"]))
            self.knuckles.append(part("MiddleProximal","HandMiddle1"))

    def hand(self,p,i,axis,weight=1.):
        wrist=self.arms[i][-1]
        fingers=unit(p.xyz[self.knuckles[i]]-p.xyz[wrist])
        direction=unit((1.-weight)*fingers+weight*unit(axis))
        p.orient(wrist,align(fingers,direction) @ p.basis[wrist])

    def stride(self, kind, armed, phase):
        gait, idle = self.gait, self.idle
        p = (self.aim if armed else idle).clone()
        run, stairs = kind=="run", kind.startswith("step")
        period = self.period(kind)
        stance = gait.stance if run else .595
        grade = .34 if kind=="step_up" else (-.34 if kind=="step_down" else 0.)
        angle = phase*TAU
        # Ankle passes behind the planted shoe at constant world speed. The swing
        # starts and ends with the same derivative, avoiding a hitch at contact.
        cycle = SPEED[kind]*period
        excursion = cycle*stance
        targets, orientations = [], []
        for i, leg in enumerate(self.legs):
            sign = 1 if i == 0 else -1
            t = (phase+i*.5)%1
            u = max(0., (t-stance)/(1-stance))
            h = np.sin(np.pi*u)**2
            z = excursion*(.5-t/stance) if t <= stance else (cycle*(3*u*u-2*u*u*u)-cycle*(1-stance)*u-excursion*.5)
            lift = (.23 if run else (.195 if stairs else .093))*h
            roll = t/stance
            if t <= stance:
                heel = max(0.,1.-roll/.22)**2
                toe = (np.clip((roll-.64)/.36,0.,1.))**2
                pitch = (.41 if run else .26)*toe-(.105 if run else .075)*heel
            else:
                # Match the outgoing toe roll, tuck the recovery foot and present the heel.
                pitch = (.41 if run else .26)*(1.-u)**3 + (.45 if run else .25)*np.sin(TAU*u)*h
                pitch -= (.105 if run else .075)*u**3
            # Pitch about the boot itself; compensate the real underside of the rotated shoe.
            foot = leg[-1]
            base = idle.xyz[foot]
            swivel = turn(Y, sign*np.radians(gait.turnout)) @ turn(X,pitch)
            offsets = self.feet[i]-base
            rotated = offsets @ swivel.T
            contact = rotated[:,1].argmin()
            floor = rotated[contact,1]
            pivot_shift = offsets[contact,2]-rotated[contact,2]
            targets.append(np.array([idle.xyz[self.hip,0]+sign*gait.width, .004-floor+lift+grade*z, idle.xyz[self.hip,2]+z+pivot_shift]))
            orientations.append(swivel @ idle.basis[foot])
        hip = self.hip
        p.move(hip, idle.xyz[hip]-p.xyz[hip]+np.array([.018*np.sin(angle), -.049+(gait.bob*(1.45 if run else 1.))*np.cos(2*angle-1.1), 0.]))
        p.orient(hip, turn(Y, .070*np.cos(angle)) @ turn(Z,.033*np.sin(angle)) @ idle.basis[hip])
        # Lower the pelvis just enough to keep long strides and stair contacts reachable.
        limit = 0.
        for (a,b,c), goal in zip(self.legs,targets):
            length = (np.linalg.norm(p.xyz[b]-p.xyz[a])+np.linalg.norm(p.xyz[c]-p.xyz[b]))*.993
            d = p.xyz[a]-goal
            limit = max(limit,d[1]-np.sqrt(max(.001,length*length-d[0]**2-d[2]**2)))
        p.move(hip, -Y*limit)
        for i, chain in enumerate(self.legs):
            p.limb(chain,targets[i],Z+(.09 if i==0 else -.09)*X)
            p.orient(chain[-1], orientations[i])
        p.orient(self.spine,turn(X,np.radians(5.+gait.lean*.65 if run else gait.lean*.22)) @ p.basis[self.spine])
        p.orient(self.chest, turn(X,np.radians(gait.lean*(.74 if run else .40))) @ turn(Y,-.085*np.cos(angle)) @ p.basis[self.chest])
        p.orient(self.head, turn(Y,-.026*np.cos(angle)) @ (self.aim if armed else idle).basis[self.head])
        if not armed:
            for i, (a,b,c) in enumerate(self.arms):
                sign = 1 if i==0 else -1
                upper = np.linalg.norm(p.xyz[a]-p.xyz[b])
                lower = np.linalg.norm(p.xyz[b]-p.xyz[c])
                forward = -sign*np.cos(angle-.14)
                compact = .075 if self.role=="tech" else 0.
                goal = p.xyz[a] + sign*X*(.045 if self.role!="enforcer" else .084)
                goal += Z*((.18 if run else .028) + compact + gait.swing*(1.25 if run else .79)*forward)
                goal -= Y*((upper+lower)*(.54 if run else .89)-compact-(.073*forward if run else 0.))
                p.limb((a,b,c), goal, -Z+.23*sign*X)
                # Carry the wrist along the forearm through the swing, with a relaxed finger drop.
                self.hand(p,i,unit(p.xyz[c]-p.xyz[b])-.22*Y)
        return p

    def period(self, kind):
        if kind=="run":
            return self.gait.run
        return self.gait.walk*(1.02 if kind.startswith("step") else 1.)
