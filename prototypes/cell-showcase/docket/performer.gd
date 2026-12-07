extends RefCounted
## Apply a world-space two-hand performance over the actual Handover idle or gait.
## The authored contact is the palm, a little beyond the end of the wrist bone.

const Limb = preload("res://records/limb_modifier.gd")
const PALM = .060
var model: Node3D
var rig: Skeleton3D
var player: AnimationPlayer
var solver
var grips = {}

func _init(parent: Node3D, packed: PackedScene, character_name: String):
    model=packed.instantiate()
    model.name=character_name
    parent.add_child(model)
    for mesh in model.find_children("CellWeapon*","MeshInstance3D",true,false): mesh.hide()
    rig=model.find_children("*","Skeleton3D",true,false).filter(func(s): return s.find_bone("Hips")>=0)[0]
    player=model.find_child("AnimationPlayer",true,false)
    player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    solver=Limb.new()
    solver.active=false
    rig.add_child(solver)

func sample(clip: String, seconds: float):
    # A paused seek or backward jump must produce the same body as forward playback.
    rig.reset_bone_poses()
    if player.assigned_animation!=clip: player.play(clip,0.)
    player.seek(fposmod(seconds,player.get_animation(clip).length),true)
    player.advance(0.)
    grips.clear()

func blend_clip(seconds: float, clip: String, clip_time: float, blend: float):
    sample("idle",seconds)
    if blend<=0.: return
    var bones=rig.get_bone_count()
    var idle_rot=[]
    var idle_pos=[]
    if blend<1.:
        for i in bones:
            idle_rot.append(rig.get_bone_pose_rotation(i))
            idle_pos.append(rig.get_bone_pose_position(i))
    sample(clip,clip_time)
    if blend<1.:
        for i in bones:
            rig.set_bone_pose_rotation(i,idle_rot[i].slerp(rig.get_bone_pose_rotation(i),blend))
            rig.set_bone_pose_position(i,idle_pos[i].lerp(rig.get_bone_pose_position(i),blend))

func joint(bone: String) -> Vector3:
    return rig.to_global(solver.pose(rig,bone).origin)

func turn_bone(bone: String, local_axis: Vector3, radians: float):
    var axis=rig.global_basis.inverse()*(model.global_basis*local_axis)
    solver.rotate_pose(rig,bone,Quaternion(axis.normalized(),radians))

func look(yaw: float, down: float):
    turn_bone("Spine2",Vector3.UP,yaw*.24)
    turn_bone("Spine1",Vector3.RIGHT,down*.27)
    turn_bone("Neck",Vector3.UP,yaw*.43)
    turn_bone("Head",Vector3.UP,yaw*.33)
    turn_bone("Head",Vector3.RIGHT,down*.73)

func hand(side: String, contact: Vector3, fingers: Vector3, influence: float):
    if influence<=0.: return
    var upper=side+"Arm"
    var lower=side+"ForeArm"
    var end=side+"Hand"
    var wrist=joint(end)
    var original=(wrist-joint(lower)).normalized()
    var wanted=original.slerp(fingers.normalized(),influence).normalized()
    var target=wrist.lerp(contact-fingers.normalized()*PALM,influence)
    var original_hand=rig.global_basis*solver.pose(rig,end).basis
    var palm_axis=original_hand.inverse()*original
    var outside=-1. if side=="Right" else 1.
    var pole=model.global_basis*Vector3(.74*outside,-.72,-.32)
    solver.bend_chain(rig,upper,lower,end,rig.to_local(target),(rig.global_basis.inverse()*pole).normalized())
    var solved=solver.pose(rig,end)
    var this_axis=(rig.global_basis*solved.basis*palm_axis).normalized()
    var rotation=Quaternion(this_axis,wanted)
    solved.basis=rig.global_basis.inverse()*Basis(rotation)*rig.global_basis*solved.basis
    rig.set_bone_global_pose(solver.bones[end],solved)
    grips[side]=rig.to_global(solved.origin)+wanted*PALM
