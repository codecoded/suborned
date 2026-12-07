"""Fit level walking and the original stair approach to Fixer’s heeled boots."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from captured_stride import PERIOD, stride_speed
from fixer_catwalk import CatwalkTake, cycle
from ground_stride import SoleFrame, smooth
from motion_rig import AXES, turn, unit
from walk_clearance import WalkClearance
from street_walk import rolling_contact

X, Y, Z = AXES
MIRROR = np.diag([-1.,1.,1.])


class PairedSteps:
    """Balance the two recorded steps in world space on the actual v158 skeleton."""
    def __init__(self, rig):
        self.rig = rig
        self.bind = rig.asset.pose(None)
        self.keys = np.unique(np.concatenate([times for times,_ in rig.asset.tracks("walk").values()])).astype(float)
        self.duration = self.keys[-1]
        names = rig.asset.names
        # Halfway between opposite steps for load-bearing joints. Keep more of
        # the performer's individual shoulder and arm phrasing above the waist.
        pairs = [(j,j,.5) for j in (rig.hip,rig.spine)]
        pairs.extend((j,j,.35) for j in (rig.chest,names["Neck"],rig.head))
        for suffix, share in (("UpperLeg",.5),("LowerLeg",.5),("Foot",.5),("Toes",.5),
                              ("Shoulder",.24),("UpperArm",.24)):
            left, right = (names[side+suffix] for side in ("Left","Right"))
            pairs.extend(((left,right,share),(right,left,share)))
        # Parent transforms must be in place before setting a child's world basis.
        order = {joint:i for i,joint in enumerate(rig.asset.order)}
        pairs.sort(key=lambda pair:order[pair[0]])
        self.bones, self.opposite, share = map(np.array,zip(*pairs))
        self.share = share[:,None]

    def pose(self, phase):
        rig = self.rig
        pose = rig.asset.pose("walk", (phase%1.)*self.duration)
        other = rig.asset.pose("walk", ((phase+.5)%1.)*self.duration)
        # Reflect motion from bind, not bone-local quaternions: the two legs'
        # bone axes and the two shoes' shapes are different on the shipping skin.
        rest = self.bind.basis
        opposite = other.basis[self.opposite] @ rest[self.opposite].transpose(0,2,1)
        mirrored = MIRROR @ opposite @ MIRROR @ rest[self.bones]
        original = pose.basis[self.bones]
        difference = Rotation.from_matrix(mirrored @ original.transpose(0,2,1)).as_rotvec()
        world = Rotation.from_rotvec(self.share*difference).as_matrix() @ original
        displacement = other.xyz[rig.hip]-self.bind.xyz[rig.hip]
        pose.move(rig.hip,.5*(self.bind.xyz[rig.hip]+MIRROR@displacement-pose.xyz[rig.hip]))
        for joint, basis in zip(self.bones,world):
            pose.orient(joint,basis)
        return pose


class HeelTrack:
    def __init__(self, rig, side, poses, travel, *, catwalk=False):
        count = len(poses)
        thigh, knee, ankle = rig.legs[side]
        ankle_path = np.array([p.xyz[ankle] for p in poses])
        hips = np.array([p.xyz[rig.hip] for p in poses])
        relative = ankle_path[:,2]-hips[:,2]
        if catwalk:
            opposing = rig.legs[1-side]
            other = np.array([p.xyz[opposing[-1],2] - p.xyz[rig.hip,2] for p in poses])
            relative = .5 * (relative + np.roll(other, count//2))
        # The shoe starts taking weight just after reaching forward; the toes
        # leave the pavement as the ankle reaches its furthest point behind.
        self.strike = (int(np.argmax(relative))+round(.04*count)) % count
        release = (int(np.argmin(relative))-round(.015*count)) % count
        phase = ((np.arange(count)-self.strike) % count)/count
        stance = ((release-self.strike) % count)/count
        swing = np.clip((phase-stance)/(1.-stance),0.,1.)
        self.shoe = SoleFrame(rig,side)
        self.yaw = np.deg2rad(4. if side==0 else -4.)
        moments = [0.,.09,.32,.46,stance,stance+.24*(1.-stance),.83,.93,1.]
        tilt = np.deg2rad(PchipInterpolator(moments,[-8.,0.,0.,9.,33.,40.,11.,-6.,-8.])(phase))
        hinge = -np.minimum(.24,np.maximum(0.,tilt-.04)*.52)*(1.-smooth(swing/.45))
        self.angles = cycle(np.column_stack((tilt,hinge)))
        tread = np.array([self.shoe.points(a,b,self.yaw) for a,b in zip(tilt,hinge)])
        # Use the performer's swing velocity. Zero the landing and takeoff
        # velocities in world space and normalise to one actual gameplay stride.
        free_speed = np.maximum(0., np.roll(relative,-1)-relative+travel/count)
        free_speed *= smooth(swing/.16)*smooth((.95-swing)/.20)
        order = np.argsort(phase)
        progress = np.zeros(count)
        progress[order[1:]] = np.cumsum(free_speed[order[:-1]])/free_speed.sum()
        roll = rolling_contact(tread, phase, progress)
        at_strike = tread[self.strike]
        rear = at_strike[at_strike[:,2]<at_strike[:,2].min()+.25*np.ptp(at_strike[:,2])]
        heel_centre = np.median(rear[rear[:,1]<rear[:,1].min()+.022,0])
        sole = tread[:,:,1].min(1)
        # Give the heel and the toe clearance together through passing, then
        # lower the heel once as the next step takes weight.
        arch = smooth(swing/.38)*(1.-smooth((swing-.38)/.62))
        lift = smooth(swing/.14)*smooth((1.-swing)/.14)*(.019+.041*arch)
        origin = hips[:,2].mean()+.267 if catwalk else hips[self.strike,2]+.279
        self.target = np.column_stack((
            (1. if side==0 else -1.)*(.017+.050*np.sin(np.pi*swing)**2)-heel_centre+roll[:,0],
            .002-sole+lift,
            origin+travel*(progress-phase)+roll[:,2]))
        self.loaded = smooth((phase+.035)/.085)*smooth((stance-phase+.035)/.10)
        upper = np.array([unit(p.xyz[knee]-p.xyz[thigh]) for p in poses])
        lower = np.array([unit(p.xyz[ankle]-p.xyz[knee]) for p in poses])
        self.flex = np.arccos(np.clip((upper*lower).sum(1),-1.,1.))
        if catwalk:
            a, b, c = opposing
            other_flex = [np.arccos(np.clip(unit(p.xyz[b]-p.xyz[a]) @ unit(p.xyz[c]-p.xyz[b]), -1., 1.))
                          for p in poses]
            self.flex = .5 * (self.flex + np.roll(other_flex, count//2))
        # The knee still faces along the performer's path when close to extension.
        bend = upper-lower
        self.pole = cycle(np.column_stack((np.clip(bend[:,0]/np.maximum(.24,bend[:,2]),-.36,.36),
                                           np.zeros(count), np.ones(count))))
        self.curve = cycle(self.target)


class FixerWalk:
    def __init__(self, rig, *, stair_approach=False):
        self.rig = rig
        self.period = 1.08 if stair_approach else PERIOD["fixer"]["walk"]
        self.stair_approach = stair_approach
        self.take = PairedSteps(rig) if stair_approach else CatwalkTake(rig)
        phase = np.arange(96)/96
        poses = [self.take.pose(t) for t in phase]
        self.feet = [HeelTrack(rig,i,poses,self.period*stride_speed("fixer","walk"),catwalk=not stair_approach)
                     for i in range(2)]
        self.start = self.feet[0].strike/len(poses)
        # The body and hair were keyed at different rates. Keep both clocks
        # when moving the start of the loop to the first heel strike.
        source_phase = self.take.keys[:-1]/self.take.duration-self.start
        # Opposite-step keys also drive the fit. Merge timestamps that differ
        # only by floating-point rounding in the original glTF time channel.
        both_steps = np.r_[source_phase,source_phase+.5]%1.
        self.key_phases = np.unique(np.r_[0.,np.round(both_steps,6),1.])
        root = np.array([p.xyz[rig.hip] for p in poses])
        if stair_approach:
            root[:,0] += .025*np.sin(2.*np.pi*(phase-self.start))
        heights, caps = [], []
        for (thigh,knee,ankle), foot in zip(rig.legs,self.feet):
            socket = np.array([p.xyz[thigh]-p.xyz[rig.hip] for p in poses])
            a,b = (np.linalg.norm(poses[0].xyz[j]-poses[0].xyz[k]) for j,k in ((thigh,knee),(knee,ankle)))
            dx,dz = (foot.target-root-socket)[:,[0,2]].T
            def pelvis_height(bend):
                span2 = a*a+b*b+2.*a*b*np.cos(bend)
                return foot.target[:,1]-socket[:,1]+np.sqrt(np.maximum(.01,span2-dx*dx-dz*dz))
            heights.append(pelvis_height(np.maximum(np.deg2rad(10.),.91*foot.flex)))
            caps.append(pelvis_height(np.deg2rad(10.)))
        load = np.array([foot.loaded for foot in self.feet])
        support_height = np.average(heights,axis=0,weights=load)
        if not stair_approach:
            # Preserve the recorded rise through midstance on both heels. A
            # uniform climb from one foot to the next reads as a limp on this rig.
            rise = root[:,1] - root[:,1].mean()
            rise = .5*(rise+np.roll(rise,len(rise)//2))
            support_height = .5*(support_height+np.roll(support_height,len(rise)//2))
            support_height += .30*rise + .008
        root[:,1] = gaussian_filter1d(support_height,1.8,mode="wrap")
        # Both legs must reach through double support. Ease into the height
        # limit before full extension so the knee doesn't pop straight for a frame.
        cap = np.min(caps,axis=0)
        if not stair_approach:
            cap = np.minimum(cap,np.roll(cap,len(cap)//2))
        excess = np.maximum(0.,root[:,1]-cap)
        root[:,1] -= np.maximum.reduce([np.roll(excess,j)-.0018*abs(j) for j in range(-9,10)])
        self.root = cycle(root)
        self.centre_chest = Rotation.from_matrix([p.basis[rig.chest] for p in poses]).mean().as_matrix()
        self.collars = [rig.asset.names[side+"Shoulder"] for side in ("Left","Right")]
        self.grip_joints = []
        for joint in rig.asset.order:
            if joint in self.collars or rig.asset.parent.get(joint) in self.grip_joints:
                self.grip_joints.append(joint)
        if not stair_approach:
            samples = np.arange(48)/48
            frames = [self._pose(t, False) for t in samples]
            self.clearance = cycle(WalkClearance(rig).swing_planes(rig, frames))

    def pose(self, phase, armed):
        p = self._pose(phase, armed)
        if not self.stair_approach and not armed:
            for (joint, _, _), angle, sign in zip(self.rig.arms, self.clearance(phase % 1.), (1., -1.)):
                p.orient(joint, turn(Z, sign * angle) @ p.basis[joint])
        return p

    def _pose(self, phase, armed):
        rig = self.rig
        q = (phase+self.start)%1.
        p = self.take.pose(q)
        head = p.basis[rig.head].copy()
        chest = p.basis[rig.chest].copy()
        root = self.root(q)
        p.move(rig.hip,root-p.xyz[rig.hip])
        if self.stair_approach:
            p.orient(rig.spine,turn(Z,2.64*root[0]) @ turn(X,.11) @ p.basis[rig.spine])
        if armed:
            movement = Rotation.from_matrix(chest @ self.centre_chest.T).as_rotvec()
            p.orient(rig.chest,Rotation.from_rotvec(.30*movement).as_matrix() @ rig.aim.basis[rig.chest])
            joints = self.grip_joints
            p.rot[joints],p.pos[joints],p.scale[joints] = rig.aim.rot[joints],rig.aim.pos[joints],rig.aim.scale[joints]
            for collar in self.collars:
                p.subtree(collar)
        elif self.stair_approach:
            relative = Rotation.from_matrix(chest @ self.centre_chest.T).as_rotvec()
            p.orient(rig.chest, turn(Y,.15*relative[1]) @ turn(X,.028) @ chest)
        if armed or self.stair_approach:
            p.orient(rig.head,head)
        for chain, foot in zip(rig.legs,self.feet):
            p.limb(chain,foot.curve(q),foot.pole(q))
            tilt, hinge = foot.angles(q)
            foot.shoe.orient(p,tilt,hinge,foot.yaw)
        return p
