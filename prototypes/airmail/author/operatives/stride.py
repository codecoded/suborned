"""Plant the feet in metres on each operative's own skeleton, then bake conventional glTF tracks."""
import numpy as np
from motion_rig import AXES, align, unit
from shoe_skin import ShoeSkin

X, Y, Z = AXES
TAU = 2*np.pi


PROFILES = ("scout", "fixer", "tech", "enforcer")


class Rig:
    def __init__(self, asset, role):
        self.asset, self.role = asset, role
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
