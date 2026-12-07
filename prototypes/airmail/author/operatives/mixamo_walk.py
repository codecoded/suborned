"""Fit the cell's Mixamo walks to costume, carriage and contact on the pavement."""
from dataclasses import dataclass

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d

from captured_stride import PERIOD
from motion_rig import AXES, Asset, turn
from shoe_skin import ShoeSkin


@dataclass(frozen=True)
class WalkStyle:
    arm_clearance_deg: tuple[float, float]
    leg_swing: float = 1.
    arm_swing: float = 1.
    leg_spread_deg: float = 0.
    spine_pitch_deg: float = 0.
    neck_pitch_deg: float = 0.
    shoulder_turn: float = 1.
    head_rise: float = 1.


STYLES = {
    "scout": WalkStyle((9.5, -7.3)),
    "tech": WalkStyle((6.0, -6.5), leg_swing=.80, arm_swing=.78, spine_pitch_deg=2.5),
    "enforcer": WalkStyle((7.0, -7.0), arm_swing=.88, leg_spread_deg=2.5,
                          spine_pitch_deg=8., neck_pitch_deg=-28., shoulder_turn=.80, head_rise=.55),
}


class MixamoWalk:
    # Put the incoming left heel at the game's walk/run transition phase.
    first_key = 8

    def __init__(self, rig):
        self.rig = rig
        self.style = STYLES[rig.role]
        self.period = PERIOD[rig.role]["walk"]
        keys = np.unique(np.concatenate([t for t, _ in rig.asset.tracks("walk").values()])).astype(float)
        self.duration = keys[-1]
        if len(keys) != 36 or abs(self.duration - 35/30) > .0001:
            raise ValueError(f"{rig.role} needs the full Mixamo Standard Walk. Re-export the source rig with life.py.")
        self.start = keys[self.first_key] / self.duration
        # The source is a 30 Hz take. Include the original keys and sample
        # between them to fit the actual shape of the shoe.
        count = 2 * (len(keys) - 1)
        self.key_phases = np.linspace(0., 1., count + 1)
        phases = np.arange(count * 2) / (count * 2)
        poses = [self.carriage(q) for q in phases]
        self.boot_lift = None
        if rig.role != "scout":
            # Scout's T-pose transfer is the reference performance. An A-pose
            # and a different boot can otherwise put the *passing* toe on the
            # pavement. Transfer the captured difference in sole heights.
            reference = Asset(rig.asset.path.with_name("scout.glb"), authoring=False)
            reference_shoes = ShoeSkin.pair(reference)
            difference = []
            for q, p in zip(phases, poses, strict=True):
                original = reference.pose("walk", ((q + self.start) % 1.) * self.duration)
                left, right = (shoe.vertices(original)[:, 1].min() for shoe in reference_shoes)
                own_left, own_right = (shoe.vertices(p)[:, 1].min() for shoe in rig.shoes)
                difference.append(.92 * (left - right) - (own_left - own_right))
            delta = gaussian_filter1d(difference, 1., mode="wrap")
            self.boot_lift = CubicSpline(np.r_[phases, 1.], np.r_[delta, delta[0]], bc_type="periodic")
            for q, p in zip(phases, poses, strict=True):
                self.fit_passing_boot(q, p)
        self.contact_offset = self.fit_pavement(poses, phases)
        self.settle = None
        if self.style.head_rise != 1.:
            heights = np.array([p.xyz[rig.head, 1] for p in poses]) + self.contact_offset(phases)[:, 1]
            # The moment of full extension limits how much the lower poses can
            # rise. Settle the high poses against the bottom of that real arc.
            drop = (1. - self.style.head_rise) * (heights - heights.min() - .005)
            self.settle = CubicSpline(np.r_[phases, 1.], np.r_[drop, drop[0]], bc_type="periodic")
        self.collars = [rig.asset.names[s + "Shoulder"] for s in ("Left", "Right")]
        self.grip_joints = []
        for j in rig.asset.order:
            if j in self.collars or rig.asset.parent.get(j) in self.grip_joints:
                self.grip_joints.append(j)

    def source(self, phase):
        return self.rig.asset.pose("walk", ((phase + self.start) % 1.) * self.duration)

    def carriage(self, phase):
        p = self.source(phase)
        rig, style = self.rig, self.style
        if rig.role == "scout":
            return p
        # A small rotation of the entire leg changes the reach and track width.
        # Preserve the foot's heel-to-toe roll while fitting each leg.
        for sign, (thigh, _, foot) in zip((1., -1.), rig.legs, strict=True):
            ray = p.xyz[foot] - p.xyz[thigh]
            pitch = np.arctan2(ray[2], -ray[1]) * (1. - style.leg_swing)
            shoe = p.basis[foot].copy()
            widen = turn(AXES[2], sign*np.radians(style.leg_spread_deg))
            p.orient(thigh, widen @ turn(AXES[0], pitch) @ p.basis[thigh])
            p.orient(foot, shoe)
        neck = rig.asset.names["Neck"]
        neck_basis, gaze = p.basis[neck].copy(), p.basis[rig.head].copy()
        shoulders = p.xyz[rig.arms[0][0]] - p.xyz[rig.arms[1][0]]
        twist = np.arctan2(shoulders[2], shoulders[0]) * (1. - style.shoulder_turn)
        p.orient(rig.spine, turn(AXES[1], twist) @ turn(AXES[0], np.radians(style.spine_pitch_deg)) @ p.basis[rig.spine])
        p.orient(neck, turn(AXES[0], np.radians(style.neck_pitch_deg)) @ neck_basis)
        p.orient(rig.head, gaze)
        return p

    def fit_passing_boot(self, phase, p):
        delta = float(self.boot_lift(phase % 1.))
        high = int(delta < 0.)
        low = 1 - high
        # Share the adjustment between both legs when the lower boot can
        # reach without locking its knee. This avoids pumping the whole torso.
        available = self.reach_below(p, self.rig.legs[low])
        drop = min(abs(delta)*.5, available)
        for side, lift in ((low, -drop), (high, abs(delta)-drop)):
            self.shift_boot(p, self.rig.legs[side], lift)

    @staticmethod
    def reach_below(p, chain):
        thigh, knee, foot = chain
        reach = p.xyz[foot] - p.xyz[thigh]
        upper = np.linalg.norm(p.xyz[knee] - p.xyz[thigh])
        lower = np.linalg.norm(p.xyz[foot] - p.xyz[knee])
        span2 = upper**2 + lower**2 + 2.*upper*lower*np.cos(np.radians(12.))
        return max(0., np.sqrt(max(0., span2 - reach[0]**2 - reach[2]**2)) + reach[1])

    @staticmethod
    def shift_boot(p, chain, height):
        if abs(height) < .00001:
            return
        thigh, knee, foot = chain
        shoe = p.basis[foot].copy()
        p.limb(chain, p.xyz[foot] + AXES[1] * height, p.xyz[knee] - p.xyz[thigh])
        p.orient(foot, shoe)

    def fit_pavement(self, poses, phases):
        # Follow the patch of rubber bearing weight on each frame. One small
        # correction at the hips keeps the entire recorded pose together.
        heights, steps = [], []
        for shoe in self.rig.shoes:
            vertices = np.stack([shoe.vertices(p) for p in poses])
            following = np.roll(vertices, -1, axis=0)
            height = .5 * (vertices[:, :, 1] + following[:, :, 1])
            pressure = np.exp(-(height - height.min(1)[:, None]) / .002)
            pressure /= pressure.sum(1)[:, None]
            steps.append(((following - vertices) * pressure[:, :, None]).sum(1))
            heights.append(vertices[:, :, 1].min(1))
        feet = np.stack(heights, axis=1)
        travel = np.stack(steps, axis=1)
        midpoint = .5 * (feet + np.roll(feet, -1, axis=0))
        bearing = np.exp(-(midpoint - midpoint.min(1)[:, None]) / .007)
        bearing *= np.clip(-travel[:, :, 2] * len(phases) / .6, .02, 1.)
        bearing /= bearing.sum(1)[:, None]
        horizontal = -(travel * bearing[:, :, None]).sum(1)[:, [0, 2]]
        # Navigation supplies the constant forward travel. Integrate only the
        # variation within this step, so the root offset closes over a loop.
        horizontal -= horizontal.mean(0)
        offset = np.zeros((len(phases), 3))
        offset[1:, 0] = np.cumsum(horizontal[:-1, 0])
        offset[1:, 2] = np.cumsum(horizontal[:-1, 1])
        offset -= offset.mean(0)
        offset[:, 1] = .001 - feet.min(1)
        offset = gaussian_filter1d(offset, 1.2, axis=0, mode="wrap")
        return CubicSpline(np.r_[phases, 1.], np.vstack((offset, offset[0])), bc_type="periodic")

    def pose(self, phase, armed):
        rig = self.rig
        p = self.carriage(phase)
        if self.boot_lift is not None:
            self.fit_passing_boot(phase, p)
        p.move(rig.hip, self.contact_offset(phase % 1.))
        if self.settle is not None:
            # The heavy coat reads best with less bounce. Let both knees take
            # the difference and keep the soles in the same place on the floor.
            drop = float(self.settle(phase % 1.))
            if drop < 0.:
                drop = -min(-drop, *(self.reach_below(p, chain) for chain in rig.legs))
            p.move(rig.hip, -AXES[1]*drop)
            for chain in rig.legs:
                self.shift_boot(p, chain, drop)
            # Part of the long boot is weighted to the shin. Check the rubber
            # again after settling the knees, using the final skinned geometry.
            sole = min(shoe.vertices(p)[:, 1].min() for shoe in rig.shoes)
            p.move(rig.hip, AXES[1]*(.001 - sole))
        if armed:
            # Both hand sockets retain their existing grip in chest space.
            joints = self.grip_joints
            p.rot[joints] = rig.aim.rot[joints]
            p.pos[joints] = rig.aim.pos[joints]
            p.scale[joints] = rig.aim.scale[joints]
            for collar in self.collars:
                p.subtree(collar)
        else:
            for (upper, _, wrist), angle in zip(rig.arms, self.style.arm_clearance_deg, strict=True):
                arc = p.basis[upper]
                if self.style.arm_swing != 1.:
                    ray = p.xyz[wrist] - p.xyz[upper]
                    swing = np.arctan2(ray[2], -ray[1]) * (1. - self.style.arm_swing)
                    arc = turn(AXES[0], swing) @ arc
                p.orient(upper, turn(AXES[2], np.radians(angle)) @ arc)
        return p
