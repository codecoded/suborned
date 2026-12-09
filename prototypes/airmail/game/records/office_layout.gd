extends RefCounted

const Records = preload("res://records/records_plan.gd")
const Services=preload("res://records/street_services.gd")
const PLAN = preload("res://records/office_precinct.json")
const Rooms = preload("res://records/office_rooms.gd")
const ANCHORS = {
    "waitress":Vector2(-74.97,-15.72), "guard":Vector2(.9,-2.0),
    "clerk":Vector2(-16.15,-29.2), "porter":Vector2(12.,-30.),
    "driver":Vector2(14.1,-9.8), "councillor":Vector2(-.65,-8.01),
    "car":Vector2(-55.5,2.65), "public":Vector2(-.7,-1.2), "cafe_call":Vector2(-73.1,-15.),
    "side":Vector2(13.15,-13.), "late":Vector2(-15.1,-30.6), "reading":Vector2(-.18,-12.92),
    "rack":Vector2(-16.15,-29.2), "well":Vector2(-53.,-15.)
}
const CAST = ["waitress","guard","driver","councillor","clerk","porter"]
const CREW = ["Scout","Fixer","Tech","Enforcer"]
const HARBOUR = preload("res://records/harbour_plan.json")
static var START = HARBOUR.data.start.map(func(p): return Vector2(p.x,p.z))
const STEP = .5
const MOTOR_GATE = Rect2(8.08,-5.82,7.65,.26)
const READING_ROOM = Rooms.READING
const VESTIBULE = Rooms.RECEPTION
const FOUNTAIN = Vector2(-57.5,-14.)
var nav: AStarGrid2D
var rooms = Rooms.new()
var levels = preload("res://roadkit/levels.gd").new()
var gate_open = false
var reading_open = false
var reading_admitted = false
var controls = {}

static func point(v): return Vector2(v[0],v[1])
static func past_wicket(at): return Records.restricted(at)
static func rect(v): return Rect2(v[0],v[1],v[2],v[3])
static func place(v,y=0.): return Vector3(v[0],y,v[1])
static func floor_height(at: Vector2) -> float:
    if Records.inside_ground(at) or Records.PORCH.has_point(at): return Records.DATA.data.streetFloor
    if Rooms.DISPATCH.has_point(at): return .09
    for t in HARBOUR.data.terraces:
        if rect(t.rect).has_point(at): return t.h
        for flight in t.flights:
            if rect(flight.area).has_point(at):
                var axis = at.y if flight.crossX else at.x
                return clampf((flight.foot-axis)*flight.sign/flight.length,0.,1.)*t.h
    return 0.

func _init():
    nav=levels.walk.grid(HARBOUR.data.regions[0],0)
    var plan=PLAN.data
    controls={"cabinet":point(HARBOUR.data.controlCabinet.stand),"bay_panel":point(plan.bayStand),"square_panel":point(HARBOUR.data.squareMast)+Vector2.RIGHT}
    # Only mission interiors and their operable thresholds extend the surveyed street.
    refresh(Rect2i(-172,-51,43,55))
    refresh(Rect2i(-39,-70,17,22))
    refresh(Rect2i(-17,-40,35,38))
    refresh(Rect2i(15,-13,19,4))

func refresh(region):
    region=region.intersection(nav.region)
    for x in range(region.position.x,region.end.x):
        for z in range(region.position.y,region.end.y):
            var cell=Vector2i(x,z)
            var p=Vector2(cell)*STEP
            if levels.walk.fixtures.blocked(p):
                nav.set_point_solid(cell,true)
            elif Records.inside_ground(p) or Records.PORCH.has_point(p):
                nav.set_point_solid(cell,not Records.ground_walkable(p) or (Records.restricted(p) and not reading_open))
            elif Rooms.DISPATCH.grow(.4).has_point(p) or rooms.in_cafe(p) or rooms.cafe_threshold(p):
                nav.set_point_solid(cell,rooms.blocked(p))
            elif MOTOR_GATE.grow(.22).has_point(p):
                nav.set_point_solid(cell,not gate_open)

func clear(at:Vector2) -> bool:
    return levels.walk.clear(at,0)

func restore_walk_point(at:Vector2, floor_level:int) -> Vector2:
    if at.is_equal_approx(Vector2(-65,21)):
        for lift in levels.lifts:
            if lift.name=="Rocket Market" and floor_level in lift.levels: return lift.sill
    return levels.walk.nearest(at,floor_level)

func open_motor_gate(open):
    if gate_open == open: return
    gate_open = open
    refresh(Rect2i(15,-13,19,4))

func open_reading_room(open):
    if reading_open == open: return
    reading_open = open
    refresh(Rect2i(-16,-30,24,12))

func hit_floor(origin,ray):
    var lowest = Plane(Vector3.UP,0).intersects_ray(origin,ray)
    if lowest == null: return null
    var best=lowest
    for y in [.822,.108,.095]:
        var hit=Plane(Vector3.UP,y).intersects_ray(origin,ray)
        if hit==null: continue
        var p=Vector2(hit.x,hit.z)
        if (y>.8 and (READING_ROOM.has_point(p) or VESTIBULE.has_point(p))) or (y==.108 and Rooms.DISPATCH.has_point(p)) or (y==.095 and rooms.in_cafe(p)):
            if origin.distance_squared_to(hit)<origin.distance_squared_to(best): best=hit
    for slab in HARBOUR.data.streetTops:
        var hit=Plane(Vector3.UP,slab.h).intersects_ray(origin,ray)
        if hit==null or origin.distance_squared_to(hit)>=origin.distance_squared_to(best): continue
        if rect(slab.rect).has_point(Vector2(hit.x,hit.z)): best=hit
    return Vector2(best.x,best.z)

func route(a: Vector2, b: Vector2) -> PackedVector2Array:
    return levels.walk.route(a,b,0)

# Temporarily reserve nearby bodies on the correct precinct grid. A path query
# is synchronous, so the shared street is restored before the next traveller asks.
func avoid(a,b,obstacles,margin):
    var region=levels.walk.region_at(a)
    if region.is_empty():return PackedVector2Array()
    var grid=levels.walk.grid(region,0)
    var step=grid.cell_size.x
    var start=Vector2i((a/step).round())
    var goal=Vector2i((b/step).round())
    var changed=[]
    if margin>.40:
        for cell in levels.walk.fixtures.wide_cells(grid,margin):
            if cell==start or grid.is_point_solid(cell): continue
            grid.set_point_solid(cell,true)
            changed.append(cell)
    for item in obstacles:
        var radius=margin+item[1]
        var centre=Vector2i((item[0]/step).round())
        var extent=ceili(radius/step)
        for x in range(-extent,extent+1):
            for z in range(-extent,extent+1):
                var cell=centre+Vector2i(x,z)
                if cell==start or cell==goal or not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
                if (Vector2(cell)*step).distance_squared_to(item[0])<radius*radius:
                    grid.set_point_solid(cell,true)
                    changed.append(cell)
    var path=route(a,b)
    var body=preload("res://records/pedestrian_space.gd")
    var try_entry=not changed.is_empty() if path.is_empty() else body.hits(a,path[0],obstacles,margin)
    if try_entry:
        path=PackedVector2Array()
        var heading=a.direction_to(b)
        for angle in [0.,.78,-.78,1.57,-1.57,2.36,-2.36,PI]:
            var entry=Vector2(start+Vector2i(heading.rotated(angle).round()))*step
            if not clear(entry) or body.hits(a,entry,obstacles,margin) or not levels.walk.fixtures.open_span(a,entry): continue
            if not clear(a.lerp(entry,.5)): continue
            var alternate=route(entry,b)
            if alternate.is_empty(): continue
            alternate.insert(0,entry)
            path=alternate
            break
    for cell in changed:grid.set_point_solid(cell,false)
    return path

func detour(a,b,machines):
    var close=[]
    for machine in machines:
        if a.distance_squared_to(machine.at)<25.:close.append([machine.at,machine.radius])
    return avoid(a,b,close,.47)

func restore_crossing(at:Vector2, previous:int) -> Vector2:
    if clear(at): return at
    # These are the retired strips in the saved layout, including its kerb overlaps.
    var quay = Rect2(-34.,-.55,15.,3.6) if previous<11 else Rect2(-34.,-24.85,15.,2.7)
    for strip in [quay,Rect2(-34.,-16.,15.,4.),Rect2(-72.15,5.7,4.3,12.6),
            Rect2(15.65,-26.1,12.7,4.2),Rect2(15.65,-6.1,12.7,4.2)]:
        if strip.grow(.26).has_point(at): return restore_point(at)
    return at

func restore_point(at: Vector2) -> Vector2:
    return levels.walk.nearest(at)

func restore_fixture_goal(at: Vector2) -> Vector2:
    if at.distance_to(Vector2(14.45,-13.))<.12: return ANCHORS.side
    if at.distance_to(Vector2(-55.5,3.05))<.12: return ANCHORS.car
    return restore_point(at) if levels.walk.fixtures.blocked(at) else at

func migrate_point(at: Vector2, version: int) -> Vector2:
    const PREVIOUS = {"clerk":Vector2(-10.1,-8.7),"porter":Vector2(9.6,-12.2),
        "side":Vector2(11.4,-8.0),"late":Vector2(-10.8,-12.2)}
    const FORECOURT = {"waitress":Vector2(-10.6,4.3),"cafe_call":Vector2(-9.45,4.3),"clerk":Vector2(-14.65,-9.),
        "porter":Vector2(15.,-19.2),"driver":Vector2(13.7,.8),"car":Vector2(-1.8,9.5),"side":Vector2(14.45,-9.3),"late":Vector2(-14.3,-23.)}
    for key in FORECOURT:
        if at.distance_squared_to(FORECOURT[key]) < .012: return ANCHORS[key]
    if version > 1: return restore_point(at)
    for key in PREVIOUS:
        if at.distance_squared_to(PREVIOUS[key]) < .01: return ANCHORS[key]
    return restore_point(at)
