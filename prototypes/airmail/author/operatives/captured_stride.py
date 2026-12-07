"""Retarget the recorded stride to the actual sole, limb lengths and grips of a game character."""
import json
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

from capture_cycle import INDEX, SIDES
from ground_stride import GroundStride, Shoe
from motion_rig import AXES, align, turn, unit
from street_walk import WalkCarriage, carry_torso, pitch_segment
from walk_clearance import WalkClearance

X, Y, Z = AXES
CONFIG = json.loads((Path(__file__).resolve().parents[2]/"game/records/cell_gaits.json").read_text())
GAITS = {v["role"]: v for v in CONFIG["operatives"]}
PERIOD = {role: {"walk": v["walk_period"], "run": v["run_period"]} for role, v in GAITS.items()}


def stride_speed(role, kind):
    return GAITS[role]["run_speed"] if kind == "run" else GAITS[role].get("walk_speed",CONFIG["walk_speed"])


def frame(lateral, upright):
    x = unit(lateral)
    z = unit(np.cross(x, upright))
    return np.column_stack((x, np.cross(z, x), z))


def aim_segment(pose, start, end, direction):
    pose.orient(start, align(pose.xyz[end]-pose.xyz[start], direction) @ pose.basis[start])


def palm_frame(across, fingers):
    axis = unit(fingers)
    return frame(across-axis*np.dot(across,axis), axis)


def paired_steps(sample):
    """Fit both legs of one performer to alternating steps, retaining the recorded upper body."""
    paired = sample.copy()
    centre = sample[:, INDEX["Hips"]]
    mirror = np.array([-1., 1., 1.])
    def opposite(values):
        return np.roll(values, len(sample)//2, axis=0)*mirror
    pelvis = .5*(centre+opposite(centre))
    paired += (pelvis-centre)[:, None, :]
    for name in ("UpLeg", "Leg", "Foot", "ToeBase", "ToeEnd"):
        left, right = (INDEX[side+name] for side in SIDES)
        track = .5*(sample[:, left]-centre+opposite(sample[:, right]-centre))
        paired[:, left] = pelvis+track
        paired[:, right] = pelvis+opposite(track)
    return paired


def relax_fingers(rig, pose, side, kind):
    """Set the knuckle, middle and tip bends in this skin's own palm plane."""
    names = rig.asset.names
    def chain(digit):
        humanoid = [side+digit+n for n in ("Proximal","Intermediate","Distal")]
        mix = [side+"Hand"+("Pinky" if digit=="Little" else digit)+str(i) for i in range(1,5)]
        return [names[key] for key in (humanoid if humanoid[0] in names else mix) if key in names]
    digits = [chain(d) for d in ("Index","Middle","Ring","Little")]
    wrist = names[side+"Hand"]
    knuckles = pose.xyz[[digits[0][0],digits[-1][0]]]
    along = unit(knuckles.mean(axis=0)-pose.xyz[wrist])
    across = unit(knuckles[0]-knuckles[1])
    palm = unit(np.cross(across,along))*(-1. if side=="Left" else 1.)
    for i, joints in enumerate(digits):
        ray = unit(along+across*(.060-.041*i))
        hinge = unit(np.cross(ray,palm))
        first, second, tip = (15.+4*i,22.+5*i,12.+2*i) if kind=="walk" else (32.+4*i,40.+4*i,18.+2*i)
        for a,b,angle in zip(joints,joints[1:],(first,first+second,first+second+tip)):
            aim_segment(pose,a,b,turn(hinge,np.deg2rad(angle)) @ ray)
        if len(joints)==3:
            end=joints[-1]
            pose.orient(end,turn(hinge,np.deg2rad(tip)) @ pose.basis[end])
    base, mid, tip = chain("Thumb")[:3]
    thumb_ray = unit(.77*along+.46*across+.26*palm)
    aim_segment(pose,base,mid,unit(.48*unit(pose.xyz[mid]-pose.xyz[base])+.52*thumb_ray))
    aim_segment(pose,mid,tip,unit(.68*thumb_ray+.32*palm))


class CapturedStride:
    def __init__(self, rig, kind, *, period=None):
        self.rig, self.kind = rig, kind
        self.period = PERIOD[rig.role][kind] if period is None else period
        key = rig.role + "_" + kind
        with np.load(Path(__file__).with_name("cmu_strides.npz")) as archive:
            pts = archive[key].astype(float)
            recorded_distance = float(archive[key+"_metres"])
        fitted_walk = kind == "walk" and rig.role in ("scout", "tech")
        if kind == "run" or fitted_walk:
            pts = paired_steps(pts)
        self.travel = self.period*stride_speed(rig.role, kind)
        self.fore_aft = self.travel/recorded_distance
        self.phase = np.arange(len(pts))/len(pts)
        if kind=="run" or rig.role in ("scout","tech"):
            # Preserve the heel strike, sole plant and toe-off keys on both
            # shoes. Coarser resampling slides the tread between contacts.
            self.key_phases = np.r_[self.phase,1.]
        self.curve = self.periodic(pts)
        names = lambda suffix: [pts[:, INDEX[side+suffix]] for side in SIDES]
        src_leg = sum(np.linalg.norm(a-b, axis=1).mean() for a, b in
                      zip([names("UpLeg")[0], names("Leg")[0]], [names("Leg")[0], names("Foot")[0]]))
        idle = rig.idle
        a, b, c = rig.legs[0]
        self.scale = (np.linalg.norm(idle.xyz[b]-idle.xyz[a])+np.linalg.norm(idle.xyz[c]-idle.xyz[b]))/src_leg
        self.relaxed = idle.clone()
        self.walk_shoulder_height = None
        if fitted_walk:
            # The idle poses hold one shoulder about 6 cm higher. Fitting both
            # sockets from that pose banks the entire torso throughout a walk.
            bind = rig.asset.pose(None)
            for side in SIDES:
                collar = rig.asset.names[side+"Shoulder"]
                self.relaxed.rot[collar] = bind.rot[collar]
                self.relaxed.subtree(collar)
            self.walk_shoulder_height = (names("Arm")[0][:, 1] - names("Arm")[1][:, 1]).mean()
        for side in SIDES:
            relax_fingers(rig,self.relaxed,side,kind)
        self.palms = []
        for side, (_, _, wrist) in zip(SIDES, rig.arms):
            joints = rig.asset.names
            ii = joints.get(side+"IndexProximal", joints.get(side+"HandIndex1"))
            pinky = joints.get(side+"LittleProximal", joints.get(side+"HandPinky1"))
            knuckles = self.relaxed.xyz[[ii, pinky]]
            rest = palm_frame(knuckles[0]-knuckles[1], knuckles.mean(axis=0)-self.relaxed.xyz[wrist])
            self.palms.append((ii, pinky, rest.T @ self.relaxed.basis[wrist]))
        self.rest_torso = frame(idle.xyz[rig.arms[0][0]]-idle.xyz[rig.arms[1][0]], idle.xyz[rig.chest]-idle.xyz[rig.hip])
        self.unarmed_torso = frame(self.relaxed.xyz[rig.arms[0][0]] - self.relaxed.xyz[rig.arms[1][0]],
                                  idle.xyz[rig.chest] - idle.xyz[rig.hip])
        self.rest_hip = frame(idle.xyz[rig.legs[0][0]]-idle.xyz[rig.legs[1][0]], Y)
        axis = pts[:,INDEX["Neck"]] - pts[:,INDEX["Hips"]]
        self.mean_pitch = np.arctan2(axis[:,2],axis[:,1]).mean()
        self.street_walk = kind=="walk" and rig.role=="enforcer"
        self.carriage = WalkCarriage(rig,self.phase,pts) if kind=="walk" and rig.role in ("enforcer","tech") else None
        self.arm_arcs = []
        if kind=="walk" or rig.role in ("fixer","tech"):
            # Restore a readable counter-swing on the short-armed captures while
            # retaining the recorded elbow bend and each side's individual timing.
            span = (.26 if rig.role=="tech" else 0.) if kind=="walk" else .35
            for i,side in enumerate(SIDES):
                arc = (pts[:,INDEX[side+"Hand"]]-pts[:,INDEX[side+"Arm"]])[:,2]
                shoulder,_,wrist = rig.arms[i]
                lever = max(.26,idle.xyz[shoulder,1]-idle.xyz[wrist,1])
                gain = max(0.,span/np.ptp(arc)-1.)
                correction = -(arc-.5*(arc.min()+arc.max()))*gain/lever
                if self.street_walk:
                    # The capture carries the hands ahead of the hip. For an
                    # unarmed walk the arms can swing past the coat on the way back.
                    correction += .095
                self.arm_arcs.append(self.periodic(np.clip(correction,-.27,.30)))
        shoes = [Shoe(rig, side, pts, self.phase, kind) for side in range(2)]
        if fitted_walk:
            # One of Tech's legs is longer. Fit the socket line to the distance
            # from each hip to the tread so his belt rises evenly on both steps.
            heights = []
            for leg, shoe in zip(rig.legs, shoes):
                spans = np.diff(idle.xyz[list(leg)], axis=0)
                heights.append(np.linalg.norm(spans, axis=1).sum() - shoe.neutral[:, 1].min())
            width = np.linalg.norm(idle.xyz[rig.legs[0][0]] - idle.xyz[rig.legs[1][0]])
            roll = np.arcsin(np.clip((heights[0] - heights[1]) / width, -.15, .15))
            self.rest_hip = self.rest_hip @ turn(Z, -roll)
        self.ground = GroundStride(self, pts, shoes)
        self.walk_arm_plane = None
        if fitted_walk:
            poses = [self.pose(phase, False) for phase in self.phase]
            self.walk_arm_plane = self.periodic(WalkClearance(rig).swing_planes(rig, poses))

    def periodic(self, values):
        return CubicSpline(np.r_[self.phase, 1.], np.concatenate((values, values[:1])), bc_type="periodic")

    def pelvis_frame(self, sample):
        lateral = sample[INDEX["LeftUpLeg"]]-sample[INDEX["RightUpLeg"]]
        upright = Y
        if self.kind == "run":
            axis = sample[INDEX["Neck"]]-sample[INDEX["Hips"]]
            pitch = np.clip(np.arctan2(axis[2], axis[1]), 0., .42)
            upright = turn(X, .78*pitch) @ Y
        return frame(lateral, upright)

    def place_hand(self, p, i, at, swing_plane):
        side = SIDES[i]
        shoulder, elbow, wrist = self.rig.arms[i]
        # A short arm and a wide coat need a different swing plane on the same take.
        # Leave room beside the hip, while permitting the hand to cross in front.
        sign = 1. if i==0 else -1.
        hips = p.xyz[self.rig.hip]
        shoulder_mid = .5*(p.xyz[self.rig.arms[0][0]]+p.xyz[self.rig.arms[1][0]])
        palm = p.xyz[wrist]+.065*unit(p.xyz[wrist]-p.xyz[elbow])
        centre = hips+np.clip((palm[1]-hips[1])/(shoulder_mid[1]-hips[1]),0.,1.)*(shoulder_mid-hips)
        width = .89*abs(p.xyz[shoulder,0]-shoulder_mid[0])+.024
        z = (palm[2]-centre[2])/(width*.86)
        clearance = width*np.sqrt(max(0.,1.-z*z))+.024
        extra = max(0., clearance-sign*(palm[0]-centre[0]))
        if extra:
            angle = min(.34,extra/max(.18,p.xyz[shoulder,1]-palm[1]))
            p.orient(shoulder, turn(Z,sign*angle) @ p.basis[shoulder])
        if swing_plane:
            p.orient(shoulder, turn(Z, sign*swing_plane) @ p.basis[shoulder])
        index, pinky, bind = self.palms[i]
        forearm = unit(p.xyz[wrist]-p.xyz[elbow])
        fingers = unit(at(side+"HandIndex1")-at(side+"Hand"))
        axis = unit(.78*forearm+.22*fingers)
        # The thumb points ahead as the arm hangs, then up as the forearm rises.
        # A second landmark controls palm roll independently of wrist flexion.
        neutral = unit(np.cross(axis, X))
        thumb = at(side[0]+"ThumbEnd")-at(side+"Hand")
        thumb = unit(thumb-axis*np.dot(axis,thumb))
        roll = np.arctan2(np.dot(axis,np.cross(neutral,thumb)),np.dot(neutral,thumb))
        across = turn(axis, .65*np.clip(roll,-.52,.52)) @ neutral
        current = p.xyz[index]-p.xyz[pinky]
        cross0 = unit(current-forearm*np.dot(forearm,current))
        cross1 = unit(across-forearm*np.dot(forearm,across))
        twist = np.arctan2(np.dot(forearm,np.cross(cross0,cross1)),np.dot(cross0,cross1))
        p.orient(elbow, turn(forearm, .55*twist) @ p.basis[elbow])
        p.orient(wrist, palm_frame(across, axis) @ bind)

    def pose(self, phase, armed):
        rig, idle = self.rig, self.rig.idle
        neutral = rig.aim if armed else self.relaxed
        p = neutral.clone()
        sample = self.curve(phase)
        at = lambda name: sample[INDEX[name]]
        hip = rig.hip
        pelvis = self.pelvis_frame(sample)
        shoulders = at("LeftArm")-at("RightArm")
        if not armed and self.walk_shoulder_height is not None:
            shoulders[1] -= self.walk_shoulder_height
        ribs = frame(shoulders, at("Neck")-at("Hips"))
        root = self.ground.root(phase)
        p.move(hip, root-p.xyz[hip])
        p.orient(hip, pelvis @ self.rest_hip.T @ idle.basis[hip])
        # Share the recorded trunk inclination along the spine. Preserve the original
        # two-handed grip and view direction when the weapon is out.
        rest_torso = self.rest_torso if armed else self.unarmed_torso
        change = ribs @ rest_torso.T
        delta = Rotation.from_matrix(change).as_rotvec()
        strength = .40 if armed else 1.
        lumbar = .85 if self.kind == "run" else .45
        p.orient(rig.spine, Rotation.from_rotvec(delta*strength*lumbar).as_matrix() @ neutral.basis[rig.spine])
        p.orient(rig.chest, Rotation.from_rotvec(delta*strength).as_matrix() @ neutral.basis[rig.chest])
        # Match the actual shoulder line over the hips. Several bind poses lean
        # backwards even when the capture skeleton stands straight.
        axis = at("Neck")-at("Hips")
        pitch = np.arctan2(axis[2], axis[1])
        if self.street_walk:
            carry_torso(rig,p,pitch,self.mean_pitch,armed)
        elif self.kind=="walk":
            # Carry the chest slightly ahead of the belt as weight comes onto
            # the forward foot. Fit the neck separately to keep the gaze level.
            sway = .60*(pitch-self.mean_pitch)
            neck = rig.asset.names["Neck"]
            scout = rig.role == "scout"
            chest_angle = 0. if scout else 5.
            pitch_segment(p,rig.chest,neck,np.deg2rad(chest_angle)+sway)
            self.fit_shoulder_line(p,armed,np.deg2rad(8. if scout else 6.5)+sway)
            pitch_segment(p,neck,rig.head,np.deg2rad(5.)+.3*sway)
        else:
            self.fit_shoulder_line(p,armed,np.clip(pitch,.12,.30))
        if self.carriage:
            self.carriage.shoulders(rig,p,phase,armed)
        neck_axis = at("Head")-at("Neck")
        nod = np.clip(np.arctan2(neck_axis[2], neck_axis[1]), -.23, .35)
        p.orient(rig.head, turn(X,nod*(.16 if self.kind=="walk" else .45)) @ neutral.basis[rig.head])
        self.ground.place(p,phase)
        if armed:
            return p
        for i,side in enumerate(SIDES):
            upper, elbow, wrist = rig.arms[i]
            upper_ray = at(side+"ForeArm")-at(side+"Arm")
            lower_ray = at(side+"Hand")-at(side+"ForeArm")
            if self.arm_arcs:
                swing = turn(X,self.arm_arcs[i](phase))
                upper_ray,lower_ray = swing @ upper_ray,swing @ lower_ray
            aim_segment(p, upper, elbow, upper_ray)
            aim_segment(p, elbow, wrist, lower_ray)
            angle = self.walk_arm_plane(phase)[i] if self.walk_arm_plane is not None else 0.
            self.place_hand(p, i, at, angle)
        return p

    def fit_shoulder_line(self,p,armed,pitch):
        rig, hip = self.rig, self.rig.hip
        pitch *= .55 if armed else 1.
        shoulders = .5*(p.xyz[rig.arms[0][0]]+p.xyz[rig.arms[1][0]])
        dy, dz = (p.xyz[rig.spine]-p.xyz[hip])[1:]
        wy, wz = (shoulders-p.xyz[rig.spine])[1:]
        sine = (dy*np.sin(pitch)-dz*np.cos(pitch))/np.hypot(wy,wz)
        tilt = pitch-np.arctan2(wz,wy)+np.arcsin(np.clip(sine,-1.,1.))
        p.orient(rig.spine, turn(X, tilt) @ p.basis[rig.spine])
