"""Fit Unity's standing holster performance between Fixer's actual aimed and idle poses."""
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from ground_stride import smooth
from motion_rig import Pose, unit
from stride import Rig

HERE = Path(__file__).resolve().parent


def blend(a, b, weight):
    return a + (b - a) * weight


def swivel(a, b, weight):
    start = Rotation.from_matrix(a)
    delta = (start.inv() * Rotation.from_matrix(b)).as_rotvec()
    return (start * Rotation.from_rotvec(delta * weight)).as_matrix()


def bake_holster(asset):
    # Older v158 exports put the crouching Pistol To Idle in this slot. Keep the
    # corrected take with the other rebakeable clips, outside the source prefix.
    old = asset.clips.pop("holster", None)
    if old:
        asset.doc["animations"].remove(old)
        asset.base["animations"] -= 1
    rig = Rig(asset, "fixer")
    aim, idle = rig.aim, rig.idle
    draw_end = max(t[-1] for t, _ in asset.tracks("draw").values())
    raised = asset.pose("draw", draw_end)
    rules = json.loads((HERE.parents[1] / "game/records/cell_rules.json").read_text())
    release = rules["holster-ticks"] * .1
    duration = release + .40
    with np.load(HERE / "fixer_holster_take.npz") as capture:
        joints = [asset.names["Extra_12" if name == "Spine1" else name] for name in capture["names"]]
        rotations = capture["delta"]
    rotations = Rotation.from_quat(rotations.reshape(-1, 4)).as_matrix().reshape(len(rotations), -1, 3, 3)
    source = rotations @ raised.basis[joints]
    # Restore world rotations parent-first as joints use different local axes on the two rigs.
    sequence = sorted(enumerate(joints), key=lambda pair: asset.order.index(pair[1]))

    def frame(seconds):
        progress = smooth(seconds / duration)
        pose = Pose(asset, blend(aim.pos, idle.pos, progress), swivel(aim.rot, idle.rot, progress),
                    blend(aim.scale, idle.scale, progress))
        index = min(seconds / release, 1.) * (len(source) - 1)
        first = int(index)
        upper = swivel(source[first], source[min(first + 1, len(source) - 1)], index - first)
        upper = swivel(aim.basis[joints], upper, smooth(seconds / .22))
        if seconds > release:
            # Her own draw contains the empty hand's path around the back of the coat.
            recovery = (seconds - release) / (duration - release)
            empty_hand = asset.pose("draw", .45 * (1. - smooth(recovery)))
            upper = swivel(upper, empty_hand.basis[joints], smooth(recovery / .30))
            upper = swivel(upper, idle.basis[joints], smooth((recovery - .27) / .73))
        for slot, joint in sequence:
            pose.orient(joint, upper[slot])

        # Seat the prop under the high waist of the fitted coat. The source was
        # recorded on an earlier outfit. Let the glove approach from outside and
        # keep its recorded wrist orientation as it settles onto the fabric.
        approach = seconds / release
        contact = smooth((approach - .42) / .32) * (1. - smooth((seconds - release) / .18))
        if contact > 0.:
            settle = smooth((approach - .73) / .27)
            offset = np.array([-.050, .085 - .030 * settle, -.015 + .039 * settle])
            arm, elbow, glove = rig.arms[1]
            wrist = pose.basis[glove].copy()
            pose.limb((arm, elbow, glove), pose.xyz[glove] + contact * offset, pose.xyz[elbow] - pose.xyz[arm])
            pose.orient(glove, wrist)

        # The boots are staggered when aimed and close together at idle. Transfer weight
        # to one foot while the other closes the distance, keeping both heel tips grounded
        # whenever they carry weight.
        phase = seconds / duration
        steps = [np.clip((phase - .53) / .40, 0., 1.), np.clip((phase - .07) / .40, 0., 1.)]
        lifts = np.sin(np.pi * np.asarray(steps)) ** 2
        shift = np.array([.025 * (lifts[1] - lifts[0]), -.012 * max(lifts), 0.])
        pose.move(rig.hip, blend(aim.xyz[rig.hip], idle.xyz[rig.hip], progress) + shift - pose.xyz[rig.hip])
        for side, (top, knee, ankle) in enumerate(rig.legs):
            step = smooth(steps[side])
            target = blend(aim.xyz[ankle], idle.xyz[ankle], step)
            target[1] += (.032 if side == 0 else .055) * lifts[side]
            bend = blend(unit(aim.xyz[knee] - aim.xyz[top]), unit(idle.xyz[knee] - idle.xyz[top]), step)
            pose.limb((top, knee, ankle), target, bend)
            pose.orient(ankle, swivel(aim.basis[ankle], idle.basis[ankle], step))
            toe = asset.names[("Left" if side == 0 else "Right") + "Toes"]
            pose.orient(toe, swivel(aim.basis[toe], idle.basis[toe], step))
        return pose

    times = np.linspace(0., duration, round(duration * 60) + 1)
    asset.animation("holster", [frame(t) for t in times], times)
    asset.doc["animations"][-1]["extras"] = {"source": "Fixer Unity take_holster", "releaseSeconds": release}
