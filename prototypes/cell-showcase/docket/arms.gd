extends RefCounted
## Solve both sleeves around the actor's coat, including the arm that has no prop.
## The body frame follows the chest. All distances below are in model metres.
const PATHS=preload("res://docket/elbows.json")
const DIRECTIONS=48
var track={}
var now:float
var recording=false
var requests={}
var rotations={}
var upper: String
var lower: String
var chest: String
var slim: bool
var body: Transform3D
var local_body: Transform3D

func _init(rig: Skeleton3D,actor_name:String):
    for side in ["Left","Right"]:
        var key=actor_name+side
        if PATHS.data.has(key):
            var points=PackedVector3Array()
            for xyz in PATHS.data[key]: points.append(Vector3(xyz[0],xyz[1],xyz[2])*.001)
            track[side]=points
    slim=rig.find_bone("RightUpperArm")>=0
    upper="UpperArm" if slim else "Arm"
    lower="LowerArm" if slim else "ForeArm"
    chest="Chest" if slim else "Spine1"

func prepare(p,time:float):
    now=time
    body=p.skin_frame(chest)
    local_body=body.affine_inverse()
    for side in ["Right","Left"]:
        if not slim:
            var clavicle=p.rig.find_bone(side+"Shoulder")
            var neutral=p.rig.get_bone_rest(clavicle).basis.orthonormalized().get_rotation_quaternion()
            p.rig.set_bone_pose_rotation(clavicle,p.rig.get_bone_pose_rotation(clavicle).slerp(neutral,.80))
        for segment in [side+upper,side+lower]:
            var id=p.solver.bones[segment]
            rotations[id]=p.rig.get_bone_pose_rotation(id)
        var hand=side+"Hand"
        var wrist_basis=p.solver.pose(p.rig,hand).basis
        var wrist=p.joint(hand)
        var palm=p.rig.global_transform*p.solver.pose(p.rig,side+"Hand")*Vector3(0,.075,0)
        var away=clear_wrist(wrist,side)-wrist
        var palm_away=clear_wrist(palm,side)-palm
        if palm_away.length_squared()>away.length_squared(): away=palm_away
        var tucked=1.-smoothstep(.20,.34,absf((local_body*wrist).z))
        away+=body.basis.x*side_sign(side)*.040*tucked
        var elbow=p.joint(side+lower)
        solve(p,side,wrist+away,elbow,0.)
        var solved=p.solver.pose(p.rig,hand)
        solved.basis=wrist_basis
        p.rig.set_bone_global_pose(p.solver.bones[hand],solved)

func side_sign(side:String) -> float:
    return -1. if side=="Right" else 1.

func radii(y:float) -> Vector2:
    if slim: return Vector2(.201,.152)
    var hip=1.-smoothstep(.91,1.15,y)
    return Vector2(.263+.018*hip,.225+.018*hip)

# A low hanging wrist should make room at the side of the hips. A hand already
# reaching across the coat travels around the front, e.g. when steadying the file.
func clear_wrist(wrist:Vector3,side:String) -> Vector3:
    var v=local_body*wrist
    var r=radii(v.y)+Vector2(.023,.022)
    var s=side_sign(side)
    var centre_z=-.017 if slim else .008
    var z=v.z-centre_z
    if (Vector2(v.x,z)/r).length_squared()>=1. or v.y>1.48: return wrist
    if s*v.x>.085:
        v.x=s*r.x*sqrt(maxf(0.,1.-pow(z/r.y,2.)))
    else:
        v.z=centre_z+r.y*sqrt(maxf(0.,1.-pow(v.x/r.x,2.)))
    return body*v

func clearance(v:Vector3,margin:float) -> float:
    if v.y>1.49: return .15
    var r=radii(v.y)+Vector2.ONE*margin
    var z=v.z-(-.017 if slim else .008)
    return ((Vector2(v.x,z)/r).length()-1.)*minf(r.x,r.y)

func sheet_gap(point:Vector3) -> float:
    var outside=point.abs()-Vector3(.166,.0075,.118)
    return outside.max(Vector3.ZERO).length()+minf(maxf(outside.x,maxf(outside.y,outside.z)),0.)

func cost(root:Vector3,elbow:Vector3,wrist:Vector3,sheet,reach:float) -> float:
    # Shoulder and sleeve form a continuous surface. Measure beyond the armhole.
    var gap=clearance(root.lerp(elbow,.64),.018)
    gap=minf(gap,clearance(elbow,.042))
    gap=minf(gap,clearance(elbow.lerp(wrist,.4),.045))
    gap=minf(gap,clearance(elbow.lerp(wrist,.75),.042))
    var score=maxf(0.,.011-gap)*4.
    if sheet!=null:
        var e:Vector3=sheet*elbow
        var w:Vector3=sheet*wrist
        var page_gap=sheet_gap(e)
        for f in [.25,.5,.75,.90]:
            page_gap=minf(page_gap,sheet_gap(e.lerp(w,f)))
        score+=maxf(0.,.063-page_gap)*reach
    return score

func solve(p,side:String,wrist:Vector3,old_elbow:Vector3,reach:float,back_of_hand:=Vector3.ZERO,paper=null):
    var arm=side+upper
    var fore=side+lower
    var hand=side+"Hand"
    var root=local_body*p.joint(arm)
    var initial=local_body*old_elbow
    var end=local_body*wrist
    var axis=root.direction_to(end)
    var a=initial.distance_to(root)
    var b=old_elbow.distance_to(p.joint(hand))
    var pole:Vector3
    if track.has(side):
        var path:PackedVector3Array=track[side]
        var frame=clampf(now*30.,0.,path.size()-1.)
        var i=floori(frame)
        pole=path[i].lerp(path[mini(i+1,path.size()-1)],frame-i)-root
    else:
        var dist=clampf(root.distance_to(end),absf(a-b)+.001,a+b-.001)
        var along=(a*a-b*b+dist*dist)/(2.*dist)
        var centre=root+axis*along
        var radius=sqrt(maxf(0.,a*a-along*along))
        var prior=(initial-root).slide(axis)
        var outside=(Vector3(.52*side_sign(side),-1.08,-.18)+local_body.basis*back_of_hand).slide(axis)
        if outside.length_squared()<.0001: outside=Vector3.FORWARD.slide(axis)
        if prior.length_squared()<.0001: prior=outside
        pole=prior.normalized().slerp(outside.normalized(),reach).normalized()
        if recording:
            var sheet=paper.global_transform.affine_inverse()*body if paper!=null else null
            requests[side]=[root,end,centre,radius,axis,pole,sheet,reach]
    # Aim from the source swing each time. A previous elbow choice must not
    # leave an extra twist in the upper sleeve when an action takes over.
    for key in [arm,fore]:
        var id=p.solver.bones[key]
        p.rig.set_bone_pose_rotation(id,rotations[id])
    var final_pole=p.rig.global_basis.inverse()*(body.basis*pole)
    p.solver.bend_chain(p.rig,arm,fore,hand,p.rig.to_local(wrist),final_pole.normalized())

# Candidate elbows are evaluated only while authoring the take, before export.
func options(side:String) -> PackedFloat32Array:
    var r=requests[side]
    var root:Vector3=r[0]
    var end:Vector3=r[1]
    var centre:Vector3=r[2]
    var axis:Vector3=r[4]
    var preferred:Vector3=r[5]
    var reference=centre+preferred*r[3]
    var samples=PackedFloat32Array()
    for i in DIRECTIONS:
        var point=centre+preferred.rotated(axis,TAU*i/DIRECTIONS)*r[3]
        var overlap=cost(root,point,end,r[6],r[7])
        var loss=145.*overlap*overlap+point.distance_squared_to(reference)*.23
        samples.append_array(PackedFloat32Array([point.x,point.y,point.z,loss]))
    return samples
