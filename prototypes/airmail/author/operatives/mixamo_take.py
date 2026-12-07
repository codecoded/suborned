"""Transfer the full Standard Walk from the project's Mixamo FBX to Scout in Blender."""
import bpy


def donor_names():
    names = {"Hips": "Hips", "Spine": "Spine", "Extra_3": "Spine1", "Chest": "Spine2",
             "Neck": "Neck", "Head": "Head"}
    for side in ("Left", "Right"):
        for target, source in (("Shoulder", "Shoulder"), ("UpperArm", "Arm"), ("LowerArm", "ForeArm"),
                               ("Hand", "Hand"), ("UpperLeg", "UpLeg"), ("LowerLeg", "Leg"),
                               ("Foot", "Foot"), ("Toes", "ToeBase")):
            names[side + target] = side + source
        for digit in ("Thumb", "Index", "Middle", "Ring", "Little"):
            source = "Pinky" if digit == "Little" else digit
            for index, joint in enumerate(("Proximal", "Intermediate", "Distal"), 1):
                names[side + digit + joint] = f"{side}Hand{source}{index}"
    return names


def standard_walk(scene, rig, donor):
    """Keep bone twist, hip travel and both original steps in the shipping bind pose."""
    source = {b.name.rsplit(":", 1)[-1]: b for b in donor.pose.bones}
    aliases = donor_names()
    bones = sorted(rig.pose.bones, key=lambda b: len(b.parent_recursive))
    to_rig = rig.matrix_world.inverted() @ donor.matrix_world
    orientation = to_rig.to_quaternion()
    rest = {b.name: b.bone.matrix_local.to_quaternion() for b in bones}
    offsets = {name: (orientation @ source[key].bone.matrix_local.to_quaternion()).inverted() @ rest[name]
               for name, key in aliases.items()}
    def leg_length(bones, hip, foot):
        return (bones[hip].bone.head_local - bones[foot].bone.head_local).length
    scale = leg_length(rig.pose.bones, "Hips", "LeftFoot") / (
        leg_length(source, "Hips", "LeftFoot") * to_rig.to_scale().x)
    hip = rig.pose.bones["Hips"]
    hip_space = hip.bone.matrix_local.to_3x3().inverted() @ to_rig.to_3x3()
    first, last = map(int, donor.animation_data.action.frame_range)
    action = bpy.data.actions.new("Scout Mixamo Standard Walk")
    rig.animation_data.action = action
    previous = {}
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        posed = {}
        for b in bones:
            name = b.name
            inherited = rest[name]
            if b.parent:
                parent = b.parent.name
                inherited = posed[parent] @ rest[parent].inverted() @ rest[name]
            posed[name] = inherited
            if name not in aliases:
                continue
            pose = orientation @ source[aliases[name]].matrix.to_quaternion() @ offsets[name]
            local = inherited.inverted() @ pose
            if name in previous:
                local.make_compatible(previous[name])
            previous[name] = local.copy()
            b.rotation_quaternion = local
            b.keyframe_insert(data_path="rotation_quaternion", frame=frame - first, group=name)
            posed[name] = pose
        hip.location = scale * (hip_space @ (source["Hips"].head - source["Hips"].bone.head_local))
        hip.keyframe_insert(data_path="location", frame=frame - first, group="Hips")
    rig.animation_data.action = None
    return action
