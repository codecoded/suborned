extends RefCounted

const LANES = preload("res://roadkit/lanes.json")
const Signals = preload("res://roadkit/crossings/signals.gd")
const PLAN = preload("res://roadkit/precinct.json")
const FLEET = preload("res://roadkit/fleet.glb")
const TYPES = ["Taxi","Sedan","Delivery","Wagon","Micro"]
const LACQUERS = [Color(0,0,0),Color("#355f86"),Color("#ae3e29"),Color("#638b77"),Color("#738a9c"),Color("#c49542")]
var space = preload("res://roadkit/traffic_space.gd").new()
var stock = {}
var routes = []
var fleet = []
var assets = {}
var paints = []
var glass=ShaderMaterial.new()
var crossings = []
var junctions = []
var blocked_strips = PackedByteArray()
var moving_strips = PackedByteArray()
var tram_half = 0.0
var walk_signal = Vector2.ZERO
var tram
var rail_stops = []
var stop_index = 1
var tram_direction = 1
var tram_wait = 3.8
var tram_speed = 0.
var quay_saloon_at = Vector2.INF
var drive_quay_car = Callable()
var report_at = Vector2.ZERO
var report_left = 0.
var stopped = 0
var departures = 0

func body(host,mesh,at,heading,livery=0):
    var result=MeshInstance3D.new()
    result.mesh=mesh
    result.position=at
    result.rotation.y=heading
    result.set_meta("livery",livery)
    dress(result,false)
    host.add_child(result)
    return result

func dress(node,braking):
    for i in node.mesh.get_surface_count():
        var material=node.mesh.surface_get_material(i)
        node.set_surface_override_material(i,glass if material and "glazing" in String(material.resource_name).to_lower() else paints[node.get_meta("livery",0)*2+int(braking)])

func setup(host,network=LANES.data,stops=PLAN.data.crossings):
    glass.shader=preload("res://roadkit/coach_glass.gdshader")
    glass.set_shader_parameter("harbour",preload("res://assets/arcade_reflection.jpg"))
    var collection = FLEET.instantiate()
    for m in collection.find_children("*","MeshInstance3D",true,false): assets[String(m.name)]=m.mesh
    collection.free()
    for type in TYPES+["Tram"]:
        stock[type]=space.rect_for(assets[type+"Near"],assets[type+"Far"])
    for colour in LACQUERS:
        for braking in [false,true]:
            var mat = ShaderMaterial.new()
            mat.shader = preload("res://roadkit/coachwork.gdshader")
            mat.set_shader_parameter("brakes",braking)
            mat.set_shader_parameter("motor_stock",preload("res://roadkit/motor_finishes.png"))
            mat.set_shader_parameter("lacquer",Vector4(colour.r,colour.g,colour.b,1.))
            mat.set_shader_parameter("harbour",preload("res://assets/arcade_reflection.jpg"))
            paints.append(mat)
    for data in network.routes:
        var curve = Curve2D.new()
        curve.bake_interval=.55
        for pt in data.points: curve.add_point(Vector2(pt[0],pt[1]))
        curve.add_point(curve.get_point_position(0))
        routes.append(curve)
    for at in network.get("junctions",[]): junctions.append(Vector2(at[0],at[1]))
    for record in stops:
        var p = Vector2(record.at[0],record.at[1])
        var axis = Vector2.DOWN if record.axis=="z" else Vector2.RIGHT
        crossings.append({"at":p,"passage":record.get("passage",""),"axis":axis,"phase":int(record.phase),"half":record.span*.5,"width":record.width*.5,
            "slot":crossings.size(),"materials":[],"aspect":Signals.STOP_ASPECT,"hold":false})
    tram = body(host,assets.TramNear,Vector3(network.tram.stops[1],-.147,network.tram.z),PI*.5)
    tram_half = assets.TramNear.get_aabb().size.z*.5
    blocked_strips.resize(crossings.size())
    moving_strips.resize(crossings.size())
    tram.name = "Fountain Quay shuttle"
    rail_stops = network.tram.stops
    for lane in routes.size():
        var curve = routes[lane]
        var count = int(network.routes[lane].get("vehicles",6))
        var gates = lane_gates(curve)
        for i in count:
            var type = TYPES[(lane*2+i)%TYPES.size()]
            var model = body(host,assets[type+"Far"],Vector3.ZERO,0.,1+(i+lane*2)%(LACQUERS.size()-1))
            var distance = fposmod((i+.37+lane*.26)*curve.get_baked_length()/count,curve.get_baked_length())
            fleet.append({"body":model,"type":type,"lane":lane,"d":distance,"speed":3.1,
                "cruise":5.2+fmod(1.27*i,2.4),"gates":gates,"far":true,"half":model.mesh.get_aabb().size.z*.5,"braking":false})

    for car in fleet:
        var pose=car_pose(car,car.d)
        apply_pose(car,pose,Vector3.ZERO)
    index_vehicles()

func index_vehicles():
    space.cars.clear()
    for car in fleet: space.add_car(car.pose,stock[car.type])
    space.add_car(Transform2D(-tram.rotation.y,Vector2(tram.position.x,tram.position.z)),stock.Tram)
    if quay_saloon_at.is_finite(): space.add_car(Transform2D(PI*.5,quay_saloon_at),stock.Sedan)

# A loop can cross the same walking strip twice on opposite carriageways.
func lane_gates(curve):
    var result = []
    var samples = curve.get_baked_points()
    var distance = 0.
    for i in range(1,samples.size()):
        var a = samples[i-1]
        var segment = samples[i]-a
        var length = segment.length()
        if length<.00001: continue
        for c in crossings:
            var delta = segment.cross(c.axis)
            if absf(delta)<length*.5: continue
            var f = (c.at-a).cross(c.axis)/delta
            if f>=0. and f<1. and absf((a+segment*f-c.at).dot(c.axis))<c.half:
                result.append([distance+f*length,c])
        distance += length
    return result

func parked_sedan(host,at,heading,colour):
    # Both levels use the tyre contact datum of the moving fleet. No traffic or animation ticks.
    var shared_bounds=assets.SedanNear.get_aabb().merge(assets.SedanFar.get_aabb())
    for tier in ["Near","Far"]:
        var node=body(host,assets["Sedan"+tier],at,heading,colour)
        node.name="Parked sedan "+tier
        node.custom_aabb=shared_bounds
        node.visibility_range_begin=48. if tier=="Far" else 0.
        node.visibility_range_end=48. if tier=="Near" else 0.

func car_pose(car,distance) -> Transform2D:
    var curve = routes[car.lane]
    var length = curve.get_baked_length()
    var p = curve.sample_baked(distance)
    var dir = curve.sample_baked(fposmod(distance+.48,length))-curve.sample_baked(fposmod(distance-.48,length))
    return Transform2D(-atan2(dir.x,dir.y),p)

func apply_pose(car,pose,cam):
    car.pose = pose
    car.body.position = Vector3(pose.origin.x,-.145,pose.origin.y)
    car.body.rotation.y = -pose.get_rotation()
    var distance = cam.distance_to(car.body.position)
    var far = distance>(45. if car.far else 54.)
    if far!=car.far:
        car.far = far
        car.body.mesh = assets[car.type+("Far" if far else "Near")]
        dress(car.body,car.braking)

func occupied(c,points):
    for p in points:
        var offset = p-c.at
        if absf(offset.dot(c.axis))<c.half-.20 and absf(offset.cross(c.axis))<c.width+.16: return true
    return false

func entering(a,b,radius=.32):
    return space.pedestrian_step(a,b,radius) and signal_allows(a,b)

func signal_allows(a,b):
    for c in crossings:
        var next = b-c.at
        if absf(next.cross(c.axis))>c.width+.55 or absf(next.dot(c.axis))>c.half+.33: continue
        if absf((a-c.at).dot(c.axis))>=c.half+.33:
            return c.aspect.x == Signals.WALK
    return true

func update_signals(clock,feet,held_passage = ""):
    blocked_strips.fill(0)
    moving_strips.fill(0)
    for car in fleet:
        var length = routes[car.lane].get_baked_length()
        for gate in car.gates:
            var c = gate[1]
            if absf(wrapf(car.d-gate[0],-length*.5,length*.5))<car.half+c.width+.04:
                blocked_strips[c.slot]=1
                if car.speed>.08: moving_strips[c.slot]=1
    var cycles = [Signals.cycle(clock,0),Signals.cycle(clock,1)]
    walk_signal = Vector2(float(cycles[0].x==Signals.WALK),float(cycles[1].x==Signals.WALK))
    for c in crossings:
        var requested = Signals.WALK_ASPECT if held_passage != "" and c.passage == held_passage else cycles[c.phase]
        c.hold = requested.x == Signals.WALK or requested.x == Signals.CLEARING or occupied(c,feet)
        var tram_in_strip = crosses_track(c) and absf(tram.position.x-c.at.x)<tram_half+c.width+.06
        # Queued traffic can overhang one edge of a crossing. Give a walk phase only
        # when a full body-width corridor remains, and hold the overhanging cars in place.
        c.partial=false
        if c.hold and blocked_strips[c.slot] and not moving_strips[c.slot] and not tram_in_strip:
            var across=c.axis.orthogonal()
            var reach=c.axis*(c.half+.40)
            for i in 9:
                var centre=c.at+across*((i-4)*.25*(c.width-.34))
                if space.pedestrian_step(centre-reach,centre+reach):
                    c.partial=true
                    break
        Signals.set_aspect(c,Signals.STOP_ASPECT if tram_in_strip or (blocked_strips[c.slot] and not c.partial) else requested)

func crosses_track(c):
    return c.axis.y>.5 and absf(c.at.y-tram.position.z)<c.half

func advance(dt,clock,people,cam,held_passage = ""):
    report_left=maxf(report_left-dt,0.)
    var feet = []
    if people:
        for id in people.nodes:
            if people.on_ground(id) and people.nodes[id].visible: feet.append(people.point(people.nodes[id]))
        for w in people.walkers:
            if not people.lives.households.has(w.person.id): feet.append(w.at)
    space.people.clear()
    for p in feet: space.add_person(p)
    if people:
        for p in people.district_crowds.ground_feet: space.add_person(p)
        if people.machine:
            for bot in people.machine.bots: space.add_person(bot.at,bot.radius)
    update_signals(clock,feet,held_passage)
    if drive_quay_car.is_valid(): drive_quay_car.call(dt)
    tram_tick(dt,cam)
    var owners = []
    for junction in junctions:
        var owner = -1
        var closest = 8.
        for vehicle in fleet:
            var gap=routes[vehicle.lane].sample_baked(vehicle.d).distance_to(junction)
            if gap<closest:
                closest=gap
                owner=vehicle.lane
        owners.append(owner)
    # Measure all leading distances from the same instant, then advance the fleet.
    var speeds = []
    for car in fleet:
        var curve = routes[car.lane]
        var length = curve.get_baked_length()
        var space = INF
        for lead in fleet:
            if lead.lane!=car.lane or lead.body==car.body: continue
            space=minf(space,fposmod(lead.d-car.d,length)-lead.half-car.half-1.7)
        for gate in car.gates:
            var crossing=gate[1]
            var ahead=fposmod(gate[0]-car.d,length)
            var nose=ahead-crossing.width-car.half-.60
            if crossing.get("partial",false) and absf(wrapf(gate[0]-car.d,-length*.5,length*.5))<crossing.width+car.half+.04:
                space=0.
            elif nose>=-.18 and (crossing.hold or space<ahead+crossing.width+car.half+.40):
                space=minf(space,maxf(0.,nose))
        var at = curve.sample_baked(car.d)
        var dir = (curve.sample_baked(fposmod(car.d+.5,length))-at).normalized()
        if report_left>0.:
            space=minf(space,approach_clearance(report_at-at,dir,12.,car.half+6.))
        for j in junctions.size():
            var junction=junctions[j]
            var tram_crossing=absf(tram.position.x-junction.x)<10. and absf(dir.y)>.6
            if tram_crossing:
                space=minf(space,approach_clearance(Vector2(tram.position.x,tram.position.z)-at,dir,8.,car.half+1.8))
            if owners[j]!=-1 and owners[j]!=car.lane:
                space=minf(space,approach_clearance(junction-at,dir,3.8,car.half+2.1))
        var target = minf(car.cruise,sqrt(5.4*maxf(space,0.)))
        var v = move_toward(car.speed,target,dt*(3.9 if target<car.speed else 1.65))
        if space<INF: v=minf(v,maxf(space,0.)/maxf(dt,.0001))
        speeds.append(v)
    for i in fleet.size():
        var car = fleet[i]
        var next_d=fposmod(car.d+dt*speeds[i],routes[car.lane].get_baked_length())
        var pose=car_pose(car,next_d)
        if speeds[i]>0. and not space.vehicle_step(car.pose,pose,stock[car.type]):
            next_d=car.d
            pose=car.pose
            speeds[i]=0.
        var brake = speeds[i]<car.speed-.02 or speeds[i]<.16
        if brake!=car.braking:
            car.braking=brake
            dress(car.body,brake)
        if car.speed>.03 and speeds[i]<=.03: stopped+=1
        car.speed=speeds[i]
        car.d=next_d
        apply_pose(car,pose,cam)
    index_vehicles()

func approach_clearance(gap,dir,half_width,standoff):
    var depth=gap.dot(dir)
    if depth<=0. or absf(gap.cross(dir))>=half_width: return INF
    var available=depth-standoff
    return maxf(0.,available) if available>=-.15 else INF

func tram_tick(dt,cam):
    var stops = rail_stops
    if tram_wait>0.:
        tram_wait-=dt
        if tram_wait<=0.:
            if stop_index==stops.size()-1: tram_direction=-1
            elif stop_index==0: tram_direction=1
            stop_index+=tram_direction
            departures+=1
    else:
        var gap=absf(stops[stop_index]-tram.position.x)
        var free = gap
        for c in crossings:
            if not c.hold or not crosses_track(c): continue
            var to_strip = (c.at.x-tram.position.x)*tram_direction-c.width-tram_half-.55
            if to_strip>=-.02: free = minf(free,maxf(0.,to_strip))
        var cruise=minf(7.6,sqrt(free*3.6))
        tram_speed=move_toward(tram_speed,cruise,dt*(1.85 if cruise<tram_speed else 1.25))
        var next_x=move_toward(tram.position.x,stops[stop_index],minf(free,dt*tram_speed))
        var current=Transform2D(-tram.rotation.y,Vector2(tram.position.x,tram.position.z))
        var next=Transform2D(-tram.rotation.y,Vector2(next_x,tram.position.z))
        if space.vehicle_step(current,next,stock.Tram): tram.position.x=next_x
        else: tram_speed=0.
        if is_equal_approx(tram.position.x,stops[stop_index]):
            tram_wait=4.1
            tram_speed=0.
    var radius=65. if tram.mesh==assets.TramFar else 71.
    var coach=assets.TramFar if cam.distance_squared_to(tram.position)>radius*radius else assets.TramNear
    if coach!=tram.mesh:
        tram.mesh=coach
        dress(tram,false)

func nearby_bodies(at):
    var obstacles=[]
    if quay_saloon_at.is_finite() and at.distance_squared_to(quay_saloon_at)<81.:
        append_body(obstacles,Transform2D(PI*.5,quay_saloon_at),stock.Sedan)
    for car in fleet:
        if at.distance_squared_to(car.pose.origin)<81.: append_body(obstacles,car.pose,stock[car.type])
    var here=Vector2(tram.position.x,tram.position.z)
    if at.distance_squared_to(here)<110.:
        append_body(obstacles,Transform2D(-tram.rotation.y,here),stock.Tram)
    return obstacles

func append_body(obstacles,pose,rect):
    var half=rect.size.x*.5
    var low=rect.position.y+half*.6
    var high=rect.end.y-half*.6
    var count=maxi(1,ceili((high-low)/half))
    for i in range(count+1):
        obstacles.append([pose*Vector2(rect.get_center().x,lerpf(low,high,float(i)/count)),half])
