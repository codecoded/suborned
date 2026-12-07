"""Fit the walk embedded on Fixer's v158 skin to the pavement in Handover."""
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from captured_stride import PERIOD, stride_speed
from capture_cycle import INDEX, SIDES
from ground_stride import SoleFrame, smooth
from motion_rig import AXES, align, turn, unit
from walk_clearance import WalkClearance
from street_walk import rolling_contact

X, Y, Z = AXES
MIRROR = np.diag([-1.,1.,1.])


def cycle(values):
    count = len(values)
    return CubicSpline(np.arange(count+1)/count, np.concatenate((values, values[:1])), bc_type="periodic")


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
    def __init__(self, rig, side, poses, travel):
        count = len(poses)
        thigh, knee, ankle = rig.legs[side]
        ankle_path = np.array([p.xyz[ankle] for p in poses])
        hips = np.array([p.xyz[rig.hip] for p in poses])
        relative = ankle_path[:,2]-hips[:,2]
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
        self.target = np.column_stack((
            (1. if side==0 else -1.)*(.017+.050*np.sin(np.pi*swing)**2)-heel_centre+roll[:,0],
            .002-sole+lift,
            hips[self.strike,2]+.279+travel*(progress-phase)+roll[:,2]))
        self.loaded = smooth((phase+.035)/.085)*smooth((stance-phase+.035)/.10)
        upper = np.array([unit(p.xyz[knee]-p.xyz[thigh]) for p in poses])
        lower = np.array([unit(p.xyz[ankle]-p.xyz[knee]) for p in poses])
        self.flex = np.arccos(np.clip((upper*lower).sum(1),-1.,1.))
        # The knee still faces along the performer's path when close to extension.
        bend = upper-lower
        self.pole = cycle(np.column_stack((np.clip(bend[:,0]/np.maximum(.24,bend[:,2]),-.36,.36),
                                           np.zeros(count), np.ones(count))))
        self.curve = cycle(self.target)


class FixerCarriage:
    """Fit the weight transfer and relaxed arms of CMU 35_14 to the v158 costume."""

    def __init__(self):
        with np.load(Path(__file__).with_name("cmu_strides.npz")) as archive:
            points = archive["fixer_walk"].astype(float)
        hips = points[:, INDEX["Hips"]]
        # Navigation supplies the mean forward speed. Keep the brief check in
        # speed as the heel lands, and the push as weight passes onto that shoe.
        travel = hips[:, [0, 2]] - hips[:, [0, 2]].mean(axis=0)
        across = points[:, INDEX["LeftUpLeg"]] - points[:, INDEX["RightUpLeg"]]
        roll = np.arctan2(across[:, 1], across[:, 0])
        columns = [1.55 * travel[:, 0], .56 * travel[:, 1], roll - roll.mean()]
        for side in SIDES:
            upper = points[:, INDEX[side+"ForeArm"]] - points[:, INDEX[side+"Arm"]]
            lower = points[:, INDEX[side+"Hand"]] - points[:, INDEX[side+"ForeArm"]]
            pitch = np.arctan2(upper[:, 2], -upper[:, 1])
            cosine = (upper * lower).sum(1) / (np.linalg.norm(upper, axis=1) * np.linalg.norm(lower, axis=1))
            columns.extend((pitch, np.arccos(np.clip(cosine, -1., 1.))))
        self.curve = cycle(gaussian_filter1d(np.column_stack(columns), .8, axis=0, mode="wrap"))

    def sample(self, phase):
        # The archive starts at maximum left heel reach, just before heel strike.
        return self.curve((phase + .04) % 1.)

    @staticmethod
    def pelvis(rig, pose, roll):
        spine = pose.basis[rig.spine].copy()
        pose.orient(rig.hip, turn(Z, .50 * roll) @ pose.basis[rig.hip])
        pose.orient(rig.spine, spine)

    def arms(self, rig, pose, phase):
        capture = self.sample(phase)
        # Let the forearm finish its swing after the shoulder reverses. Preserve
        # the wrist, glove and finger rotations from the take on this costume.
        follow = self.sample(phase - .035)
        for side, (arm, elbow, wrist) in enumerate(rig.arms):
            index = 3 + 2 * side
            upper = unit(pose.xyz[elbow] - pose.xyz[arm])
            pitch = np.arctan2(upper[2], -upper[1])
            pose.orient(arm, turn(X, .29 * (pitch - capture[index])) @ pose.basis[arm])
            upper = unit(pose.xyz[elbow] - pose.xyz[arm])
            lower = unit(pose.xyz[wrist] - pose.xyz[elbow])
            cosine = np.clip(upper @ lower, -1., 1.)
            bend = .48 * np.arccos(cosine) + .52 * follow[index+1] + np.radians(4.)
            # Soften the elbow in its own plane, preserving the bend in the
            # side view and the orientation of her palm next to the coat.
            tangent = unit(lower - cosine * upper)
            direction = np.cos(bend) * upper + np.sin(bend) * tangent
            pose.orient(elbow, align(lower, direction) @ pose.basis[elbow])

    def fit_gloves(self, rig, poses):
        self.clearance = cycle(WalkClearance(rig).swing_planes(rig, poses))

    def pass_coat(self, rig, pose, phase):
        for (joint, _, _), angle, sign in zip(rig.arms, self.clearance(phase % 1.), (1., -1.)):
            pose.orient(joint, turn(Z, sign * angle) @ pose.basis[joint])


class FixerWalk:
    def __init__(self, rig, *, stair_approach=False):
        self.rig = rig
        self.period = 1.08 if stair_approach else PERIOD["fixer"]["walk"]
        self.carriage = None if stair_approach else FixerCarriage()
        self.take = PairedSteps(rig)
        phase = np.arange(96)/96
        poses = [self.take.pose(t) for t in phase]
        self.feet = [HeelTrack(rig,i,poses,self.period*stride_speed("fixer","walk")) for i in range(2)]
        self.start = self.feet[0].strike/len(poses)
        # The body and hair were keyed at different rates. Keep both clocks
        # when moving the start of the loop to the first heel strike.
        source_phase = self.take.keys[:-1]/self.take.duration-self.start
        # Opposite-step keys also drive the fit. Merge timestamps that differ
        # only by floating-point rounding in the original glTF time channel.
        both_steps = np.r_[source_phase,source_phase+.5]%1.
        self.key_phases = np.unique(np.r_[0.,np.round(both_steps,6),1.])
        root = np.array([p.xyz[rig.hip] for p in poses])
        # The original hips turn with each advancing foot but travel sideways
        # less than a millimetre. Transfer weight over the supporting heel.
        if self.carriage:
            weight = self.carriage.sample(phase-self.start)
            root[:,0] += weight[:,0]
            # Centre the transfer over the high heels so the leading knee can yield.
            root[:,2] += weight[:,1] + .015
            for p, roll in zip(poses, weight[:,2]):
                self.carriage.pelvis(rig, p, roll)
        else:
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
        root[:,1] = gaussian_filter1d(support_height,1.8,mode="wrap")
        # Both legs must reach through double support. Ease into the height
        # limit before full extension so the knee doesn't pop straight for a frame.
        excess = np.maximum(0.,root[:,1]-np.min(caps,axis=0))
        root[:,1] -= np.maximum.reduce([np.roll(excess,j)-.0018*abs(j) for j in range(-9,10)])
        self.root = cycle(root)
        self.centre_chest = Rotation.from_matrix([p.basis[rig.chest] for p in poses]).mean().as_matrix()
        if self.carriage:
            chest = np.stack([p.basis[rig.chest] for p in poses])
            self.chest_turn = cycle(Rotation.from_matrix(chest @ self.centre_chest.T).as_rotvec()[:,1])
        self.collars = [rig.asset.names[side+"Shoulder"] for side in ("Left","Right")]
        self.grip_joints = []
        for joint in rig.asset.order:
            if joint in self.collars or rig.asset.parent.get(joint) in self.grip_joints:
                self.grip_joints.append(joint)
        if self.carriage:
            samples = np.arange(48)/48
            self.carriage.fit_gloves(rig, [self._pose(t, False) for t in samples])

    def pose(self, phase, armed):
        p = self._pose(phase, armed)
        if self.carriage and not armed:
            self.carriage.pass_coat(self.rig, p, phase)
        return p

    def _pose(self, phase, armed):
        rig = self.rig
        q = (phase+self.start)%1.
        p = self.take.pose(q)
        head = p.basis[rig.head].copy()
        chest = p.basis[rig.chest].copy()
        root = self.root(q)
        p.move(rig.hip,root-p.xyz[rig.hip])
        roll = self.carriage.sample(phase)[2] if self.carriage else 0.
        if self.carriage:
            self.carriage.pelvis(rig, p, roll)
        # Distribute the lateral balance below the rib cage and keep the face
        # level. The arm arcs, individual fingers and hair retain their own keys.
        lean = .18 if self.carriage and not armed else .11
        p.orient(rig.spine,turn(Z,2.64*root[0]) @ turn(X,lean) @ p.basis[rig.spine])
        if armed:
            movement = Rotation.from_matrix(chest @ self.centre_chest.T).as_rotvec()
            p.orient(rig.chest,Rotation.from_rotvec(.30*movement).as_matrix() @ rig.aim.basis[rig.chest])
            joints = self.grip_joints
            p.rot[joints],p.pos[joints],p.scale[joints] = rig.aim.rot[joints],rig.aim.pos[joints],rig.aim.scale[joints]
            for collar in self.collars:
                p.subtree(collar)
        else:
            relative = Rotation.from_matrix(chest @ self.centre_chest.T).as_rotvec()
            twist = .15*relative[1]
            if self.carriage:
                # The pelvis changes direction first; let the shoulders finish
                # their own recorded arc before they follow the next step.
                twist = 1.15*self.chest_turn((q-.047)%1.) - relative[1]
            ribs = turn(Y,twist) @ turn(X,.028) @ chest
            if self.carriage:
                ribs = turn(Z, -.39 * roll) @ turn(X, .025) @ ribs
            p.orient(rig.chest, ribs)
            if self.carriage:
                # Keep her gaze settled over the step as the ribs move beneath it.
                neck = rig.asset.names["Neck"]
                p.orient(neck, turn(Z, .95 * root[0]) @ turn(X, -.055) @ p.basis[neck])
                self.carriage.arms(rig, p, phase)
        p.orient(rig.head,head)
        for chain, foot in zip(rig.legs,self.feet):
            p.limb(chain,foot.curve(q),foot.pole(q))
            tilt, hinge = foot.angles(q)
            foot.shoe.orient(p,tilt,hinge,foot.yaw)
        return p
