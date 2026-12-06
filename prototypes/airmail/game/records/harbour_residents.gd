extends RefCounted
# Each precinct has its own culling bounds. Residents follow the study's authored circuits.
var districts=[]
var ground_feet=PackedVector2Array()
var matinee=preload("res://records/lyric_audience.gd").new()
func build(host,paint,meshes,nav):
    for quarter in nav.HARBOUR.data.quarters:
        var crowd=[]
        var centre=Vector2(quarter.entry.x,quarter.entry.z)
        var boxes=[]
        for route in quarter.loops:
            var level=int(route.level)
            var curve=Curve2D.new()
            var route_points=route.path
            for i in route_points.size():
                var a=nav.levels.walk.nearest(nav.point(route_points[i]),level)
                var b=nav.levels.walk.nearest(nav.point(route_points[(i+1)%route_points.size()]),level)
                var path=nav.levels.walk.route(a,b,level)
                if path.is_empty():
                    curve.clear_points()
                    break
                if i==0: curve.add_point(a)
                for p in path: curve.add_point(p)
            var span=curve.get_baked_length()
            if span<1.: continue
            for i in int(route.count):
                crowd.append({"route":curve,"span":span,"level":level,"offset":span*(i+.31)/route.count,"speed":1.03+.06*(i%6)})
        if crowd.is_empty(): continue
        for i in mini(meshes.size(),crowd.size()):
            var mm=MultiMesh.new()
            mm.transform_format=MultiMesh.TRANSFORM_3D
            mm.use_custom_data=true
            mm.mesh=meshes[i].mesh
            mm.instance_count=ceili(float(crowd.size()-i)/meshes.size())
            var n=MultiMeshInstance3D.new()
            n.multimesh=mm
            n.material_override=paint
            n.position=Vector3(centre.x,0.,centre.y)
            mm.custom_aabb=AABB(Vector3(-86,-1,-86),Vector3(172,42,172))
            host.add_child(n)
            boxes.append(mm)
        districts.append({"centre":centre,"people":crowd,"boxes":boxes})
    matinee.build(host,paint,meshes,nav)
    advance(0.,Vector3.ZERO,nav,true)

func advance(t,camera,nav,force=false,machines=null,traffic=null):
    ground_feet.clear()
    var eye=Vector2(camera.x,camera.z)
    if force or matinee.BOX_CENTRE.distance_squared_to(eye)<100.*100.:
        matinee.advance(t,nav)
        ground_feet.append_array(matinee.ground_feet)
    for d in districts:
        if not force and d.centre.distance_squared_to(Vector2(camera.x,camera.z))>170.*170.: continue
        var dt=clampf(t-d.get("last",t),0.,.25)
        d.last=t
        for i in d.people.size():
            var a=d.people[i]
            var s=fposmod(a.get("distance",a.offset)+dt*a.speed,a.span)
            var p=a.route.sample_baked(s)
            if a.level==0:
                var obstacle=machines.nearest(p) if machines else null
                var blocked=obstacle!=null and a.has("at") and p.distance_squared_to(obstacle)<a.at.distance_squared_to(obstacle)
                if traffic and a.has("at") and not traffic.entering(a.at,p): blocked=true
                if blocked and a.has("at"):
                    s=a.get("distance",a.offset)
                    p=a.at
                a.at=p
                ground_feet.append(p)
            a.distance=s
            var ahead=a.route.sample_baked(fposmod(s+.18,a.span))-p
            var height=nav.levels.HEIGHT[a.level] if a.level>0 else nav.floor_height(p)
            var pos=Vector3(p.x-d.centre.x,height+.025,p.y-d.centre.y)
            var mm=d.boxes[i%d.boxes.size()]
            var slot=floori(float(i)/d.boxes.size())
            mm.set_instance_transform(slot,Transform3D(Basis(Vector3.UP,atan2(ahead.x,ahead.y)),pos))
            mm.set_instance_custom_data(slot,Color(fposmod(s/1.35,1.)*.25,0.,1.,1.))
