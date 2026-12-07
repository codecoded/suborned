"""Transfer the project's full Mixamo walk onto each operative's bind pose in Blender."""
import bpy
from mathutils import Matrix


def donor_names(bones, donor_bones):
    names = {b.name: b.name for b in bones if b.name in donor_bones}
    if "Chest" in bones:
        names["Chest"] = "Spine2"
        names[bones["Chest"].parent.name] = "Spine1"
    for side in ("Left", "Right"):
        for target, source in (("Shoulder", "Shoulder"), ("UpperArm", "Arm"), ("LowerArm", "ForeArm"),
                               ("Hand", "Hand"), ("UpperLeg", "UpLeg"), ("LowerLeg", "Leg"),
                               ("Foot", "Foot"), ("Toes", "ToeBase")):
            names[side + target] = side + source
        for digit in ("Thumb", "Index", "Middle", "Ring", "Little"):
            source = "Pinky" if digit == "Little" else digit
            for index, joint in enumerate(("Proximal", "Intermediate", "Distal"), 1):
                names[side + digit + joint] = f"{side}Hand{source}{index}"
    return {target: donor for target, donor in names.items() if target in bones}


def arm_and_leg_calibration(bones, source, aliases, to_rig):
    """Place limbs from an A-pose in the donor's T-pose before applying its motion."""
    by_source = {s: bones[t] for t, s in aliases.items()}
    transform = to_rig.to_3x3()
    result = {}
    def ray(start, end, donor):
        if donor:
            return transform @ (source[end].bone.head_local - source[start].bone.head_local)
        return by_source[end].bone.head_local - by_source[start].bone.head_local
    for side in ("Left", "Right"):
        for start, end in (("UpLeg", "Leg"), ("Leg", "Foot"), ("Arm", "ForeArm"), ("ForeArm", "Hand")):
            a, b = side + start, side + end
            result[by_source[a].name] = ray(a, b, False).rotation_difference(ray(a, b, True))
        # Preserve palm roll as well as finger direction on gloved A-pose hands.
        wrist = side + "Hand"
        def palm(donor):
            index = ray(wrist, wrist+"Index1", donor)
            pinky = ray(wrist, wrist+"Pinky1", donor)
            z = (index + pinky).normalized()
            y = z.cross(index - pinky).normalized()
            return Matrix((y.cross(z), y, z)).transposed().to_quaternion()
        hand = palm(True) @ palm(False).inverted()
        for name, mapped in aliases.items():
            if mapped.startswith(wrist):
                result[name] = hand
    return result


def standard_walk(scene, rig, donor, role):
    """Keep bone twist, hip travel and both original steps in the shipping bind pose."""
    source = {b.name.rsplit(":", 1)[-1]: b for b in donor.pose.bones}
    aliases = donor_names(rig.pose.bones, source)
    bones = sorted(rig.pose.bones, key=lambda b: len(b.parent_recursive))
    to_rig = rig.matrix_world.inverted() @ donor.matrix_world
    orientation = to_rig.to_quaternion()
    rest = {b.name: b.bone.matrix_local.to_quaternion() for b in bones}
    offsets = {}
    calibration = arm_and_leg_calibration(rig.pose.bones, source, aliases, to_rig) if role in ("tech", "enforcer") else {}
    for name, key in aliases.items():
        source_rest = orientation @ source[key].bone.matrix_local.to_quaternion()
        offsets[name] = source_rest.inverted() @ (calibration[name] @ rest[name] if name in calibration else rest[name])
    def leg_length(bones, hip, foot):
        return (bones[hip].bone.head_local - bones[foot].bone.head_local).length
    scale = leg_length(rig.pose.bones, "Hips", "LeftFoot") / (
        leg_length(source, "Hips", "LeftFoot") * to_rig.to_scale().x)
    hip = rig.pose.bones["Hips"]
    hip_space = hip.bone.matrix_local.to_3x3().inverted() @ to_rig.to_3x3()
    first, last = map(int, donor.animation_data.action.frame_range)
    action = bpy.data.actions.new(role.title() + " Mixamo Standard Walk")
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
