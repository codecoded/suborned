"""Retarget the recorded stride to the actual sole, limb lengths and grips of a game character."""
import json
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

from capture_cycle import INDEX, SIDES
from ground_stride import GroundStride
from motion_rig import AXES, align, turn, unit
from street_walk import WalkCarriage, carry_torso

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


def smooth_fraction(v):
    t = np.clip(v, 0., 1.)
    return t*t*(3.-2.*t)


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
    def __init__(self, rig, kind):
        self.rig, self.kind = rig, kind
        self.period = PERIOD[rig.role][kind]
        key = rig.role + "_" + kind
        with np.load(Path(__file__).with_name("cmu_strides.npz")) as archive:
            pts = archive[key].astype(float)
            recorded_distance = float(archive[key+"_metres"])
        self.travel = self.period*stride_speed(rig.role, kind)
        self.fore_aft = self.travel/recorded_distance
        self.phase = np.arange(len(pts))/len(pts)
        self.curve = self.periodic(pts)
        names = lambda suffix: [pts[:, INDEX[side+suffix]] for side in SIDES]
        src_leg = sum(np.linalg.norm(a-b, axis=1).mean() for a, b in
                      zip([names("UpLeg")[0], names("Leg")[0]], [names("Leg")[0], names("Foot")[0]]))
        idle = rig.idle
        a, b, c = rig.legs[0]
        self.scale = (np.linalg.norm(idle.xyz[b]-idle.xyz[a])+np.linalg.norm(idle.xyz[c]-idle.xyz[b]))/src_leg
        self.relaxed = idle.clone()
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
        self.rest_hip = frame(idle.xyz[rig.legs[0][0]]-idle.xyz[rig.legs[1][0]], Y)
        axis = pts[:,INDEX["Neck"]] - pts[:,INDEX["Hips"]]
        self.mean_pitch = np.arctan2(axis[:,2],axis[:,1]).mean()
        self.street_walk = kind=="walk" and rig.role in ("fixer","enforcer")
        self.carriage = WalkCarriage(rig,self.phase,pts) if kind=="walk" and rig.role in ("fixer","enforcer","tech") else None
        self.arm_arcs = []
        self.ground = None
        if kind=="walk" or rig.role in ("fixer","tech"):
            # Restore a readable counter-swing on the short-armed captures while
            # retaining the recorded elbow bend and each side's individual timing.
            span = {"fixer":.24,"tech":.26}.get(rig.role,0.) if kind=="walk" else .35
            for i,side in enumerate(SIDES):
                arc = (pts[:,INDEX[side+"Hand"]]-pts[:,INDEX[side+"Arm"]])[:,2]
                shoulder,_,wrist = rig.arms[i]
                lever = max(.26,idle.xyz[shoulder,1]-idle.xyz[wrist,1])
                gain = max(0.,span/np.ptp(arc)-1.)
                correction = -(arc-.5*(arc.min()+arc.max()))*gain/lever
                if self.street_walk:
                    # Both captures carry the hands ahead of the hip. For an
                    # unarmed walk the arms can swing past the coat on the way back.
                    correction += .095
                self.arm_arcs.append(self.periodic(np.clip(correction,-.27,.30)))
            self.ground = GroundStride(self,pts)
            return
        self.shoes = []
        hip_height_offsets = []
        soles, tracks = [], []
        for i, side in enumerate(SIDES):
            ankle, toe, tip = (names(n)[i] for n in ("Foot", "ToeBase", "ToeEnd"))
            forward = toe-ankle
            angles = np.unwrap(np.arctan2(forward[:, 1], forward[:, 2]))
            low = ankle[:, 1] < np.quantile(ankle[:, 1], .26)
            flat_angle = np.median(angles[low])
            pitch = flat_angle-angles
            yaw = np.arctan2(forward[:, 0], forward[:, 2])
            # The projected forward direction reverses as the heel kicks up. Use
            # stance yaw for the full stride so the foot never twists around in flight.
            yaw = np.median(yaw[low])
            foot = rig.legs[i][-1]
            offsets = rig.feet[i] - idle.xyz[foot]
            toe_dir = idle.xyz[rig.asset.names.get(side+"Toes", rig.asset.names.get(side+"ToeBase"))]-idle.xyz[foot]
            yaw -= np.arctan2(toe_dir[0], toe_dir[2])
            self.shoes.append({"yaw": float(np.clip(yaw, -.21, .21)), "offsets": offsets})
            heel = ankle[:, 1] + .066*np.sin(pitch) - .06*np.cos(pitch)
            # Reconstruct heel, ball and toe clearances. The ankle rises during
            # toe-off while the ball still bears weight; the swing keeps its full arch.
            heights = np.stack((heel, toe[:, 1], tip[:, 1]), axis=1)
            heights -= np.quantile(heights, .09, axis=0)
            gap = np.maximum(0., heights.min(axis=1)-.003)*self.scale
            compression = .014 if rig.role=="scout" else .037
            gap = np.maximum(0., gap-compression*(1.-smooth_fraction(gap/.15)))
            swing = smooth_fraction(gap/.018)*gap
            goal = ankle.copy()
            hip_width = idle.xyz[rig.legs[i][0], 0]-idle.xyz[rig.hip, 0]
            captured_width = np.mean(names("UpLeg")[i][:, 0]-pts[:, 0, 0])
            goal[:, 0] = ankle[:, 0]*self.scale + hip_width - captured_width*self.scale
            if rig.role == "enforcer":
                goal[:, 0] += .015 if i == 0 else -.015
            goal[:, 2] = ankle[:, 2]*self.fore_aft
            tilted = np.stack([turn(Y, self.shoes[i]["yaw"]) @ turn(X, angle) for angle in pitch])
            feet = offsets @ tilted.transpose(0, 2, 1)
            underside = feet[:, :, 1].min(axis=1)
            sole_height = .002 + swing - underside
            ankle_offset = np.median(sole_height[low]-ankle[low, 1]*self.scale)
            free_ankle = ankle[:, 1]*self.scale+ankle_offset
            aerial = smooth_fraction(swing/.075)
            goal[:, 1] = np.maximum(.002-underside, sole_height*(1.-aerial)+free_ankle*aerial)
            # Pin the ball during the flat support interval. Use one actual contact
            # landmark for the whole interval so sole roll can still move the ankle.
            ball = offsets[(offsets[:, 2] > np.quantile(offsets[:, 2], .65)) &
                           (offsets[:, 1] < np.quantile(offsets[:, 1], .38))].mean(axis=0)
            at_ball = goal + tilted @ ball
            support = smooth_fraction(1.-swing/.028)*smooth_fraction((.53-abs(pitch))/.24)
            world_velocity = (np.roll(at_ball, -1, axis=0)-np.roll(at_ball, 1, axis=0))*len(pts)/2
            world_velocity[:, 2] += self.travel
            speed = np.linalg.norm(world_velocity, axis=1)
            centre = int(np.argmin(abs(pitch)*.05 + speed + swing*20))
            progression = (self.phase-self.phase[centre]+.5) % 1.-.5
            support *= smooth_fraction((.28-abs(progression))/.09)*smooth_fraction((.70-speed)/.40)
            flat = centre+np.arange(-2, 3)
            world = at_ball.copy()
            world[:, 2] += self.travel*progression
            pin = world[flat % len(pts)].mean(axis=0)
            goal[:, [0, 2]] += support[:, None]*(pin-world)[:, [0, 2]]
            soles.append(goal[:, 1]+underside)
            tracks.append(np.column_stack((goal, pitch)))
            hip_height_offsets.append(np.median(goal[low, 1]-ankle[low, 1]*self.scale)
                                      + np.mean((names("UpLeg")[i][:, 1]-pts[:, 0, 1])*self.scale)
                                      - (idle.xyz[rig.legs[i][0], 1]-idle.xyz[rig.hip, 1]))
        for shoe, track in zip(self.shoes, tracks):
            shoe["curve"] = self.periodic(track)
        self.hip_elevation = np.mean(hip_height_offsets)
        # Preserve the performer's vertical rhythm through heel contact. Anticipate
        # a small adjustment across adjacent samples instead of snapping one hip down.
        limits = []
        for n, q in enumerate(self.phase):
            step = pts[n]
            rotation = self.pelvis_frame(step,q) @ self.rest_hip.T
            root = step[0] * [self.scale, self.scale, self.fore_aft] + self.hip_elevation*Y
            excess = 0.
            for j, (a, b, c) in enumerate(rig.legs):
                thigh = np.linalg.norm(idle.xyz[b]-idle.xyz[a])
                shin = np.linalg.norm(idle.xyz[c]-idle.xyz[b])
                reach = .993*(thigh+shin)
                pivot = root + rotation @ (idle.xyz[a]-idle.xyz[rig.hip])
                dx, dy, dz = pivot-self.shoes[j]["curve"](q)[:3]
                excess = max(excess, dy-np.sqrt(max(.003, reach*reach-dx*dx-dz*dz)))
            limits.append(excess)
        limits = np.array(limits)
        # A support leg can absorb at most 1.5 cm between consecutive contact phases.
        sag = np.maximum.reduce([np.roll(limits, j)-.0025*abs(j) for j in range(-15, 16)])
        sag += .22*np.maximum(0., np.minimum(*soles)-.002)
        self.sag = self.periodic(sag)

    def periodic(self, values):
        return CubicSpline(np.r_[self.phase, 1.], np.concatenate((values, values[:1])), bc_type="periodic")

    def pelvis_frame(self, sample, phase):
        lateral = sample[INDEX["LeftUpLeg"]]-sample[INDEX["RightUpLeg"]]
        if self.kind=="walk" and self.rig.role=="fixer":
            lateral = self.carriage.fixer_pelvis(lateral,phase)
        upright = Y
        if self.kind == "run":
            axis = sample[INDEX["Neck"]]-sample[INDEX["Hips"]]
            pitch = np.clip(np.arctan2(axis[2], axis[1]), 0., .42)
            upright = turn(X, .78*pitch) @ Y
        return frame(lateral, upright)

    def place_hand(self, p, i, at):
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
        pelvis = self.pelvis_frame(sample,phase)
        ribs = frame(at("LeftArm")-at("RightArm"), at("Neck")-at("Hips"))
        if self.ground:
            root = self.ground.root(phase)
        else:
            root = at("Hips") * [self.scale, self.scale, self.fore_aft]
            root[1] += self.hip_elevation-self.sag(phase)
        p.move(hip, root-p.xyz[hip])
        p.orient(hip, pelvis @ self.rest_hip.T @ idle.basis[hip])
        # Share the recorded trunk inclination along the spine. Preserve the original
        # two-handed grip and view direction when the weapon is out.
        change = ribs @ self.rest_torso.T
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
        else:
            self.fit_shoulder_line(p,armed,pitch)
        if self.carriage:
            self.carriage.shoulders(rig,p,phase,armed)
        neck_axis = at("Head")-at("Neck")
        nod = np.clip(np.arctan2(neck_axis[2], neck_axis[1]), -.23, .35)
        p.orient(rig.head, turn(X, nod*(.16 if self.street_walk else .45)) @ neutral.basis[rig.head])
        if self.ground:
            self.ground.place(p,phase)
        else:
            self.place_running_legs(p,phase,at)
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
            self.place_hand(p, i, at)
        return p

    def fit_shoulder_line(self,p,armed,pitch):
        rig, hip = self.rig, self.rig.hip
        if self.kind == "walk":
            carriage = {"scout":4.5, "tech":4., "fixer":2., "enforcer":5.}[rig.role]
            pitch = np.deg2rad(carriage)+.75*(pitch-self.mean_pitch)
        else:
            pitch = np.clip(pitch, .12, .30)
        pitch *= .55 if armed else 1.
        shoulders = .5*(p.xyz[rig.arms[0][0]]+p.xyz[rig.arms[1][0]])
        dy, dz = (p.xyz[rig.spine]-p.xyz[hip])[1:]
        wy, wz = (shoulders-p.xyz[rig.spine])[1:]
        sine = (dy*np.sin(pitch)-dz*np.cos(pitch))/np.hypot(wy,wz)
        tilt = pitch-np.arctan2(wz,wy)+np.arcsin(np.clip(sine,-1.,1.))
        p.orient(rig.spine, turn(X, tilt) @ p.basis[rig.spine])

    def place_running_legs(self,p,phase,at):
        rig, idle = self.rig, self.rig.idle
        hip = rig.hip
        goals = [shoe["curve"](phase) for shoe in self.shoes]
        # Retargeting can lengthen a stride relative to the performer's leg. Lower
        # the pelvis only as far as necessary for the longest supporting leg.
        excess = 0.
        for (a, b, c), target in zip(rig.legs, goals):
            reach = .996*(np.linalg.norm(p.xyz[b]-p.xyz[a])+np.linalg.norm(p.xyz[c]-p.xyz[b]))
            dx, dy, dz = p.xyz[a]-target[:3]
            amount = max(0.,dy-np.sqrt(max(.003, reach*reach-dx*dx-dz*dz)))
            excess = max(excess,amount)
        if excess:
            p.move(hip, -excess*Y)
        for i, side in enumerate(SIDES):
            a, b, foot = rig.legs[i]
            src_thigh = at(side+"Leg")-at(side+"UpLeg")
            src_leg = unit(at(side+"Foot")-at(side+"UpLeg"))
            pole = src_thigh-src_leg*np.dot(src_leg, src_thigh)
            # A nearly straight captured leg has no reliable bend plane. A signed
            # pole from that frame can flip the knee backward between baked keys.
            outward = np.clip(pole[0]/max(.10, np.linalg.norm(pole)), -.35, .35)
            p.limb((a, b, foot), goals[i][:3], Z+outward*X)
            p.orient(foot, turn(Y, self.shoes[i]["yaw"]) @ turn(X, goals[i][3]) @ idle.basis[foot])
