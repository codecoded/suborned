extends RefCounted
# Each precinct has its own culling bounds. Residents follow the study's authored circuits.
const Promenade=preload("res://records/promenade_walkers.gd")
const Alarm=preload("res://records/crowd_alarm.gd")
var districts=[]
var lives
var ground_feet=PackedVector2Array()
var matinee=preload("res://records/lyric_audience.gd").new()
func build(host,paint,meshes,nav):
    lives=host.lives
    for quarter in nav.HARBOUR.data.quarters:
        var crowd=[]
        var centre=Vector2(quarter.entry.x,quarter.entry.z)
        var boxes=[]
        for route in quarter.loops:
            var level=int(route.level)
            var curve=Curve2D.new()
            var route_points=route.path
            var stops=[]
            for i in route_points.size():
                var a=nav.levels.walk.nearest(nav.point(route_points[i]),level)
                var b=nav.levels.walk.nearest(nav.point(route_points[(i+1)%route_points.size()]),level)
                var path=nav.levels.walk.route(a,b,level)
                if path.is_empty():
                    curve.clear_points()
                    break
                if i==0: curve.add_point(a)
                var nearest=""
                var near=INF
                for item in quarter.places:
                    if int(item.at.level)!=level: continue
                    var distance=a.distance_squared_to(Vector2(item.at.x,item.at.z))
                    if distance<near: near=distance; nearest=item.name
                stops.append([curve.get_baked_length(),nearest if nearest!="" else quarter.name])
                for p in path: curve.add_point(p)
            var span=curve.get_baked_length()
            if span<1.: continue
            for i in int(route.count):
                var group={"radio":"lamplight-","lido":"pier-","flight":"skyport-"}[quarter.id]
                var resident=lives.claim(group,quarter.name)
                crowd.append({"person":resident,"stops":stops,"route":curve,"span":span,"level":level,"offset":span*(i+.31)/route.count,"speed":1.03+.06*(i%6)})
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
        districts.append({"centre":centre,"people":crowd,"boxes":boxes,"flow":Promenade.new()})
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
        d.flow.sample(dt)
        for i in d.people.size():
            var a=d.people[i]
            var current=a.get("distance",a.offset)
            if not a.has("target"): next_stop(a,current)
            var gap=fposmod(a.target-current,a.span)
            var moving=a.get("rest",0.)<=0.
            if not moving: a.rest-=dt
            var visible=lives.present_at(a.person,not moving)
            var p=a.get("at",a.route.sample_baked(current))
            d.flow.put(a.person.id,a.level,p,visible)
            var s=current
            var walked=0.
            if moving and visible:
                var foot=d.flow.follow(a.person.id,a.level,a.route,current,a.target,1.,a.speed,dt,true,nav,traffic,machines)
                s=foot[0]; p=foot[1]; walked=foot[2]
            elif not visible:
                s=fposmod(current+minf(gap,a.speed*dt),a.span) if moving else current
                p=a.route.sample_baked(s)
            if a.level==0 and visible: ground_feet.append(p)
            a.at=p
            a.distance=s
            if moving and gap<.025 and dt>0.:
                if visible: lives.local_stop(a.person,a.site)
                var duty=lives.due(a.person,lives.minute)[0]
                a.rest=17.+i%7 if duty in ["home","meal","evening"] else 5.+i%9
                next_stop(a,s)
            lives.remote_at[a.person.id]=Vector3(p.x,a.level,p.y)
            var ahead=a.route.sample_baked(fposmod(s+.18,a.span))-a.route.sample_baked(s)
            var height=nav.levels.HEIGHT[a.level] if a.level>0 else nav.floor_height(p)
            var pos=Vector3(p.x-d.centre.x,height+.025,p.y-d.centre.y)
            var mm=d.boxes[i%d.boxes.size()]
            var slot=floori(float(i)/d.boxes.size())
            if not visible:
                mm.set_instance_transform(slot,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
                continue
            var seed=a.person.id.hash()
            var bscale=Vector3(.96+posmod(seed>>4,9)*.01,.95+posmod(seed>>8,11)*.01,.96+posmod(seed>>4,9)*.01)
            mm.set_instance_transform(slot,Transform3D(Basis(Vector3.UP,atan2(ahead.x,ahead.y)).scaled(bscale),pos))
            mm.set_instance_custom_data(slot,Color(fposmod(s/Alarm.walk_stride(i%d.boxes.size()),1.)*.25,.34,float(moving and (walked>.001 or dt==0.)),(posmod(seed,15)+.5)/16.))

func next_stop(a,distance):
    var day=lives.due(a.person,lives.minute)
    var calls=[]
    var usual=[]
    if day[0] in ["commute","home"]:
        usual=["Ticket window","Changing rotunda","Transmitter passage","Ferry boarding gallery"]
    elif day[0] in ["meal","evening","visit"]:
        usual=["Listening court","Sun deck","West cabanas","Wind garden","Passenger saloon"]
    elif a.person.job in ["attendant","keeper","clerk","ferry-porter","guard"]:
        usual=["Record library","Tuning desk","Changing rotunda","Tide dial","Ticket window","Ferry boarding gallery"]
    else:
        usual=["Studio gallery","Listening court","Bathing court","West cabanas","Passenger saloon","Zephyr nave"]
    for j in a.stops.size():
        if a.stops[j][1] in usual: calls.append(j)
    if calls.is_empty():
        for j in a.stops.size(): calls.append(j)
    var index=calls[posmod((a.person.id+day[1]).hash(),calls.size())]
    if a.get("stop_index",-1)==index and a.stops.size()>1:
        var second=calls[(calls.find(index)+1)%calls.size()]
        index=second if second!=index else (index+1)%a.stops.size()
    var slot=a.stops[index]
    a.stop_index=index
    a.target=fposmod(slot[0]+posmod(a.person.id.hash(),7)*.67,a.span)
    a.site=slot[1]

func state():
    var result={}
    for district in districts:
        for a in district.people:
            if a.has("target"): result[a.person.id]=[a.distance,a.target,a.stop_index,a.get("rest",0.)]
    return result

func restore(data,clock):
    if data is not Dictionary: return
    for district in districts:
        district.last=clock
        district.flow.reset()
        for a in district.people:
            var row=data.get(a.person.id,[])
            if row is not Array or row.size()!=4: continue
            a.distance=clampf(float(row[0]),0.,a.span)
            a.target=clampf(float(row[1]),0.,a.span)
            a.stop_index=clampi(int(row[2]),0,a.stops.size()-1)
            a.site=a.stops[a.stop_index][1]
            a.rest=clampf(float(row[3]),0.,30.)
            a.at=a.route.sample_baked(a.distance)
