"""In headless Blender, extract the standing Fixer hand performance from the shipped Unity rig."""
import hashlib
from pathlib import Path

import bpy
from mathutils import Matrix
import numpy as np

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parents[3] / "unity/Assets/Suborned/People/Figures/fixer/fixer.fbx"
with SOURCE.open("rb") as stream:
    assert hashlib.sha256(stream.read()).hexdigest() == "1291176c00a3e62b6a0d4fbcd9c1cc1c098b3bb2733711a1cfd5683a77ccfd11"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(SOURCE))
rig = next(node for node in bpy.context.scene.objects if node.type == "ARMATURE")
scene = bpy.context.scene
for track in rig.animation_data.nla_tracks:
    track.mute = True

# Both versions of Fixer carry the same Drawing Gun take. Its last pose gives
# each finger and shoulder a matching reference even though their bind axes differ.
names = ["Hips", "Spine", "Spine1", "Chest", "Neck", "Head"]
for side in ("Left", "Right"):
    names.extend(side + name for name in ("Shoulder", "UpperArm", "LowerArm", "Hand"))
    names.extend(side + digit + joint for digit in ("Thumb", "Index", "Middle", "Ring", "Little")
                 for joint in ("Proximal", "Intermediate", "Distal"))
to_gltf = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))).to_quaternion()


def set_take(take):
    action = next(a for a in bpy.data.actions if a.name.endswith("|take_" + take))
    rig.animation_data.action = action
    return [int(frame) for frame in action.frame_range]


def rotations(frame):
    scene.frame_set(frame)
    return [to_gltf @ (rig.matrix_world @ rig.pose.bones[name].matrix).to_quaternion() for name in names]


_, last = set_take("draw")
reference = rotations(last)
start, end = set_take("holster")
assert (end - start) == 15 and scene.render.fps / scene.render.fps_base == 30
delta = []
for frame in range(start, end + 1):
    changes = [q @ ref.inverted() for q, ref in zip(rotations(frame), reference)]
    delta.append([(q.x, q.y, q.z, q.w) for q in changes])
np.savez_compressed(HERE / "fixer_holster_take.npz", names=names, delta=np.asarray(delta, dtype="<f4"))
