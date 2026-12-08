"""Extract the locally licensed Mixamo performances in glTF world space with Blender."""
import hashlib
from pathlib import Path
import sys

import bpy
from mathutils import Matrix
import numpy as np

TAKES = {
    "enter_car": ("Entering_Car__c9cce376", "784d5256be04064b5119f93e298de275b27ab92038ea6c3843b22c80cebb7425"),
    "drive": ("Driving__c9c64f3c", "748f284945b9539ad929b9b1a7bafe777dd6aac16af979e97c67b40e58151be8"),
    "exit_car": ("Exiting_Car__c9cd08db", "2ec6da4f9dbf832dc8b566426a2e78fc81e90a30c238d4ed341a2a689bce849c"),
    "sit_down": ("Stand_To_Sit__c9ccaece", "d7cbd22b4fff43cbb47d977f917238cdf45a47cb76c16f854edade7d53b1f851"),
    "seated": ("Sitting_Idle__c9ccab1b", "e0d599607483a4a4274b50a620017f5352e301dd4a6a98021c70db8a63b69abe"),
    "stand_up": ("Sit_To_Stand__c9ccabe2", "ab2b77f2c94dd3bde08ce8587ed442b45f4543789ae28ea581e8989e0f747db4"),
    "take_cover": ("Taking_Cover__c9c8d4db", "d7bc7049d133bca7d5b49a330fd3c02503dcc84382f82c9a50f5015652a9c8de"),
    "in_cover": ("Taking_Cover_Idle__c9ca807d", "d8df122f19c5d7d3da0ba3fdc29549d4dfea0ca1149fc2a0362b862127636d0e"),
    "leave_cover": ("Cover_To_Stand__c9c9a42c", "e3f972c1b3b68e518836d460a9ced2dcebd9fb9cb32383f8be189826aee001d8"),
    "low_enter": ("Stand_To_Cover__c9c9a371", "80827d2e404f8978fcea359a791d6b84d4da3f56bf159c544b340562f9842ab0"),
    "low_hold": ("Cover_Idle__c9c997ce", "1b4d7f6bd96dde593f38394c3aad81c6e9fa01038ec7603d52fb2f303cda68c0"),
    "low_leave": ("Cover_To_Stand__c9ca93a4", "eadaa778eeeafde15c0772ef6bdb7cb6c0e9dd7b710099bb513ba89cb652b581"),
}
BASE = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
LIMBS = ["Shoulder", "Arm", "ForeArm", "Hand", "UpLeg", "Leg", "Foot", "ToeBase"]
FINGERS = [f"Hand{digit}{joint}" for digit in ("Thumb", "Index", "Middle", "Ring", "Pinky") for joint in (1, 2, 3)]
NAMES = BASE + [side + part for side in ("Left", "Right") for part in LIMBS + FINGERS]
library, output = map(Path,sys.argv[sys.argv.index("--")+1:])
to_game = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))).to_4x4()
out = {"names": NAMES}
for key, (filename, expected) in TAKES.items():
    source = library / (filename + ".fbx")
    assert hashlib.sha256(source.read_bytes()).hexdigest() == expected, filename
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(source))
    scene = bpy.context.scene
    rig = next(o for o in scene.objects if o.type == "ARMATURE" and o.animation_data)
    by_name = {b.name.rsplit(":", 1)[-1]: b for b in rig.pose.bones}
    bones = [by_name[n] for n in NAMES]
    world = to_game @ rig.matrix_world
    basis = world.to_quaternion()
    inverse_rest = [(basis @ b.bone.matrix_local.to_quaternion()).inverted() for b in bones]
    rest = np.array([world @ b.bone.head_local for b in bones], dtype="<f4")
    first, last = map(int, rig.animation_data.action.frame_range)
    assert scene.render.fps / scene.render.fps_base == 30
    turns, hips = [], []
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        rotations = [basis @ b.matrix.to_quaternion() @ inv for b, inv in zip(bones, inverse_rest)]
        turns.append([(q.x, q.y, q.z, q.w) for q in rotations])
        hips.append(world @ bones[0].head)
    out[key + "_rest"] = rest
    out[key + "_hip"] = np.asarray(hips, dtype="<f4")
    out[key + "_rot"] = np.rint(np.clip(turns, -1., 1.) * 32767).astype("<i2")
    print(key, first, last, np.round(np.array(hips)[[0, -1]], 2), flush=True)
sys.path.insert(0,str(Path(__file__).resolve().parent))
from docket_turn import capture
out["dispatch_turn"] = capture(library,to_game)
np.savez_compressed(output, **out)
