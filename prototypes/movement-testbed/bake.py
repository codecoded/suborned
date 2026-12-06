"""Retarget a HY-Motion take and optional Mixamo control onto the shipped Scout, offline."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import bpy
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
from contacts import RAIL, measure, skin_groups


def bone_pairs(style):
    """Scout name -> source name. Both bind poses face -Y in Blender, Z up."""
    smpl = style == "hy"
    target = ["Hips", "Spine", "Extra_3", "Chest", "Neck", "Head"]
    source = ["Pelvis", "Spine1", "Spine2", "Spine3", "Neck", "Head"] if smpl else [
        "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
    for side in ("Left", "Right"):
        target.extend(side + n for n in ("Shoulder", "UpperArm", "LowerArm", "Hand",
                                          "UpperLeg", "LowerLeg", "Foot", "Toes"))
        if smpl:
            source.extend(side[0] + "_" + n for n in ("Collar", "Shoulder", "Elbow", "Wrist",
                                                        "Hip", "Knee", "Ankle", "Foot"))
        else:
            source.extend(side + n for n in ("Shoulder", "Arm", "ForeArm", "Hand",
                                               "UpLeg", "Leg", "Foot", "ToeBase"))
    return dict(zip(target, source))


def reset_pose(arm):
    for bone in arm.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
        bone.rotation_mode = "QUATERNION"


def load_scout():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    path = ROOT / "prototypes/airmail/game/assets/scout.glb"
    bpy.ops.import_scene.gltf(filepath=str(path))
    arm = next(ob for ob in scene.objects if ob.type == "ARMATURE")
    body = next(ob for ob in scene.objects if ob.type == "MESH" and ob.name != "CellWeapon")
    for ob in list(scene.objects):
        ob.animation_data_clear()
        if ob.type == "MESH" and ob != body:
            bpy.data.objects.remove(ob, do_unlink=True)
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    reset_pose(arm)
    return arm, body


def leg_length(arm, names):
    def length(side):
        points = [arm.matrix_world @ arm.data.bones[names[side + joint]].head_local
                  for joint in ("UpperLeg", "LowerLeg", "Foot")]
        return sum((a - b).length for a, b in zip(points, points[1:]))
    return (length("Left") + length("Right")) * .5


def bake_motion(target, source, style):
    scene = bpy.context.scene
    names = {b.name.split(":")[-1]: b.name for b in source.data.bones}
    mapping = {t: names[s] for t, s in bone_pairs(style).items()}
    target_bones = target.data.bones
    identity = {t: t for t in mapping}
    scale = leg_length(target, identity) / leg_length(source, mapping)
    rest_target = {b.name: (target.matrix_world @ b.matrix_local).to_quaternion()
                   for b in target_bones}
    rest_source = {t: (source.matrix_world @ source.data.bones[s].matrix_local).to_quaternion()
                   for t, s in mapping.items()}
    order = sorted(tuple(mapping), key=lambda n: len(target_bones[n].parent_recursive))
    source_action = source.animation_data.action
    first, last = map(round, source_action.frame_range)
    if last <= first:
        raise ValueError("FBX has no moving frames.")
    scene.frame_set(first)
    root_name = mapping["Hips"]
    initial = source.matrix_world @ source.pose.bones[root_name].head
    hip_axes = (target.matrix_world @ target_bones["Hips"].matrix_local).to_3x3().inverted()
    action = bpy.data.actions.new("HY vault" if style == "hy" else "Captured vault")
    target.animation_data_create().action = action
    previous = {}
    for f in range(first, last + 1):
        scene.frame_set(f)
        source_world = source.matrix_world
        desired = {}
        for name in order:
            b = target_bones[name]
            source_rot = (source_world @ source.pose.bones[mapping[name]].matrix).to_quaternion()
            desired[name] = source_rot @ rest_source[name].inverted() @ rest_target[name]
            parent = b.parent.name
            parent_pose = desired.get(parent, rest_target[parent])
            local_rest = rest_target[parent].inverted() @ rest_target[name]
            local_pose = local_rest.inverted() @ parent_pose.inverted() @ desired[name]
            local_pose.normalize()
            if name in previous:
                local_pose.make_compatible(previous[name])
            previous[name] = local_pose.copy()
            pb = target.pose.bones[name]
            pb.rotation_quaternion = local_pose
            pb.keyframe_insert("rotation_quaternion", frame=f-first, group=name)
        delta = (source_world @ source.pose.bones[root_name].head - initial) * scale
        hips = target.pose.bones["Hips"]
        hips.location = hip_axes @ delta
        hips.keyframe_insert("location", frame=f-first, group="Hips")
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = "LINEAR"
    return action, last - first + 1, scale


def process(path, style, arm, mesh, regions):
    reset_pose(arm)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True)
    added = set(bpy.data.objects) - before
    source = next(ob for ob in added if ob.type == "ARMATURE" and ob.animation_data
                  and ob.animation_data.action)
    action, frames, scale = bake_motion(arm, source, style)
    for ob in added:
        bpy.data.objects.remove(ob, do_unlink=True)
    result = measure(arm, mesh, frames, regions)
    result.update(action=action.name, legScale=round(scale, 5), bodyJoints=len(bone_pairs(style)),
                  sourceSHA256=hashlib.sha256(path.read_bytes()).hexdigest())
    arm.animation_data.action = None
    reset_pose(arm)
    return action, result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("take", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--control", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.out.mkdir(parents=True, exist_ok=True)
    meta = json.loads((args.take / "take.json").read_text())
    arm, mesh = load_scout()
    regions = skin_groups(mesh)
    sources = [("hy", args.take / "motion.fbx")]
    if args.control:
        sources.append(("mocap", args.control))
    takes, actions = {}, []
    for style, path in sources:
        action, report = process(path.resolve(), style, arm, mesh, regions)
        if style == "hy" and report["sourceSHA256"] != meta["sha256"]:
            raise ValueError("Take and generator receipt do not match.")
        actions.append(action)
        takes[style] = report
    bpy.context.scene.frame_set(0)
    for action in actions:
        track = arm.animation_data.nla_tracks.new()
        track.name = action.name
        track.strips.new(action.name, 0, action)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = args.out / "scout-vaults.glb"
    result = bpy.ops.export_scene.gltf(filepath=str(path.resolve()), export_format="GLB",
        use_selection=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True,
        export_optimize_animation_size=False, export_current_frame=False)
    if result != {"FINISHED"}:
        raise RuntimeError("Scout export failed")
    report = {"rail": RAIL, "generator": meta, "takes": takes,
              "modelSHA256": hashlib.sha256(path.read_bytes()).hexdigest()}
    (args.out / "study.json").write_text(json.dumps(report, indent=2) + "\n")
    for key, take in takes.items():
        print(key, {k: v for k, v in take.items() if k != "palmGapByFrameM"})


if __name__ == "__main__":
    main()
