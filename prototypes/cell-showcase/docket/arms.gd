extends RefCounted
## The baked elbow and palm share one path in chest space. Fingers still meet the
## actual moving prop between samples, including during a backwards film seek.
const PATHS=preload("res://docket/elbows.json")
var track={}
var recording=false
var requests={}
var rotations={}
var claimed={}
var home={}
var current={}
var upper:String
var lower:String
var chest:String
var slim:bool
var hip_clearance={"Left":.040,"Right":.040}
var body:Transform3D
var local_body:Transform3D

func _init(rig:Skeleton3D, actor_name:String):
    for side in ["Left","Right"]:
        var key=actor_name+side
        if PATHS.data.has(key):
            var elbows=PackedVector3Array()
            var palms:Array[Quaternion]=[]
            for row in PATHS.data[key]:
                elbows.append(Vector3(row[0],row[1],row[2])*.001)
                palms.append(Quaternion(row[3],row[4],row[5],row[6]).normalized())
            track[side]=[elbows,palms]
    slim=rig.find_bone("RightUpperArm")>=0
    upper="UpperArm" if slim else "Arm"
    lower="LowerArm" if slim else "ForeArm"
    chest="Chest" if slim else "Spine1"

func side_sign(side:String) -> float:
    return -1. if side=="Right" else 1.

func clear_wrist(wrist:Vector3,side:String) -> Vector3:
    var v=local_body*wrist
    var hip=1.-smoothstep(.91,1.15,v.y)
    var r=Vector2(.201,.152) if slim else Vector2(.263+.018*hip,.225+.018*hip)
    r+=Vector2(.023,.022)
    var mid=-.017 if slim else .008
    var z=v.z-mid
    if (Vector2(v.x,z)/r).length_squared()>=1. or v.y>1.48: return wrist
    if side_sign(side)*v.x>.085:
        v.x=side_sign(side)*r.x*sqrt(maxf(0.,1.-pow(z/r.y,2.)))
    else:
        v.z=mid+r.y*sqrt(maxf(0.,1.-pow(v.x/r.x,2.)))
    return body*v

func prepare(p,time:float):
    claimed.clear()
    body=p.skin_frame(chest)
    local_body=body.affine_inverse()
    for side in ["Right","Left"]:
        if not slim:
            var clavicle=p.solver.bones[side+"Shoulder"]
            var neutral=p.rig.get_bone_rest(clavicle).basis.orthonormalized().get_rotation_quaternion()
            p.rig.set_bone_pose_rotation(clavicle,p.rig.get_bone_pose_rotation(clavicle).slerp(neutral,.80))
        for name in [side+upper,side+lower,side+"Hand"]:
            var id=p.solver.bones[name]
            rotations[id]=p.rig.get_bone_pose_rotation(id)
        var start=p.rig.global_transform*p.solver.pose(p.rig,side+"Hand")
        var wrist=start.origin
        var palm=start*Vector3(0,.075,0)
        var away=clear_wrist(wrist,side)-wrist
        var palm_away=clear_wrist(palm,side)-palm
        if palm_away.length_squared()>away.length_squared(): away=palm_away
        var tucked=1.-smoothstep(.20,.34,absf((local_body*wrist).z))
        start.origin+=away+body.basis.x*side_sign(side)*float(hip_clearance[side])*tucked
        home[side]=start
        if recording:
            var end=p.solver.bones[side+"Hand"]
            var rest=p.rig.get_bone_rest(end)
            var neutral_palm=local_body.basis*p.rig.global_basis*p.solver.pose(p.rig,side+lower).basis*rest.basis
            # Shoulder, elbow, source wrist and cleared wrist; source and neutral
            # palms; forearm axis in hand space. reach() fills the prop fields.
            requests[side]=[
                local_body*p.joint(side+upper), local_body*p.joint(side+lower), local_body*wrist,
                local_body*start.origin, local_body.basis*start.basis, neutral_palm,
                (rest.basis.inverse()*rest.origin).normalized(),
                Vector3.ZERO,Basis.IDENTITY,Vector3.ZERO,Vector3.ZERO,0.,Vector3.ZERO,null,0.,0.]
        var elbow=p.joint(side+lower)
        var palm_basis=start.basis
        if track.has(side):
            var data:Array=track[side]
            var frame=clampf(time*30.,0.,data[0].size()-1.)
            var i=floori(frame)
            var j=mini(i+1,data[0].size()-1)
            elbow=body*data[0][i].lerp(data[0][j],frame-i)
            palm_basis=body.basis*Basis(data[1][i].slerp(data[1][j],frame-i))
        current[side]=[elbow,palm_basis]

func finish(p):
    for side in ["Right","Left"]:
        if not claimed.has(side): place(p,side,home[side].origin,current[side][1])

func reach(p,side:String,contact:Vector3,facing:Basis,anchor:Vector3,influence:float,approach:Vector3,shaft:Vector3,paper,closure:float,grip:String):
    claimed[side]=true
    var start:Transform3D=home[side]
    if recording:
        var r:Array=requests[side]
        r[7]=local_body*contact
        r[8]=local_body.basis*facing
        r[9]=anchor
        r[10]=local_body.basis*approach
        r[11]=influence
        r[12]=local_body.basis*shaft
        r[13]=paper.global_transform.affine_inverse()*body if paper!=null else null
        r[14]=minf(closure,influence)
        r[15]=1. if grip=="Paper" else (2. if grip=="Pen" else 3.)
    var orient:Basis=current[side][1] if track.has(side) else start.basis.slerp(facing,influence)
    var travel=sin(PI*influence)
    var target=(start*anchor).lerp(contact,influence)+approach*travel
    var wrist=target-orient*anchor
    wrist+=travel*(clear_wrist(wrist,side)-wrist)
    place(p,side,wrist,orient)

func place(p,side:String,wrist:Vector3,facing:Basis):
    var arm=side+upper
    var fore=side+lower
    var hand=side+"Hand"
    for name in [arm,fore,hand]:
        var id=p.solver.bones[name]
        p.rig.set_bone_pose_rotation(id,rotations[id])
    var pole:Vector3=p.rig.to_local(current[side][0])-p.solver.pose(p.rig,arm).origin
    p.solver.bend_chain(p.rig,arm,fore,hand,p.rig.to_local(wrist),pole.normalized())
    var id=p.solver.bones[hand]
    var solved=p.solver.pose(p.rig,hand)
    var parent=p.solver.pose(p.rig,fore)
    var axis=parent.origin.direction_to(solved.origin)
    var neutral=parent.basis*p.rig.get_bone_rest(id).basis
    var wanted=p.rig.global_basis.inverse()*facing
    var delta=(wanted*neutral.inverse()).orthonormalized().get_rotation_quaternion()
    var twist=wrapf(2.*atan2(Vector3(delta.x,delta.y,delta.z).dot(axis),delta.w),-PI,PI)
    # Pronation happens along the forearm. Leave a little compliance at the wrist.
    p.solver.rotate_pose(p.rig,fore,Quaternion(axis,clampf(.90*twist,-1.40,1.40)))
    solved.basis=wanted
    p.rig.set_bone_global_pose(id,solved)

func sample_input(side:String) -> PackedFloat32Array:
    var r:Array=requests[side]
    var data=PackedFloat32Array()
    for i in [0,1,2,3,4,5,6,7,8,9,10,11,12]:
        var v=r[i]
        if v is Vector3: data.append_array(PackedFloat32Array([v.x,v.y,v.z]))
        elif v is Basis:
            var q=v.orthonormalized().get_rotation_quaternion()
            data.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
        else: data.append(v)
    var sheet=r[13]
    var tr:Transform3D=sheet if sheet!=null else Transform3D.IDENTITY
    var q=tr.basis.orthonormalized().get_rotation_quaternion()
    data.append_array(PackedFloat32Array([tr.origin.x,tr.origin.y,tr.origin.z,q.x,q.y,q.z,q.w,float(sheet!=null),r[14],r[15]]))
    return data
