"""In headless Blender, take two straight steps of Mixamo Catwalk Walk onto Fixer's bind pose."""
import hashlib
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from mixamo_take import arm_and_leg_calibration, donor_names

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
source = Path(args[0]) if args else Path.home() / "Projects/Tools/Anim/mixamo_library/Catwalk_Walk__c9c7a6d6.fbx"
assert hashlib.sha256(source.read_bytes()).hexdigest() == "a51833dfa93e0d546617e730be68ca843918c2965721807c96d748b9913c4a0b"
assert 'FINISHED' in bpy.ops.import_scene.gltf(filepath=str(HERE.parents[1] / "game/assets/fixer.glb"))
target = next(ob for ob in bpy.context.scene.objects if ob.type == "ARMATURE" and "LeftFoot" in ob.pose.bones)
assert 'FINISHED' in bpy.ops.import_scene.fbx(filepath=str(source))
donor = next(ob for ob in bpy.context.scene.objects if ob.type == "ARMATURE" and ob.animation_data and
             ob.animation_data.action and "mixamo.com" in ob.animation_data.action.name)
scene = bpy.context.scene
assert tuple(donor.animation_data.action.frame_range) == (1., 455.) and scene.render.fps == 30
bones = {b.name.rsplit(":", 1)[-1]: b for b in donor.pose.bones}
aliases = donor_names(target.pose.bones, bones)
names = sorted(aliases)
to_rig = target.matrix_world.inverted() @ donor.matrix_world
calibration = arm_and_leg_calibration(target.pose.bones, bones, aliases, to_rig)
gltf = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
target_world = gltf.to_quaternion() @ target.matrix_world.to_quaternion()
donor_world = gltf.to_quaternion() @ donor.matrix_world.to_quaternion()
bind = [donor_world @ bones[aliases[n]].bone.matrix_local.to_quaternion() for n in names]
fit = [target_world @ calibration.get(n, Quaternion()) @ target_world.inverted() for n in names]

def leg_length(armature, chain):
    a, b, c = [armature.matrix_world @ armature.data.bones[n].head_local for n in chain]
    return (b-a).length + (c-b).length

scale = leg_length(target, ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"]) / leg_length(
    donor, [bones[n].name for n in ("LeftUpLeg", "LeftLeg", "LeftFoot")])
# Left heel reaches forward on frames 80 and 115. The adjacent frames give both
# ends of the loop their real incoming/outgoing velocities. The show turn occurs later.
first, last, overlap = 80, 115, 4
frames = range(first - overlap, last + overlap + 1)
hips, orientations, lines = {}, {}, {}
for frame in frames:
    scene.frame_set(frame)
    hips[frame] = np.array(gltf @ (donor.matrix_world @ bones["Hips"].head)) * scale
    orientations[frame] = [donor_world @ bones[aliases[n]].matrix.to_quaternion() @ rest.inverted() @ correction
                           for n, rest, correction in zip(names, bind, fit)]
    lines[frame] = np.array([gltf @ (donor.matrix_world.to_3x3() @ (bones["Left"+joint].head-bones["Right"+joint].head))
                             for joint in ("UpLeg","Arm")])

stride = last - first
travel = hips[last] - hips[first]
def in_place(frame):
    return hips[frame] - (frame - first) / stride * travel

roots, rotations, landmarks = [], [], []
for i in range(stride):
    offset = i if i <= overlap else i - stride
    f = first + i
    if abs(offset) <= overlap:
        u = (offset + overlap) / (2 * overlap)
        w = u*u*(3.-2.*u)
        end, start = last + offset, first + offset
        root = (1.-w)*in_place(end) + w*in_place(start)
        across = (1.-w)*lines[end] + w*lines[start]
        keys = [a.slerp(b, w) for a, b in zip(orientations[end], orientations[start])]
    else:
        root, keys, across = in_place(f), orientations[f], lines[f]
    roots.append(root)
    landmarks.append(across)
    rotations.append([(r.x, r.y, r.z, r.w) for r in keys])
centred = np.asarray(roots) - np.mean(roots, axis=0)
np.savez_compressed(HERE / "fixer_catwalk_take.npz", names=names,
                    hips=centred.astype("<f4"), rotations=np.asarray(rotations, dtype="<f4"),
                    across=np.asarray(landmarks, dtype="<f4"))
