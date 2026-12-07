extends SkeletonModifier3D

var bones := {}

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
