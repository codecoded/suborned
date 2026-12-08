extends RefCounted
## Retarget captured support phases to this actor's boots, stance and two destinations.
const TAKE=preload("res://docket/turn.json")
const BOOTS=preload("res://docket/soles.json")
const SIDES=["Left","Right"]
var rest={}
var pads={}

func _init(person):
    person.sample("idle",.2)
    for side in SIDES:
        var boot=person.solver.pose(person.rig,side+"Foot")
        var points=[]
        for coord in BOOTS.data[side]:
            points.append(Vector3(coord[0],coord[1],coord[2]))
        pads[side]=points
        var stance=boot*((points[0]+points[1])*.5)
        stance.x=.136 if side=="Left" else -.124
        stance.z=.100 if side=="Left" else .052
        rest[side]=[boot.basis,stance]

func apply(person,first:Vector3,last:Vector3,from_yaw:float,to_yaw:float,phase:float,walk:Vector3,weight:float):
    var frames=TAKE.data
    var frame=clampf(phase,0.,1.)*(frames.size()-1)
    var i=mini(floori(frame),frames.size()-2)
    var row=[]
    for k in frames[i].size(): row.append(lerpf(frames[i][k],frames[i+1][k],frame-i))
    var alpha=float(row[0])
    var initial=Basis(Vector3.UP,from_yaw)
    var finish=Basis(Vector3.UP,to_yaw)
    var sway=Vector3(row[1]*.63,row[2]*.77,row[3]*.65)
    person.model.position=first.lerp(last,alpha)+initial*sway+walk
    person.model.rotation.y=lerpf(from_yaw,to_yaw,alpha)
    if weight<=0.: return
    var placements=[]
    var lower=0.
    for n in 2:
        var k=4+5*n
        var side=SIDES[n]
        var travel=float(row[k])
        var touchdown=Vector3(row[k+3]*.40,0,row[k+4]*.40)
        var ball:Vector3=rest[side][1]
        var planted=(first+initial*ball).lerp(last+finish*ball,travel)+initial*touchdown+walk
        var yaw=Basis(Vector3.UP,lerpf(from_yaw,to_yaw,travel))
        var intended=yaw*Basis(Vector3.RIGHT,row[k+2])*rest[side][0]
        var points=pads[side]
        var ankle=planted-intended*((points[0]+points[1])*.5)
        ankle.y=.003+float(row[k+1])*.68-minf((intended*points[0]).y,(intended*points[1]).y)
        placements.append([ankle,intended])
        var hip=person.joint(side+"UpLeg")
        var knee_joint=person.joint(side+"Leg")
        var length=hip.distance_to(knee_joint)+knee_joint.distance_to(person.joint(side+"Foot"))-.009
        var reach_xz=Vector2(hip.x-ankle.x,hip.z-ankle.z)
        lower=minf(lower,ankle.y+sqrt(maxf(.0001,length*length-reach_xz.length_squared()))-hip.y)
    var rig=person.rig
    var solver=person.solver
    var pelvis=solver.pose(rig,"Hips")
    pelvis.origin+=rig.global_basis.inverse()*Vector3.UP*lower*weight
    rig.set_bone_global_pose(solver.bones.Hips,pelvis)
    for n in 2:
        var side=SIDES[n]
        var ankle:Vector3=placements[n][0]
        var intended:Basis=placements[n][1]
        var foot=side+"Foot"
        var previous=solver.pose(rig,foot)
        var knee=person.model.global_basis*Vector3(.10 if n==0 else -.10,-.08,1.)
        var target=rig.to_local(person.joint(foot).lerp(ankle,weight))
        solver.bend_chain(rig,side+"UpLeg",side+"Leg",foot,target,rig.global_basis.inverse()*knee)
        var bone=solver.pose(rig,foot)
        bone.basis=previous.basis.orthonormalized().slerp((rig.global_basis.inverse()*intended).orthonormalized(),weight)
        rig.set_bone_global_pose(solver.bones[foot],bone)

func sole(person,side):
    var foot=person.rig.global_transform*person.solver.pose(person.rig,side+"Foot")
    return [foot*pads[side][0],foot*pads[side][1]]
