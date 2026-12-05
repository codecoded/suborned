extends SkeletonModifier3D

# Operate the controls with the existing Tech rig. All targets are points on the cabinet in world space.
var right_contact := Vector3.ZERO
var left_contact := Vector3.ZERO
var right_direction := Vector3.FORWARD
var left_direction := Vector3.FORWARD
var crouch := .13
var lean := .32
var twist := 0.
var bones := {}
var right_tip := Vector3.ZERO
var left_tip := Vector3.ZERO

func _ready():
    var rig=get_skeleton()
    for i in rig.get_bone_count():
        bones[String(rig.get_bone_name(i))]=i

func pose(rig, bone: String) -> Transform3D:
    return rig.get_bone_global_pose(bones[bone])

func rotate_pose(rig, bone: String, turn: Quaternion):
    var transform=pose(rig,bone)
    transform.basis=Basis(turn)*transform.basis
    rig.set_bone_global_pose(bones[bone],transform)

func aim_segment(rig, bone: String, next: String, towards: Vector3):
    var base=pose(rig,bone).origin
    var axis=(pose(rig,next).origin-base).normalized()
    rotate_pose(rig,bone,Quaternion(axis,(towards-base).normalized()))

func bend_chain(rig, upper: String, lower: String, end: String, target: Vector3, pole: Vector3):
    var shoulder=pose(rig,upper).origin
    var elbow=pose(rig,lower).origin
    var hand=pose(rig,end).origin
    var a=shoulder.distance_to(elbow)
    var b=elbow.distance_to(hand)
    var axis=(target-shoulder).normalized()
    var dist=clampf(shoulder.distance_to(target),absf(a-b)+.001,a+b-.001)
    var along=(a*a-b*b+dist*dist)/(2.*dist)
    var side=(pole-axis*pole.dot(axis)).normalized()
    var joint=shoulder+axis*along+side*sqrt(maxf(0.,a*a-along*along))
    aim_segment(rig,upper,lower,joint)
    aim_segment(rig,lower,end,shoulder+axis*dist)

func arm(rig, side: String, contact: Vector3, direction: Vector3, roll: float) -> Vector3:
    var wrist=side+"Hand"
    var finger=side+"HandIndex3"
    var hand=pose(rig,wrist)
    var finger_axis=pose(rig,finger).origin-hand.origin
    var target=rig.to_local(contact)
    var forward=(rig.global_transform.basis.inverse()*direction).normalized()
    var pole=Vector3(-.68 if side=="Right" else .68,-.82,-.28)
    bend_chain(rig,side+"Arm",side+"ForeArm",wrist,target-forward*(finger_axis.length()+.017),pole)
    var current=(pose(rig,finger).origin-pose(rig,wrist).origin).normalized()
    rotate_pose(rig,wrist,Quaternion(forward,roll)*Quaternion(current,forward))
    return rig.to_global(pose(rig,finger).origin+forward*.017)

func _process_modification_with_delta(_dt: float):
    if bones.is_empty(): return
    var rig=get_skeleton()
    var feet=[pose(rig,"RightFoot"),pose(rig,"LeftFoot")]
    var hips=pose(rig,"Hips")
    hips.origin+=Vector3(0,-crouch,.045-crouch*.08)
    rig.set_bone_global_pose(bones.Hips,hips)
    for i in 2:
        var side="Right" if i==0 else "Left"
        var foot=side+"Foot"
        bend_chain(rig,side+"UpLeg",side+"Leg",foot,feet[i].origin,Vector3(-.15 if i==0 else .15,0,1))
        var planted=pose(rig,foot)
        planted.basis=feet[i].basis
        rig.set_bone_global_pose(bones[foot],planted)
    rotate_pose(rig,"Spine",Quaternion(Vector3.RIGHT,lean))
    rotate_pose(rig,"Spine2",Quaternion(Vector3.UP,twist*.23))
    rotate_pose(rig,"Neck",Quaternion(Vector3.RIGHT,.14))
    right_tip=arm(rig,"Right",right_contact,right_direction,twist)
    left_tip=arm(rig,"Left",left_contact,left_direction,-.16)
