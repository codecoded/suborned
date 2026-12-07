"""Retarget the recorded stride to the actual sole, limb lengths and grips of a game character."""
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

from capture_cycle import INDEX, SIDES
from motion_rig import AXES, align, turn, unit
from stride import SPEED

X, Y, Z = AXES
PERIOD = {
    "scout": {"walk": .91, "run": .67},
    "fixer": {"walk": 1.01, "run": .64},
    "tech": {"walk": .86, "run": .59},
    "enforcer": {"walk": .94, "run": .71},
}


def frame(lateral, upright):
    x = unit(lateral)
    z = unit(np.cross(x, upright))
    return np.column_stack((x, np.cross(z, x), z))


def aim_segment(pose, start, end, direction):
    pose.orient(start, align(pose.xyz[end]-pose.xyz[start], direction) @ pose.basis[start])


def smooth_fraction(v):
    t = np.clip(v, 0., 1.)
    return t*t*(3.-2.*t)


class CapturedStride:
    def __init__(self, rig, kind):
        self.rig, self.kind = rig, kind
        self.period = PERIOD[rig.role][kind]
        key = rig.role + "_" + kind
        with np.load(Path(__file__).with_name("cmu_strides.npz")) as archive:
            pts = archive[key].astype(float)
            recorded_distance = float(archive[key+"_metres"])
        self.travel = self.period*SPEED[kind]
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
        finger_names = ("Thumb", "Index", "Middle", "Ring", "Little", "Pinky")
        for name, joint in rig.asset.names.items():
            if not any(digit in name for digit in finger_names):
                continue
            bend = Rotation.from_matrix(rig.aim.rot[joint] @ idle.rot[joint].T).as_rotvec()
            weight = .33 if kind == "walk" else .63
            self.relaxed.rot[joint] = Rotation.from_rotvec(weight*bend).as_matrix() @ idle.rot[joint]
        self.relaxed.subtree(rig.hip)
        self.rest_torso = frame(idle.xyz[rig.arms[0][0]]-idle.xyz[rig.arms[1][0]], idle.xyz[rig.chest]-idle.xyz[rig.hip])
        self.rest_hip = frame(idle.xyz[rig.legs[0][0]]-idle.xyz[rig.legs[1][0]], Y)
        self.shoes = []
        self.wrist_centres = [np.mean(pts[:, INDEX[side+"Hand"], 2]-pts[:, INDEX[side+"Arm"], 2]) for side in SIDES]
        hip_height_offsets = []
        soles, tracks = [], []
        for i, side in enumerate(SIDES):
            ankle, toe, tip = (names(n)[i] for n in ("Foot", "ToeBase", "ToeEnd"))
            forward = toe-ankle
            angles = np.unwrap(np.arctan2(forward[:, 1], forward[:, 2]))
            low = ankle[:, 1] < np.quantile(ankle[:, 1], .26)
            flat_angle = np.median(angles[low])
            pitch = flat_angle-angles
            if rig.role == "fixer":
                # A heel is already built into these boots. The shoe rolls over a
                # different lever than the capture performer's flat training shoe.
                pitch *= np.where(pitch < 0., .57, .76)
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
            aerial = smooth_fraction(swing/.075) if kind == "run" else 0.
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
            if kind == "walk":
                # During a walk one foot always supports the body. Remove shared
                # floor drift from both captured shoes, preserving their height difference.
                track[:, 1] -= np.minimum(*soles)-.002
            shoe["curve"] = self.periodic(track)
        self.hip_elevation = np.mean(hip_height_offsets)
        # Preserve the performer's vertical rhythm through heel contact. Anticipate
        # a small adjustment across adjacent samples instead of snapping one hip down.
        limits = []
        for n, q in enumerate(self.phase):
            step = pts[n]
            rotation = frame(step[INDEX["LeftUpLeg"]]-step[INDEX["RightUpLeg"]], Y) @ self.rest_hip.T
            root = step[0] * [self.scale, self.scale, self.fore_aft] + self.hip_elevation*Y
            excess = 0.
            for j, (a, b, c) in enumerate(rig.legs):
                reach = .993*(np.linalg.norm(idle.xyz[b]-idle.xyz[a])+np.linalg.norm(idle.xyz[c]-idle.xyz[b]))
                pivot = root + rotation @ (idle.xyz[a]-idle.xyz[rig.hip])
                dx, dy, dz = pivot-self.shoes[j]["curve"](q)[:3]
                excess = max(excess, dy-np.sqrt(max(.003, reach*reach-dx*dx-dz*dz)))
            limits.append(excess)
        limits = np.array(limits)
        # A support leg can absorb at most 1.5 cm between consecutive contact phases.
        sag = np.maximum.reduce([np.roll(limits, j)-.0025*abs(j) for j in range(-15, 16)])
        self.sag = self.periodic(sag)

    def periodic(self, values):
        return CubicSpline(np.r_[self.phase, 1.], np.concatenate((values, values[:1])), bc_type="periodic")

    def pose(self, phase, armed):
        rig, idle = self.rig, self.rig.idle
        neutral = rig.aim if armed else self.relaxed
        p = neutral.clone()
        sample = self.curve(phase)
        at = lambda name: sample[INDEX[name]]
        hip = rig.hip
        pelvis = frame(at("LeftUpLeg")-at("RightUpLeg"), Y)
        ribs = frame(at("LeftArm")-at("RightArm"), at("Neck")-at("Hips"))
        root = at("Hips") * [self.scale, self.scale, self.fore_aft]
        root[1] += self.hip_elevation-self.sag(phase)
        p.move(hip, root-p.xyz[hip])
        p.orient(hip, pelvis @ self.rest_hip.T @ idle.basis[hip])
        # Share the recorded trunk inclination along the spine. Preserve the original
        # two-handed grip and view direction when the weapon is out.
        change = ribs @ self.rest_torso.T
        delta = Rotation.from_matrix(change).as_rotvec()
        strength = .40 if armed else 1.
        p.orient(rig.spine, Rotation.from_rotvec(delta*strength*.45).as_matrix() @ neutral.basis[rig.spine])
        p.orient(rig.chest, Rotation.from_rotvec(delta*strength).as_matrix() @ neutral.basis[rig.chest])
        neck_axis = at("Head")-at("Neck")
        nod = np.clip(np.arctan2(neck_axis[2], neck_axis[1]), -.23, .35)
        p.orient(rig.head, turn(X, nod*.45) @ neutral.basis[rig.head])
        goals = [shoe["curve"](phase) for shoe in self.shoes]
        # Retargeting can lengthen a stride relative to the performer's leg. Lower
        # the pelvis only as far as necessary for the longest supporting leg.
        excess = 0.
        for (a, b, c), target in zip(rig.legs, goals):
            reach = .996*(np.linalg.norm(p.xyz[b]-p.xyz[a])+np.linalg.norm(p.xyz[c]-p.xyz[b]))
            dx, dy, dz = p.xyz[a]-target[:3]
            excess = max(excess, dy-np.sqrt(max(.003, reach*reach-dx*dx-dz*dz)))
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
            if armed:
                continue
            upper, elbow, wrist = rig.arms[i]
            arm_rotation = np.eye(3)
            if rig.role == "scout" and self.kind == "run":
                # Give the Scout's shorter arms a readable drive out of a vault.
                # The forward and backward beats still come from the performer.
                reach = at(side+"Hand")[2]-at(side+"Arm")[2]-self.wrist_centres[i]
                arm_rotation = turn(X, -np.clip(1.4*reach, -.16, .16))
            aim_segment(p, upper, elbow, arm_rotation @ (at(side+"ForeArm")-at(side+"Arm")))
            aim_segment(p, elbow, wrist, arm_rotation @ (at(side+"Hand")-at(side+"ForeArm")))
            rig.hand(p, i, arm_rotation @ (at(side+"HandIndex1")-at(side+"Hand")))
        return p
