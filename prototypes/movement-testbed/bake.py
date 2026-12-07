"""Fit the HY crossing to the running stride from the playable Scout. Bake offline."""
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
from contacts import RAIL, BONNET, TRUNK, WALL, measure, skin_groups
from wall_contacts import measure_wall
from finish import idle_pose, settled, anchor_shimmy, linear_keys
from surface_fit import fit_bonnet, fit_wall
from running_vault import JUMP_FILE, JUMP_WINDOW, WINDOWS, Stride, read_poses, running_vault
from running_contact import fit_running_surface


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
    run = next(a for a in bpy.data.actions if a.name.lower()=="run")
    idle = idle_pose(arm)
    for ob in list(scene.objects):
        ob.animation_data_clear()
        if ob.type == "MESH" and ob != body:
            bpy.data.objects.remove(ob, do_unlink=True)
    for action in list(bpy.data.actions):
        if action != run: bpy.data.actions.remove(action)
    reset_pose(arm)
    return arm, body, idle, run


def leg_length(arm, names):
    def length(side):
        points = [arm.matrix_world @ arm.data.bones[names[side + joint]].head_local
                  for joint in ("UpperLeg", "LowerLeg", "Foot")]
        return sum((a - b).length for a, b in zip(points, points[1:]))
    return (length("Left") + length("Right")) * .5


def bake_motion(target, source, style, title):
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
    action = bpy.data.actions.new(title)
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
    linear_keys(action)
    return action, last - first + 1, scale


def process(path, style, title, arm):
    reset_pose(arm)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True)
    added = set(bpy.data.objects) - before
    source = next(ob for ob in added if ob.type == "ARMATURE" and ob.animation_data
                  and ob.animation_data.action)
    action, frames, scale = bake_motion(arm, source, style, title)
    for ob in added:
        bpy.data.objects.remove(ob, do_unlink=True)
    return action, frames, {"legScale":round(scale, 5), "bodyJoints":len(bone_pairs(style)),
                            "sourceSHA256":hashlib.sha256(path.read_bytes()).hexdigest()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("take", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--control", type=Path)
    parser.add_argument("--library", type=Path, help="Mixamo directory with the box vault, wall climb and shimmy")
    parser.add_argument("--wall-motion", type=Path, help="An optional HY wall-run take on the wooden rig")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.out.mkdir(parents=True, exist_ok=True)
    meta = json.loads((args.take / "take.json").read_text())
    wall_meta = None
    if args.wall_motion and (args.wall_motion.parent / "take.json").is_file():
        wall_meta = json.loads((args.wall_motion.parent / "take.json").read_text())
    arm, mesh, idle, run = load_scout()
    regions = skin_groups(mesh)
    names = list(bone_pairs("mocap"))
    stride_path = ROOT / "prototypes/airmail/game/assets/scout.glb"
    arm.animation_data_create()
    start, end = run.frame_range
    count = round(end-start)
    times = [start+(end-start)*i/count for i in range(count+1)]
    stride = Stride(read_poses(arm, mesh, regions, run, times, names))
    stride_info = {"sourceSHA256":hashlib.sha256(stride_path.read_bytes()).hexdigest()}
    arm.animation_data.action = None
    bpy.data.actions.remove(run)
    jump_path = args.library / JUMP_FILE if args.library else None
    sources = [("hy", "hy", "vault", "HY vault", args.take / "motion.fbx")]
    control = args.control or (args.library / "Vault_Over_Box__c9c8bc4d.fbx" if args.library else None)
    if control:
        sources.append(("mocap", "mocap", "vault", "Captured vault", control))
    if args.library:
        sources.extend([
            ("ascent", "mocap", "ascent", "Sprint to wall climb", args.library / "Sprint_To_Wall_Climb__c9cc0053.fbx"),
            ("traverse", "mocap", "traverse", "Braced hang traverse", args.library / "Braced_Hang_Shimmy__c9c99e03.fbx"),
        ])
    if args.wall_motion:
        sources.append(("hy_ascent","hy","ascent","HY wall ascent",args.wall_motion))
    takes, actions = {}, []
    for key, style, move, title, path in sources:
        action, frames, info = process(path.resolve(), style, title, arm)
        if key == "hy" and info["sourceSHA256"] != meta["sha256"]:
            raise ValueError("Take and generator receipt do not match.")
        if key == "hy_ascent" and wall_meta and wall_meta["sha256"] != info["sourceSHA256"]:
            raise ValueError("Wall take and generator receipt do not match.")
        if move == "traverse":
            anchor_shimmy(arm, frames)
        if move == "vault":
            report = measure(arm, mesh, frames, regions)
            # Frame 53 follows the box capture's double landing, before the sideways crouch;
            # frame 85 is the generated take's last planted right boot before another stride.
            exits = {"761f98f3450e4979401b42521fdc79adcfb079720c9fb46956bb4f2b58151161": 53,
                     "8c0a4d68645bbf398357303ba875ef9b51e0560dacae2f0b6be05f055db46167": 85}
            exit_frame = exits.get(info["sourceSHA256"])
            if exit_frame is not None:
                fixed, count = settled(arm, mesh, regions, action, exit_frame, idle)
                landed = measure(arm, mesh, count, regions, registered=report)
                takes[key+"_settled"] = dict(landed, **info, action=fixed.name, source=style, move=move,
                                             finish="settled", exitFrame=exit_frame)
                actions.append(fixed)
                if style == "mocap":
                    fitted = fit_bonnet(arm,mesh,regions,fixed,count,report)
                    calibrated = measure(arm,mesh,count,regions,registered=report)
                    takes["mocap_bonnet"] = dict(calibrated, **info, action=fitted.name, source=style, move=move,
                                                finish="fitted", surface="bonnet", exitFrame=exit_frame)
                    actions.append(fitted)
            window = WINDOWS.get(info["sourceSHA256"])
            if window and stride:
                crossing, crossing_info, crossing_name = action, info, path.name
                if style=="mocap" and jump_path and jump_path.is_file():
                    crossing, _, crossing_info = process(jump_path, style, "Forward jump", arm)
                    window = JUMP_WINDOW
                    crossing_name = jump_path.name
                base, count, loop = running_vault(arm, mesh, regions, crossing, window, stride, names)
                registration = measure(arm, mesh, count, regions)
                for rail in (False, True):
                    running, grip_z = fit_running_surface(arm, mesh, regions, base, count, registration,
                                                          round(loop["landedS"]*bpy.context.scene.render.fps), rail)
                    if not rail:
                        center = registration["bonnet"]["centerZ"]
                        margin = (BONNET["depth"]-TRUNK["depth"])/2
                        registration["trunk"]["centerZ"] = round(max(center-margin,min(center+margin,grip_z)), 3)
                    calibrated = measure(arm, mesh, count, regions, registered=registration)
                    suffix = "_run_rail" if rail else "_run"
                    takes[key+suffix] = dict(calibrated, **crossing_info, action=running.name, source=style,
                        move=move, finish="running", surfaces=["rail"] if rail else ["bonnet","trunk"],
                        runLoop=loop, crossingFile=crossing_name, strideFile=stride_path.name+"#run",
                        strideSHA256=stride_info["sourceSHA256"])
                    actions.append(running)
        else:
            report = measure_wall(arm, mesh, frames, regions, move == "traverse")
            if style == "mocap":
                before = report["bootPenetrationM"]
                action = fit_wall(arm,mesh,regions,action,frames,report)
                report = measure_wall(arm,mesh,frames,regions,move == "traverse")
                report["sourceBootPenetrationM"] = before
        takes[key] = dict(report, **info, action=action.name, source=style, move=move, finish="raw")
        actions.append(action)
        arm.animation_data.action = None
        reset_pose(arm)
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
    report = {"rail": RAIL, "bonnet": BONNET, "trunk": TRUNK, "wall": WALL, "generator": meta, "takes": takes,
              "modelSHA256": hashlib.sha256(path.read_bytes()).hexdigest()}
    if wall_meta:
        report["wallGenerator"] = wall_meta
    (args.out / "study.json").write_text(json.dumps(report, indent=2) + "\n")
    for key, take in takes.items():
        print(key, {k: v for k, v in take.items() if k != "palmGapByFrameM"})


if __name__ == "__main__":
    main()
