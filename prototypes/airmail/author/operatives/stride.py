"""Plant the feet in metres on each operative's own skeleton, then bake conventional glTF tracks."""
from dataclasses import dataclass
import numpy as np
from motion_rig import AXES, align, turn, unit
from shoe_skin import ShoeSkin

X, Y, Z = AXES
TAU = 2*np.pi


@dataclass(frozen=True)
class StairGait:
    cadence: float       # Reference before the stair timing adjustment
    width: float         # Half the distance between heels
    lean: float          # Forward chest angle in degrees
    bob: float           # Pelvis excursion in metres
    swing: float         # Fore/aft hand excursion in metres
    turnout: float       # Degrees


PROFILES = {
    "scout": StairGait(.84, .089, 9., .034, .205, 2.),
    "fixer": StairGait(1.04, .083, 2., .021, .144, 3.),
    "tech": StairGait(.91, .094, 12., .026, .142, 6.),
    "enforcer": StairGait(1.12, .149, 5., .047, .190, 9.),
}
SPEED = {"step_up": 1.33, "step_down": 1.42}


class Rig:
    def __init__(self, asset, role):
        self.asset, self.role, self.gait = asset, role, PROFILES[role]
        self.idle, self.aim = asset.pose(), asset.pose("aim")
        n = asset.names
        self.spine = n["Spine"]
        self.hip, self.chest, self.head = n["Hips"], n.get("Chest", n.get("Spine2")), n["Head"]
        self.legs, self.arms, self.knuckles = [], [], []
        self.shoes = ShoeSkin.pair(asset)
        self.feet = [shoe.vertices(self.idle) for shoe in self.shoes]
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

    @property
    def stair_period(self):
        return self.gait.cadence*1.02

    def stair_pose(self, kind, armed, phase):
        gait, idle = self.gait, self.idle
        p = (self.aim if armed else idle).clone()
        period = self.stair_period
        stance = .595
        grade = .34 if kind=="step_up" else -.34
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
            lift = .195*h
            roll = t/stance
            if t <= stance:
                heel = max(0.,1.-roll/.22)**2
                toe = (np.clip((roll-.64)/.36,0.,1.))**2
                pitch = .26*toe-.075*heel
            else:
                # Match the outgoing toe roll, tuck the recovery foot and present the heel.
                pitch = .26*(1.-u)**3 + .25*np.sin(TAU*u)*h
                pitch -= .075*u**3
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
        p.move(hip, idle.xyz[hip]-p.xyz[hip]+np.array([.018*np.sin(angle), -.049+gait.bob*np.cos(2*angle-1.1), 0.]))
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
        p.orient(self.spine,turn(X,np.radians(gait.lean*.22)) @ p.basis[self.spine])
        p.orient(self.chest, turn(X,np.radians(gait.lean*.40)) @ turn(Y,-.085*np.cos(angle)) @ p.basis[self.chest])
        p.orient(self.head, turn(Y,-.026*np.cos(angle)) @ (self.aim if armed else idle).basis[self.head])
        if not armed:
            for i, (a,b,c) in enumerate(self.arms):
                sign = 1 if i==0 else -1
                upper = np.linalg.norm(p.xyz[a]-p.xyz[b])
                lower = np.linalg.norm(p.xyz[b]-p.xyz[c])
                forward = -sign*np.cos(angle-.14)
                compact = .075 if self.role=="tech" else 0.
                goal = p.xyz[a] + sign*X*(.045 if self.role!="enforcer" else .084)
                goal += Z*(.028 + compact + gait.swing*.79*forward)
                goal -= Y*((upper+lower)*.89-compact)
                p.limb((a,b,c), goal, -Z+.23*sign*X)
                # Carry the wrist along the forearm through the swing, with a relaxed finger drop.
                self.hand(p,i,unit(p.xyz[c]-p.xyz[b])-.22*Y)
        return p
