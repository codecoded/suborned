"""Author the route exit using Scout's own idle and a single planted boot."""
import bpy
import numpy as np
from mathutils import Vector
from contacts import sample


def idle_pose(arm):
    idle = next(action for action in bpy.data.actions if action.name.lower() == "idle")
    arm.animation_data_clear()
    arm.animation_data_create().action = idle
    bpy.context.scene.frame_set(round(idle.frame_range[0]))
    return {bone.name: bone.matrix_basis.to_quaternion().copy() for bone in arm.pose.bones}


def sole(points):
    # Follow the leather at the bottom of the boot, independent of ankle orientation.
    z = points[:, 2].min()
    bottom = points[points[:, 2] <= z + .014].mean(axis=0)
    return Vector((bottom[0], bottom[1], z))


def linear_keys(action):
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = "LINEAR"


def settled(arm, mesh, regions, action, at, idle, seconds=.56):
    scene = bpy.context.scene
    length = round(seconds * scene.render.fps)
    fixed = action.copy()
    fixed.name = action.name + " to idle"
    arm.animation_data.action = fixed
    scene.frame_set(at)
    start = {b.name: b.matrix_basis.to_quaternion().copy() for b in arm.pose.bones}
    # Retain the entire approach, hand plant and initial landing.
    for layer in fixed.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    keys = curve.keyframe_points
                    for i in range(len(keys) - 1, -1, -1):
                        if keys[i].co.x > at:
                            keys.remove(keys[i], fast=True)
                    curve.update()
    scene.frame_set(at)
    boots = sample(mesh, regions)
    keyed = {curve.data_path for layer in fixed.layers for strip in layer.strips
             for bag in strip.channelbags for curve in bag.fcurves}
    for bone in arm.pose.bones:
        if bone.path_from_id("rotation_quaternion") not in keyed:
            bone.rotation_quaternion = start[bone.name]
            bone.keyframe_insert("rotation_quaternion", frame=0, group=bone.name)
            bone.keyframe_insert("rotation_quaternion", frame=at, group=bone.name)
    soles = {k: sole(boots[k]) for k in ("leftBoot", "rightBoot")}
    floor = min(p.z for p in soles.values())
    # For a forward stop transfer weight to the leading planted boot.
    support = min((k for k in soles if soles[k].z <= floor + .03), key=lambda k: soles[k].y)
    anchor = sole(boots[support])
    hip = arm.pose.bones["Hips"]
    root = hip.location.copy()
    axes = (arm.matrix_world @ arm.data.bones["Hips"].matrix_local).to_3x3().inverted()
    for step in range(1, length + 1):
        t = step / length
        weight = t * t * (3 - 2 * t)
        scene.frame_set(at + step)
        for bone in arm.pose.bones:
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = start[bone.name].slerp(idle[bone.name], weight)
            bone.keyframe_insert("rotation_quaternion", frame=at + step, group=bone.name)
        hip.location = root
        bpy.context.view_layer.update()
        feet = sample(mesh, regions)
        correction = anchor - sole(feet[support])
        correction.z = anchor.z - min(feet[k][:, 2].min() for k in ("leftBoot", "rightBoot"))
        hip.location = root + axes @ correction
        hip.keyframe_insert("location", frame=at + step, group="Hips")
    linear_keys(fixed)
    return fixed, at + length + 1


def anchor_shimmy(arm, frames):
    """Carry the in-place leftward cycle along its planted wrist in world space."""
    scene = bpy.context.scene
    hips = arm.pose.bones["Hips"]
    axes = (arm.matrix_world @ arm.data.bones["Hips"].matrix_local).to_3x3().inverted()
    poses = []
    for i in range(frames):
        scene.frame_set(i)
        wrists = [(arm.matrix_world @ arm.pose.bones[k].head).x for k in ("LeftHand","RightHand")]
        poses.append((np.array(wrists), hips.location.copy()))
    travel = 0.
    for i, (hands, location) in enumerate(poses):
        if i:
            # The hand moving right relative to the in-place loop supports the leftward reach.
            travel -= float(max(hands - poses[i-1][0]))
        hips.location = location + axes @ Vector((travel, 0., 0.))
        hips.keyframe_insert("location", frame=i, group="Hips")
    linear_keys(arm.animation_data.action)
