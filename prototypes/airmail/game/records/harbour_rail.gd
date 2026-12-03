extends RefCounted

const PLAN = preload("res://records/harbour_plan.json")
const STOCK = preload("res://records/harbour_train.scn")
var services = {}
var trains = []
var tickets = {}
var last_time = 0.

const STOCK_FINISH = preload("res://records/skytrain_finish.tres")
const STOCK_GLASS = preload("res://records/skytrain_glass.gdshader")
const PRINT = preload("res://records/skytrain_print.png")
var viewport: Viewport
var board_finish: ShaderMaterial

func board(world, stop, line, row: int, ink: Material):
    var crown = stop.area=="crown"
    var inward = signf(stop.at.z-stop.track[1])
    var surface = SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var corners = [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
    for side in [-1.,1.]:
        for i in [0,2,1,0,3,2]:
            var q: Vector2 = corners[i]
            surface.set_normal(Vector3(0.,0.,side))
            surface.set_uv(Vector2((q.x+1.)*.375,(row*96.+48.-q.y*46.)/PRINT.get_height()))
            surface.add_vertex(Vector3(q.x*2.755*side,q.y*.342,.079*side))
    # The dial faces down the platform. Both faces and the station names share a draw.
    for side in [-1.,1.]:
        surface.set_normal(Vector3(side,0,0))
        for i in 40:
            var a=TAU*i/40.
            var b=TAU*(i+1)/40.
            for point in [Vector2.ZERO,Vector2(cos(b),sin(b)),Vector2(cos(a),sin(a))]:
                surface.set_uv((Vector2(896.,128.)+Vector2(point.x,-point.y)*109.)/1024.)
                surface.add_vertex(Vector3(4.02+.132*side,-.05+point.y*.434,inward*.23-point.x*side*.434))
    var blade = MeshInstance3D.new()
    blade.name = line.id+"Board"+str(row)
    blade.mesh = surface.commit()
    blade.material_override = ink
    blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    blade.visibility_range_end = 145.
    world.add_child(blade)
    blade.position=Vector3(stop.track[0]-(12.4 if crown else 10.),line.height+(3.81 if crown else 3.06),
        stop.track[1]+inward*(5.3 if crown else 4.7))

func fit(kit, parent, part: String, finish: Material):
    var node = kit.get_node(part).duplicate()
    node.material_override = finish
    parent.add_child(node,true)
    return node

func setup(world):
    viewport=world.get_viewport()
    var kit=STOCK.instantiate()
    var glass=ShaderMaterial.new()
    glass.shader=STOCK_GLASS
    glass.set_shader_parameter("railway_sky",preload("res://records/skytrain_harbour.jpg"))
    board_finish=ShaderMaterial.new()
    board_finish.shader=preload("res://records/skytrain_board.gdshader")
    board_finish.set_shader_parameter("railway_print",PRINT)
    var prints=0
    var finishes={}
    var cabin_finishes={}
    for line in PLAN.data.rail:
        services[line.id]=line
        finishes[line.id]=STOCK_FINISH.duplicate()
        finishes[line.id].set_shader_parameter("service_index",finishes.size()-1)
        cabin_finishes[line.id]=finishes[line.id].duplicate()
        cabin_finishes[line.id].set_shader_parameter("baked_cabin",true)
        for stop in line.stops:
            prints+=1
            board(world,stop,line,prints,board_finish)
    for t in PLAN.data.trains:
        var line=services[t[0]]
        var paint: Material=finishes[line.id]
        var doors_glass=glass.duplicate()
        var train={"glass":doors_glass,"line":line,"offset":t[1],"cars":[],"groups":[[],[],[]],"doors":[[],[]],
            "joints":[[],[]],"tier":-1,"stop":-1,"distance":0.}
        for i in 3:
            var car=Node3D.new()
            world.add_child(car)
            train.cars.append(car)
            var angle=PI if i==2 else 0.
            for tier in 3:
                var group=Node3D.new()
                car.add_child(group)
                group.hide()
                train.groups[tier].append(group)
                var shell_finish=paint if tier==0 else cabin_finishes[line.id]
                fit(kit,group,["car","midCar","farCar"][tier],shell_finish)
                if i!=1: fit(kit,group,["nose","midNose","farNose"][tier],shell_finish).rotation.y=angle
                if tier==0:
                    fit(kit,group,"windows",doors_glass).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                    if i!=1:
                        var shield=fit(kit,group,"windshield",glass)
                        shield.rotation.y=angle
                        shield.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                if tier<2:
                    for j in 2: train.doors[tier].append(fit(kit,group,["door","midDoor"][tier],paint))
                    if i:
                        var flexible=paint.duplicate()
                        flexible.set_shader_parameter("gangway",true)
                        var joint=fit(kit,world,["joint","midJoint"][tier],flexible)
                        train.joints[tier].append(joint)
                        joint.hide()
        trains.append(train)
    kit.free()
    advance(0.)

func pose(line,d):
    var f=fposmod(d,line.length) if line.closed else clampf(d,0.,line.length)
    f=f/line.length*(line.shape.size()-1)
    var i=mini(floori(f),line.shape.size()-2)
    var a=line.shape[i]
    var b=line.shape[i+1]
    var k=f-i
    return Vector3(lerpf(a[0],b[0],k),lerp_angle(a[2],b[2],k),lerpf(a[1],b[1],k))

func advance(t):
    last_time=t
    for train in trains:
        var line=train.line
        var f=fposmod(t+train.offset,line.period)/line.period*line.schedule.size()
        var a=line.schedule[floori(f)]
        var b=line.schedule[(floori(f)+1)%line.schedule.size()]
        var delta=b[0]-a[0]
        if line.closed and delta < -line.length*.5: delta+=line.length
        train.distance=a[0]+delta*fmod(f,1.)
        train.stop=int(a[1])
        var opened=lerpf(a[2],b[2],fmod(f,1.))
        for i in 3:
            var p=pose(line,train.distance+(1-i)*PLAN.data.carriagePitch)
            var car=train.cars[i]
            car.position=Vector3(p.x,line.height,p.z)
            car.rotation.y=p.y
        var eye=viewport.get_camera_3d()
        var tier=coach_tier(eye,train)
        if train.tier!=tier:
            for i in 3:
                for group in train.groups[i]: group.visible=i==tier
                if i<2:
                    for joint in train.joints[i]: joint.visible=i==tier
            train.tier=tier
        if tier==0: train.glass.set_shader_parameter("door_travel",opened*.81)
        if tier<2:
            for i in 3:
                for j in 2: train.doors[tier][i*2+j].position=Vector3(-1.54,0.,(2*j-1)*(.4+opened*.81))
            for i in 2:
                var lead: Vector3=train.cars[i].position
                var rear: Vector3=train.cars[i+1].position
                var joint=train.joints[tier][i]
                joint.position=lead.lerp(rear,.5)
                joint.rotation.y=atan2(lead.x-rear.x,lead.z-rear.z)
                var local: Transform3D=joint.transform.affine_inverse()
                var back: Transform3D=local*train.cars[i+1].transform
                var front: Transform3D=local*train.cars[i].transform
                var a_end=back*Vector3(0,0,3.38)
                var b_end=front*Vector3(0,0,-3.38)
                joint.material_override.set_shader_parameter("coupler_positions",Vector4(a_end.x,a_end.z,b_end.x,b_end.z))
                joint.material_override.set_shader_parameter("coupler_axes",Vector4(back.basis.x.x,back.basis.x.z,front.basis.x.x,front.basis.x.z))

func coach_tier(eye: Camera3D,train) -> int:
    if not eye: return 0
    var distance=INF
    for car in train.cars:
        distance=minf(distance,eye.global_position.distance_to(car.position+Vector3.UP))
    # The paired thresholds leave a hysteresis band during a slow trackpad zoom.
    # FOV is vertical on the gameplay camera (KEEP_HEIGHT).
    var height=eye.get_viewport().get_visible_rect().size.y
    var span=eye.size if eye.projection==Camera3D.PROJECTION_ORTHOGONAL else 2.*maxf(distance,1.)*tan(deg_to_rad(eye.fov)*.5)
    var pixels=height*3.75/maxf(span,.1)
    if pixels>=(51. if train.tier==0 else 63.): return 0
    if pixels>=(14. if train.tier==1 else 18.): return 1
    return 2

func offers(game):
    var id=str(game.active)
    if tickets.has(id): return []
    var pos=game.location(id)
    var region=game.nav.levels.walk.region_at(pos).get("id","")
    var results=[]
    for line in services.values():
        var from=-1
        var shortest=INF
        for i in line.stops.size():
            var stop=line.stops[i]
            var at=Vector2(stop.at.x,stop.at.z)
            if stop.area==region and pos.distance_to(at)<shortest:
                shortest=pos.distance_to(at)
                from=i
        if from<0: continue
        for i in line.stops.size():
            if i!=from: results.append({"line":line.id,"from":from,"to":i,"label":line.stops[i].name+" · "+line.name})
    return results

func book(g,offer):
    var station=services[offer.line].stops[offer.from]
    var dest=Vector2(station.at.x,station.at.z)
    var ids=[]
    for i in 4:
        var id=str(i)
        if not g.all_selected and i!=g.active: continue
        if tickets.has(id) or g.nav.levels.walk.region_at(g.location(id)).get("id")!=station.area: return false
        ids.append(id)
    var ready=[]
    for id in ids:
        if not g.people.walk(id,dest,int(station.at.level)):
            for other in ready: g.people.walk(other,g.location(other),int(g.people.layers[other]))
            return false
        ready.append(id)
    for id in ids:
        tickets[id]={"line":offer.line,"from":offer.from,"to":offer.to,"on":-1,"party":ids.duplicate()}
    g.follow=true
    g.feedback("Walk to "+station.name+" and board for "+services[offer.line].stops[offer.to].name+".")
    return true

func update_passengers(g):
    for id in tickets.keys():
        if not tickets.has(id): continue
        var ticket=tickets[id]
        var line=services[ticket.line]
        var station=line.stops[ticket.from]
        if ticket.on<0:
            var ready=true
            for other in ticket.party:
                if not tickets.has(other): continue
                if g.people.trips.has(other) or g.people.layers[other]!=station.at.level or g.location(other).distance_to(Vector2(station.at.x,station.at.z))>1.8:
                    ready=false
                    break
            if not ready: continue
            for i in trains.size():
                if trains[i].line.id==line.id and trains[i].stop==ticket.from:
                    for other in ticket.party:
                        if tickets.has(other): tickets[other].on=i
                    break
        if ticket.on<0: continue
        var train=trains[ticket.on]
        if train.stop==ticket.to:
            var exit=line.stops[ticket.to].at
            var p=Vector2(exit.x,exit.z)+Vector2(int(id)%2,int(id)/2)
            p=g.nav.levels.walk.nearest(p,int(exit.level))
            g.people.layers[id]=int(exit.level)
            g.people.nodes[id].position=g.people.place(p,int(exit.level))
            g.people.nodes[id].show()
            tickets.erase(id)
            if id==str(g.active): g.feedback(line.stops[ticket.to].name+" station")
        else:
            g.people.nodes[id].position=train.cars[1].position+Vector3.UP*.35
            g.people.nodes[id].hide()

func save():
    return tickets.duplicate(true)

func restore(g,saved):
    for id in tickets:
        if g.people.nodes.has(id): g.people.nodes[id].show()
    tickets.clear()
    for id in saved:
        var s=saved[id]
        if not g.people.nodes.has(id) or not services.has(s.line): continue
        if int(s.on)>=trains.size() or int(s.from)<0 or int(s.to)<0 or maxi(int(s.to),int(s.from))>=services[s.line].stops.size(): continue
        tickets[id]=s.duplicate(true)
        tickets[id].on=int(s.on)
