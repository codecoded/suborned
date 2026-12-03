extends RefCounted

const LANES = preload("res://roadkit/lanes.json")
const PLAN = preload("res://roadkit/precinct.json")
const FLEET = preload("res://roadkit/fleet.glb")
const TYPES = ["Taxi","Sedan","Delivery","Wagon","Micro"]
const LACQUERS = [Color(0,0,0),Color("#355f86"),Color("#ae3e29"),Color("#638b77"),Color("#738a9c"),Color("#c49542")]
var routes = []
var fleet = []
var assets = {}
var paints = []
var glass=ShaderMaterial.new()
var crossings = []
var junctions = []
var walk_signal = Vector2.ZERO
var tram
var rail_stops = []
var stop_index = 1
var tram_direction = 1
var tram_wait = 3.8
var tram_speed = 0.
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
        crossings.append({"at":p,"phase":int(record.phase),"half":record.span*.5,"width":record.width*.5})
    for lane in routes.size():
        var curve = routes[lane]
        var count = int(network.routes[lane].get("vehicles",6))
        for i in count:
            var type = TYPES[(lane*2+i)%TYPES.size()]
            var model = body(host,assets[type+"Far"],Vector3.ZERO,0.,1+(i+lane*2)%(LACQUERS.size()-1))
            var distance = fposmod((i+.37+lane*.26)*curve.get_baked_length()/count,curve.get_baked_length())
            var gates = []
            for c in crossings:
                var d = curve.get_closest_offset(c.at)
                if curve.sample_baked(d).distance_to(c.at)<c.half:
                    gates.append([d,c])
            fleet.append({"body":model,"type":type,"lane":lane,"d":distance,"speed":3.1,
                "cruise":5.2+fmod(1.27*i,2.4),"gates":gates,"far":true,"half":model.mesh.get_aabb().size.z*.5,"braking":false})
    rail_stops = network.tram.stops
    tram = body(host,assets.TramNear,Vector3(rail_stops[1],-.147,network.tram.z),PI*.5)
    tram.name = "Fountain Quay shuttle"

func parked_sedan(host,at,heading,colour):
    # Both levels use the tyre contact datum of the moving fleet. No traffic or animation ticks.
    var shared_bounds=assets.SedanNear.get_aabb().merge(assets.SedanFar.get_aabb())
    for tier in ["Near","Far"]:
        var node=body(host,assets["Sedan"+tier],at,heading,colour)
        node.name="Parked sedan "+tier
        node.custom_aabb=shared_bounds
        node.visibility_range_begin=48. if tier=="Far" else 0.
        node.visibility_range_end=48. if tier=="Near" else 0.
        if tier=="Far": node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func position_car(car,cam):
    var curve = routes[car.lane]
    var length = curve.get_baked_length()
    var p = curve.sample_baked(car.d)
    var dir = curve.sample_baked(fposmod(car.d+.48,length))-curve.sample_baked(fposmod(car.d-.48,length))
    car.body.position = Vector3(p.x,-.145,p.y)
    car.body.rotation.y = atan2(dir.x,dir.y)
    var distance = cam.distance_to(car.body.position)
    var far = distance>(45. if car.far else 54.)
    if far!=car.far:
        car.far = far
        car.body.mesh = assets[car.type+("Far" if far else "Near")]
        dress(car.body,car.braking)
    car.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func occupied(c,points):
    for p in points:
        if absf(p.x-c.at.x)<c.half-.20 and absf(p.y-c.at.y)<c.width+.16: return true
    return false

func entering(a,b):
    for c in crossings:
        if absf(b.y-c.at.y)>c.width+.55 or absf(b.x-c.at.x)>c.half+.33: continue
        if absf(a.x-c.at.x)>=c.half+.33:
            return walk_signal[c.phase]>.5
    return true

func advance(dt,clock,people,cam):
    tram_tick(dt,cam)
    walk_signal = Vector2(1. if fposmod(clock,17.)<6.8 else 0.,1. if fposmod(clock+7.2,17.)<6.8 else 0.)
    var feet = []
    if people:
        for id in people.nodes:
            if people.on_ground(id): feet.append(people.point(people.nodes[id]))
        for w in people.walkers: feet.append(w.at)
    var holds = []
    for c in crossings: holds.append(walk_signal[c.phase]>.5 or occupied(c,feet))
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
            if not holds[crossings.find(gate[1])]: continue
            var ahead = fposmod(gate[0]-car.d,length)
            var clearance = ahead-gate[1].width-car.half-.60
            if clearance>=-.18: space=minf(space,maxf(0.,clearance))
        var at = curve.sample_baked(car.d)
        var dir = (curve.sample_baked(fposmod(car.d+.5,length))-at).normalized()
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
        var brake = speeds[i]<car.speed-.02 or speeds[i]<.16
        if brake!=car.braking:
            car.braking=brake
            dress(car.body,brake)
        if car.speed>.03 and speeds[i]<=.03: stopped+=1
        car.speed=speeds[i]
        car.d=fposmod(car.d+dt*car.speed,routes[car.lane].get_baked_length())
        position_car(car,cam)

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
        var cruise=minf(7.6,sqrt(gap*3.6))
        tram_speed=move_toward(tram_speed,cruise,dt*(1.85 if cruise<tram_speed else 1.25))
        tram.position.x=move_toward(tram.position.x,stops[stop_index],dt*tram_speed)
        if is_equal_approx(tram.position.x,stops[stop_index]):
            tram_wait=4.1
            tram_speed=0.
    var coach=assets.TramFar if cam.distance_squared_to(tram.position)>68.*68. else assets.TramNear
    if coach!=tram.mesh:
        tram.mesh=coach
        dress(tram,false)
