"""Carry the Unity lookouts' body rotation and floor contact onto their smaller rigs."""
import bpy
from mathutils import Quaternion

def bake(rig, source, clip, aliases, source_bones):
    src_hips=source_bones["Hips"]
    hips=rig.pose.bones["Hips"]
    rest_height=(source.matrix_world @ src_hips.bone.head_local).z
    height_scale=(rig.matrix_world @ hips.bone.head_local).z/rest_height
    basis=rig.matrix_world.to_quaternion().inverted() @ source.matrix_world.to_quaternion()
    bones=sorted(rig.pose.bones,key=lambda bone: len(bone.parent_recursive))
    low,high=map(int,source.animation_data.action.frame_range)
    # The remainder of the Unity pistol take surveys the street and lowers the arms.
    # Loop its steady opening while the lookout has a target.
    if clip=="aim": high=min(high,low+18)
    if clip=="cover_pin":
        # The lowered part of Unity's duck take is already seated over the feet.
        low,high=low+24,low+36
    action=bpy.data.actions.new("rival_"+clip)
    rig.animation_data.action=action
    for frame in sorted(set(range(low,high+1,2))|{high}):
        bpy.context.scene.frame_set(frame)
        inherited={}
        for bone in bones:
            source_bone=source_bones.get(aliases.get(bone.name,bone.name))
            parent=inherited[bone.parent.name] if bone.parent else Quaternion()
            rest=bone.bone.matrix_local.to_quaternion()
            delta=parent
            if source_bone:
                rotation=source_bone.matrix.to_quaternion() @ source_bone.bone.matrix_local.to_quaternion().inverted()
                delta=basis @ rotation @ basis.inverted()
            pose=rest.inverted() @ parent.inverted() @ delta @ rest
            pose.make_compatible(bone.rotation_quaternion)
            bone.rotation_mode="QUATERNION"
            bone.rotation_quaternion=pose
            bone.keyframe_insert("rotation_quaternion",frame=frame-low+1)
            inherited[bone.name]=delta
        offset=source.matrix_world.to_3x3() @ (src_hips.head-src_hips.bone.head_local)
        if clip in ("run","run_armed"):
            # Navigation owns ground travel. Keep the captured bounce and weight transfer.
            if frame == low: origin = offset.copy()
            offset.x -= origin.x
            offset.y -= origin.y
        hips.location=hips.bone.matrix_local.to_3x3().inverted() @ (rig.matrix_world.to_3x3().inverted() @ (offset*height_scale))
        hips.keyframe_insert("location",frame=frame-low+1)
    track=rig.animation_data.nla_tracks.new()
    track.name=clip
    track.strips.new(clip,1,action)
    track.mute=True
    rig.animation_data.action=None
    hips.location.zero()
