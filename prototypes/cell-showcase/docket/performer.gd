extends RefCounted
## Apply a world-space two-hand performance over the actual Handover idle or gait.
## The contact points come from the thumb and index surfaces of each fitted mesh.

const Limb = preload("res://records/limb_modifier.gd")
const HANDS = preload("res://docket/hands.json")
var model: Node3D
var rig: Skeleton3D
var player: AnimationPlayer
var solver
var arms
var grips = {}
var hand_mesh: MeshInstance3D
var landmarks = {}
var shapes = {}

func _init(parent: Node3D, packed: PackedScene, character_name: String):
    model=packed.instantiate()
    model.name=character_name
    parent.add_child(model)
    for mesh in model.find_children("CellWeapon*","MeshInstance3D",true,false): mesh.hide()
    rig=model.find_children("*","Skeleton3D",true,false).filter(func(s): return s.find_bone("Hips")>=0)[0]
    arms=preload("res://docket/arms.gd").new(rig,character_name)
    player=model.find_child("AnimationPlayer",true,false)
    player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    solver=Limb.new()
    solver.active=false
    rig.add_child(solver)
    var identity=packed.resource_path.get_file().get_basename()
    if HANDS.data.has(identity):
        hand_mesh=model.find_children("*","MeshInstance3D",true,false)[0]
        for side in HANDS.data[identity]:
            landmarks[side]={}
            for pose_name in HANDS.data[identity][side]:
                var pair=HANDS.data[identity][side][pose_name]
                landmarks[side][pose_name]=[Vector3(pair[0][0],pair[0][1],pair[0][2]),Vector3(pair[1][0],pair[1][1],pair[1][2])]
                if pose_name!="Open":
                    var key=side+pose_name
                    shapes[key]=hand_mesh.find_blend_shape_by_name(key)
                    assert(shapes[key]>=0,"Missing fingertip shape "+key)

func sample(clip: String, seconds: float):
    # A paused seek or backward jump must produce the same body as forward playback.
    rig.reset_bone_poses()
    if player.assigned_animation!=clip: player.play(clip,0.)
    player.seek(fposmod(seconds,player.get_animation(clip).length),true)
    player.advance(0.)
    grips.clear()
    for id in shapes.values(): hand_mesh.set_blend_shape_value(id,0.)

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

func skin_frame(bone:String) -> Transform3D:
    return rig.global_transform*solver.pose(rig,bone)*rig.get_bone_global_rest(solver.bones[bone]).affine_inverse()

func turn_bone(bone: String, local_axis: Vector3, radians: float):
    var axis=rig.global_basis.inverse()*(model.global_basis*local_axis)
    solver.rotate_pose(rig,bone,Quaternion(axis.normalized(),radians))

func look(yaw: float, down: float):
    turn_bone("Spine2",Vector3.UP,yaw*.24)
    turn_bone("Spine1",Vector3.RIGHT,down*.27)
    turn_bone("Neck",Vector3.UP,yaw*.43)
    turn_bone("Head",Vector3.UP,yaw*.33)
    turn_bone("Head",Vector3.RIGHT,down*.73)

## Y follows the fingers and signed X faces from the index pad toward the thumb.
func hand_basis(side:String, forward:Vector3, thumb:Vector3) -> Basis:
    var y=forward.normalized()
    var x=thumb.slide(y).normalized()*(1. if side=="Right" else -1.)
    return Basis(x,y,x.cross(y)).orthonormalized()

func hand(side:String, contact:Vector3, facing:Basis, pose_name:String, closure:float, influence:float, index_bias:=0., approach:=Vector3.ZERO, paper=null):
    if influence<=0.: return
    var open=landmarks[side].Open
    var closed=landmarks[side][pose_name]
    if pose_name!="Open": hand_mesh.set_blend_shape_value(shapes[side+pose_name],closure)
    var thumb:Vector3=open[0].lerp(closed[0],closure)
    var finger:Vector3=open[1].lerp(closed[1],closure)
    var anchor=((thumb+finger)*.5).lerp(finger,index_bias)
    var lower=side+"ForeArm"
    var end=side+"Hand"
    var initial=rig.global_transform*solver.pose(rig,end)
    var orient=initial.basis.orthonormalized().slerp(facing,influence)
    var wrist=initial.origin.lerp(contact-facing*anchor,influence)+approach*sin(PI*influence)
    var travel=sin(PI*influence)
    wrist+=travel*(arms.clear_wrist(wrist,side)-wrist)
    var back_of_hand=-facing.y if pose_name=="Paper" or pose_name=="Pen" else Vector3.ZERO
    arms.solve(self,side,wrist,joint(lower),influence,back_of_hand,paper)
    # Share pronation with the forearm. A twist about this axis leaves the elbow
    # and wrist positions fixed while the sleeve follows the turning palm.
    var solved=solver.pose(rig,end)
    var rig_orient=rig.global_basis.inverse()*orient
    var delta=(rig_orient*solved.basis.inverse()).orthonormalized().get_rotation_quaternion()
    if delta.w<0.: delta=-delta
    var forearm=solver.pose(rig,lower).origin.direction_to(solved.origin)
    var angle=2.*atan2(Vector3(delta.x,delta.y,delta.z).dot(forearm),delta.w)
    solver.rotate_pose(rig,lower,Quaternion(forearm,clampf(angle,-1.7,1.7)*.64))
    solved.basis=rig_orient
    rig.set_bone_global_pose(solver.bones[end],solved)
    var actual=rig.global_transform*solver.pose(rig,end)
    grips[side]=actual*anchor
