extends RefCounted
## Review the imported skinned surface, independently of the hand IK's anchor.
var probes={}
var worst_pad=0.
var last_elbow={}
var max_elbow_step=0.
var exchange_clearance=INF
var wrong_face=false
var peak_lift=[0.,0.]
var planted_origin=[null,null]
var plant_drift=0.
var previous_hip:Vector3
var weight_shift=0.
var shifted_on_plant=false

func bind(person):
    var skin=person.hand_mesh.skin
    var mesh=person.hand_mesh.mesh
    var arrays=mesh.surface_get_arrays(0)
    var vertices=arrays[Mesh.ARRAY_VERTEX]
    var morphs=mesh.surface_get_blend_shape_arrays(0)
    var per_side={}
    for side in ["Left","Right"]:
        var slot=0
        while skin.get_bind_name(slot)!=side+"Hand": slot+=1
        var bind_pose=skin.get_bind_pose(slot)
        var pair=[]
        for marker in person.landmarks[side].Open:
            var nearest=-1
            var best_distance=.001
            for i in vertices.size():
                var d=(bind_pose*vertices[i]).distance_to(marker)
                if d<best_distance:
                    best_distance=d
                    nearest=i
            assert(nearest>=0,"Missing original finger pad")
            var weights=arrays[Mesh.ARRAY_WEIGHTS]
            var bones=arrays[Mesh.ARRAY_BONES]
            var stride=weights.size()/vertices.size()
            var on_wrist=0.
            for n in stride:
                if bones[nearest*stride+n]==slot: on_wrist+=weights[nearest*stride+n]
            assert(on_wrist>.99,"Contact vertex must follow the measured wrist")
            var changes=[]
            for shape in morphs:
                var v=shape[Mesh.ARRAY_VERTEX][nearest]
                changes.append(bind_pose.basis*(v-vertices[nearest]))
            pair.append([bind_pose*vertices[nearest],changes])
        per_side[side]=pair
    probes[person]=per_side

func skin_points(person,side):
    var transform=person.rig.global_transform*person.solver.pose(person.rig,side+"Hand")
    var pair=[]
    for pad in probes[person][side]:
        var point:Vector3=pad[0]
        for i in pad[1].size():
            point+=pad[1][i]*person.hand_mesh.get_blend_shape_value(i)
        pair.append(transform*point)
    return pair

func sheet(person,side,paper,point):
    var pair=skin_points(person,side)
    for i in 2:
        var local=paper.to_local(pair[i])
        var sign_y=1. if i==0 else -1.
        worst_pad=maxf(worst_pad,local.distance_to(point+Vector3.UP*.0075*sign_y))
        if (local.y-point.y)*sign_y<=0.: wrong_face=true

func cylinder(person,side,centre,axis,radius):
    var pair=skin_points(person,side)
    worst_pad=maxf(worst_pad,((pair[0]+pair[1])*.5).distance_to(centre))
    for point in pair:
        worst_pad=maxf(worst_pad,absf((point-centre).slide(axis).length()-radius))

func measure(t,cast,set):
    for actor in [cast.clerk,cast.porter,cast.driver,cast.fixer]:
        for side in ["Left","Right"]:
            var key=String(actor.model.name)+side
            var elbow=actor.model.to_local(actor.joint(side+actor.arms.lower))
            max_elbow_step=maxf(max_elbow_step,elbow.distance_to(last_elbow.get(key,elbow)))
            last_elbow[key]=elbow
    if t>=2.88 and t<=4.48:
        cylinder(cast.clerk,"Right",set.pen.to_global(Vector3(0,set.PEN_GRIP,0)),set.pen.global_basis.y,.007)
        var point=skin_points(cast.clerk,"Left")[1]
        worst_pad=maxf(worst_pad,point.distance_to(set.paper.to_global(Vector3(.068,.016,-.076))))
    if t>=4.97 and t<=6.48: sheet(cast.clerk,"Left",set.paper,cast.CLERK_EDGE)
    if t>=6.39 and t<=13.94: sheet(cast.porter,"Right",set.paper,cast.COURIER_EDGE)
    if t>=13.83: sheet(cast.driver,"Left",set.paper,cast.DRIVER_EDGE)
    if t>=15. and t<=15.66: sheet(cast.driver,"Right",set.paper,cast.SUPPORT_EDGE)
    if t>=17.47:
        cylinder(cast.driver,"Right",set.receiver.to_global(Vector3(-.008,.020,0)),set.receiver.global_basis.x,.024)
    if absf(t-cast.FIRST)<=.25 or absf(t-cast.SECOND)<=.25:
        var partner=cast.clerk if absf(t-cast.FIRST)<=.25 else cast.driver
        var nearest=Geometry3D.get_closest_points_between_segments(
            partner.joint("LeftForeArm"),partner.joint("LeftHand"),
            cast.porter.joint("RightForeArm"),cast.porter.joint("RightHand"))
        exchange_clearance=minf(exchange_clearance,nearest[0].distance_to(nearest[1]))
    if t<15.12 or t>16.85: return
    var hip=cast.driver.joint("Hips")
    var support=false
    for i in 2:
        var side="Left" if i==0 else "Right"
        var sole=cast.footwork.sole(cast.driver,side)
        var lower:Vector3=sole[0] if sole[0].y<sole[1].y else sole[1]
        peak_lift[i]=maxf(peak_lift[i],lower.y-.003)
        if lower.y>.005:
            planted_origin[i]=null
            continue
        support=true
        if planted_origin[i]==null: planted_origin[i]=lower
        plant_drift=maxf(plant_drift,lower.distance_to(planted_origin[i]))
    if support and previous_hip!=Vector3.ZERO:
        weight_shift+=hip.distance_to(previous_hip)
        if peak_lift.max()>.02: shifted_on_plant=true
    previous_hip=hip

func finish(fail):
    if exchange_clearance<.120: fail.append("Forearms overlap at a handoff")
    if max_elbow_step>.095: fail.append("Elbow jumps %.3f m in one 30 Hz frame" % max_elbow_step)
    if wrong_face or worst_pad>.011: fail.append("Visible fingertip contact: %.4f m, reversed: %s" % [worst_pad,wrong_face])
    if peak_lift.min()<.027 or plant_drift>.009 or weight_shift<.17 or not shifted_on_plant:
        fail.append("Boot lift %s, planted drift %.4f m, hip travel %.4f m" % [peak_lift,plant_drift,weight_shift])
