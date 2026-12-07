"""Fit Scout's Mixamo Standard Walk to the pavement without re-posing her stride."""
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d

from captured_stride import PERIOD
from motion_rig import AXES, turn


class ScoutWalk:
    # Put the incoming left heel at the game's walk/run transition phase.
    first_key = 8
    upper_arm_clearance = np.radians([9.5, -7.3])

    def __init__(self, rig):
        self.rig = rig
        self.period = PERIOD["scout"]["walk"]
        keys = np.unique(np.concatenate([t for t, _ in rig.asset.tracks("walk").values()])).astype(float)
        self.duration = keys[-1]
        if len(keys) != 36 or abs(self.duration - 35/30) > .0001:
            raise ValueError("Scout needs the full Mixamo Standard Walk. Re-export her source rig with life.py.")
        self.start = keys[self.first_key] / self.duration
        # The source is a 30 Hz take. Include the original keys and sample
        # between them to fit the actual shape of the shoe.
        count = 2 * (len(keys) - 1)
        self.key_phases = np.linspace(0., 1., count + 1)
        phases = np.arange(count * 2) / (count * 2)
        poses = [self.source(q) for q in phases]
        self.contact_offset = self.fit_pavement(poses, phases)
        self.collars = [rig.asset.names[s + "Shoulder"] for s in ("Left", "Right")]
        self.grip_joints = []
        for j in rig.asset.order:
            if j in self.collars or rig.asset.parent.get(j) in self.grip_joints:
                self.grip_joints.append(j)

    def source(self, phase):
        return self.rig.asset.pose("walk", ((phase + self.start) % 1.) * self.duration)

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
        p = self.source(phase)
        p.move(rig.hip, self.contact_offset(phase % 1.))
        if armed:
            # Both hand sockets retain their existing grip in chest space.
            joints = self.grip_joints
            p.rot[joints] = rig.aim.rot[joints]
            p.pos[joints] = rig.aim.pos[joints]
            p.scale[joints] = rig.aim.scale[joints]
            for collar in self.collars:
                p.subtree(collar)
        else:
            for (upper, _, _), angle in zip(rig.arms, self.upper_arm_clearance, strict=True):
                p.orient(upper, turn(AXES[2], angle) @ p.basis[upper])
        return p
