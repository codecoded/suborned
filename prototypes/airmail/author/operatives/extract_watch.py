"""Extract one standing glance from the local Mixamo FBX with headless Blender."""
import hashlib
import sys
from pathlib import Path

import bpy
from mathutils import Matrix
import numpy as np

here = Path(__file__).resolve().parent
source = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else (
    Path.home() / "Projects/Tools/Anim/mixamo_library/Unarmed_Idle_Looking_Ver_2__c9ceeb89.fbx")
assert hashlib.sha256(source.read_bytes()).hexdigest() == "47ffc0ed9c2cb0e39d509a0f71d2fdd54d6eecf9ed0b91c7adc98e32118bc82c"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(source))
scene = bpy.context.scene
armature = next(o for o in scene.objects if o.type == "ARMATURE" and o.animation_data)
bones = {b.name.rsplit(":", 1)[-1]: b for b in armature.pose.bones}
names = ("Spine", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "RightArm", "RightForeArm")
to_game = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))).to_quaternion()
world = to_game @ armature.matrix_world.to_quaternion()
assert scene.render.fps / scene.render.fps_base == 30


def orientations(frame):
    scene.frame_set(frame)
    return [world @ bones[name].matrix.to_quaternion() for name in names]


reference = orientations(21)
rotations = []
for frame in range(21, 112):
    changes = [q @ start.inverted() for q, start in zip(orientations(frame), reference)]
    rotations.append([(q.x, q.y, q.z, q.w) for q in changes])
np.savez_compressed(here / "watch_take.npz", names=names, delta=np.asarray(rotations, dtype="<f4"))
