"""Fit a single recorded glance to each operative's own standing posture."""
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from ground_stride import smooth


def bake_watch(rig):
    with np.load(Path(__file__).with_name("watch_take.npz")) as take:
        motion = {str(name): Rotation.from_quat(keys).as_rotvec()
                  for name, keys in zip(take["names"], take["delta"].transpose(1, 0, 2))}

    times = np.arange(len(motion["Head"])) / 30.
    chest = motion["Spine2"].copy()
    # At street distance the shoulder should follow the glance, a few frames after the head.
    late = np.maximum(np.arange(len(times)) - 4, 0)
    chest[:, 1] += .22 * (motion["Head"][late, 1] - chest[:, 1])
    chest[:, 0] *= .65
    upper = [(rig.spine, motion["Spine"]), (rig.chest, chest),
             (rig.asset.names["Neck"], motion["Neck"] * [.7, 1., .8]),
             (rig.head, motion["Head"] * [.6, 1., .8])]

    source_chest = Rotation.from_rotvec(motion["Spine2"])
    arms = []
    for side, chain in zip(("Left", "Right"), rig.arms):
        for joint, bone in zip(chain, ("Arm", "ForeArm")):
            relative = source_chest.inv() * Rotation.from_rotvec(motion[side + bone])
            arms.append((joint, relative.as_rotvec()))

    poses = []
    for i, time in enumerate(times):
        # Meet the playable idle at both ends, including when the gallery repeats the take.
        weight = smooth(time / .13) * smooth((times[-1] - time) / .40)
        pose = rig.idle.clone()
        for joint, keys in upper:
            delta = Rotation.from_rotvec(keys[i] * weight).as_matrix()
            pose.orient(joint, delta @ rig.idle.basis[joint])
        shoulder_turn = pose.basis[rig.chest] @ rig.idle.basis[rig.chest].T
        for joint, keys in arms:
            follow = Rotation.from_rotvec(keys[i] * (.52 * weight)).as_matrix()
            pose.orient(joint, shoulder_turn @ follow @ rig.idle.basis[joint])
        poses.append(pose)

    rig.asset.animation("watch", poses, times)
    rig.asset.doc["animations"][-1]["extras"] = {"source": "Adobe Mixamo Unarmed Idle Looking Ver. 2, frames 21–111"}
