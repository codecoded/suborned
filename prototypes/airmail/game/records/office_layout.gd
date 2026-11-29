extends RefCounted

const PLAN = preload("res://records/office_precinct.json")
const Rooms = preload("res://records/office_rooms.gd")
const ANCHORS = {
    "waitress":Vector2(-75.65,-16.), "guard":Vector2(.9,-2.0),
    "clerk":Vector2(-16.15,-29.2), "porter":Vector2(12.,-30.),
    "driver":Vector2(14.1,-9.8), "councillor":Vector2(-1.4,-2.4),
    "car":Vector2(-55.5,3.05), "public":Vector2(-.7,-1.2), "cafe_call":Vector2(-73.1,-15.),
    "side":Vector2(14.45,-13.), "late":Vector2(-15.1,-30.6), "reading":Vector2(-.7,-8.85),
    "rack":Vector2(-16.15,-29.2), "well":Vector2(-53.,-15.)
}
const CAST = ["waitress","guard","driver","councillor","clerk","porter"]
const CREW = ["Scout","Fixer","Tech","Enforcer"]
const START = [Vector2(-65.,-7.5),Vector2(-64.,-6.4),Vector2(-66.2,-5.5),Vector2(-64.5,-4.8)]
const BLOCKS = [
    Rect2(-8.5,-24.5,17,21),Rect2(-11.7,-17.1,6.2,6.2),Rect2(5.5,-17.1,6.2,6.2),
    Rect2(-2.56,-3.5,.26,3.4),Rect2(2.30,-3.5,.26,3.4),
    Rect2(-57.95,3.80,5.45,1.78),Rect2(-6.46,-2.28,1.8,.54),Rect2(4.67,-2.28,1.8,.54)]
const STEP = .5
const MOTOR_GATE = Rect2(8.08,-5.82,7.65,.26)
const READING_ROOM = Rooms.READING
const VESTIBULE = Rooms.RECEPTION
const FOUNTAIN = Vector2(-57.5,-14.)
const GRID = Rect2i(-180,-94,213,107)
var nav = AStarGrid2D.new()
var rooms = Rooms.new()
var levels = preload("res://roadkit/levels.gd").new()
var gate_open = false
var reading_open = false
var furniture = []
var beds = []
var plots = []
var tables = []
var lamps = []
var troughs = []
var crossing = [Rect2(-34,-16.25,15,4.5),Rect2(-34,-.25,15,3.0)]
var controls = {}

static func point(v): return Vector2(v[0],v[1])
static func rect(v): return Rect2(v[0],v[1],v[2],v[3])
static func place(v,y=0.): return Vector3(v[0],y,v[1])
static func floor_height(at: Vector2) -> float:
    if READING_ROOM.has_point(at) or VESTIBULE.has_point(at): return .75
    if Rooms.DISPATCH.has_point(at): return .09
    for gate in preload("res://roadkit/precinct.json").data.crossings:
        var x = absf(at.x-gate.at[0])-gate.span*.5
        if x<1.68 and absf(at.y-gate.at[1])<gate.width*.5+.12:
            return -.15 if x<=0. else lerpf(-.137,0.,clampf(x/1.65,0.,1.))
    if absf(at.x)>2.3 or at.y<=-3.5 or at.y>=-.20: return 0.
    return clampi(6-floori((at.y+2.)/.36),1,6)*.125

func _init():
    var plan = PLAN.data
    for v in plan.plots.values(): plots.append(rect(v).grow(.12))
    for building in levels.PRECINCT.data.buildings: furniture.append(rect(building.rect))
    for hall in levels.PRECINCT.data.halls:
        var f = rect(hall.rect)
        furniture.append(Rect2(f.position,Vector2(f.size.x,1.37)))
        for side in [-1,1]:
            var leg=Vector2(f.get_center().x+side*(f.size.x*.5-.21),f.end.y-.24)
            furniture.append(Rect2(leg-Vector2(.13,.13),Vector2(.26,.26)))
    for pier in levels.PRECINCT.data.piers: furniture.append(Rect2(point(pier)-Vector2(.32,.32),Vector2(.64,.64)))
    for c in levels.PRECINCT.data.crossings:
        for side in [-1,1]:
            var pole = point(c.at)+Vector2(side*(c.span*.5+.88),side*(c.width*.5+.88))
            furniture.append(Rect2(pole-Vector2(.20,.20),Vector2(.40,.40)))
    for v in plan.tables:
        var table = point(v)
        if table.x > -74. and table.y > -12.: table.x += 5.2
        tables.append(table)
        furniture.append(Rect2(table-Vector2(.81,.64),Vector2(1.62,1.28)))
    for v in [[-34.25,-16.65],[-18.65,-11.32]]:
        furniture.append(Rect2(point(v)-Vector2(.14,.14),Vector2(.28,.28)))
    var stop_x = levels.PRECINCT.data.stop.at[0]
    furniture.append(Rect2(stop_x-3.,3.30-.40,6.,.88))
    furniture.append(Rect2(stop_x-3.80,2.49,7.6,.34))
    for v in plan.troughs:
        var tub=point(v)
        if tub.distance_to(Vector2(-71.5,5.5))<.1: tub=Vector2(-77.6,4.8)
        if tub.distance_to(Vector2(-75.5,5.5))<.1: tub=Vector2(-81.3,4.8)
        troughs.append([tub.x,tub.y])
        furniture.append(Rect2(tub-Vector2(1.3,.43),Vector2(2.6,.86)))
    for v in plan.lamps:
        var post=point(v)
        if post.distance_to(Vector2(-49.2,-3.))<.1: post=Vector2(-54.9,-1.1)
        if post.distance_to(Vector2(-67.7,-28.4))<.1: post=Vector2(-67.7,-26.5)
        lamps.append([post.x,post.y])
    for v in lamps+plan.cypress+[plan.squareMast,plan.cameras.entrance.at,plan.cameras.pickup.at]:
        furniture.append(Rect2(point(v)-Vector2(.25,.25),Vector2(.50,.50)))
    furniture.append(Rect2(point(plan.cabinet)-Vector2(.40,.70),Vector2(.8,1.4)))
    for polygon in plan.beds:
        var vertices = PackedVector2Array()
        for v in polygon: vertices.append(point(v))
        beds.append(vertices)
    controls = {"cabinet":point(plan.cabinetStand),"bay_panel":point(plan.bayStand),"square_panel":point(plan.squareMast)+Vector2(1.,0.)}
    nav.region = GRID
    nav.cell_size = Vector2.ONE*STEP
    nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    nav.update()
    refresh(GRID)

func refresh(region):
    region = region.intersection(GRID)
    for x in range(region.position.x,region.end.x):
        for z in range(region.position.y,region.end.y):
            var cell = Vector2i(x,z)
            nav.set_point_solid(cell,not clear(Vector2(cell)*STEP))

func clear(at: Vector2) -> bool:
    if VESTIBULE.has_point(at) or (reading_open and READING_ROOM.has_point(at)): return true
    if not plots.any(func(p): return p.has_point(at)) and not crossing.any(func(p): return p.has_point(at)): return false
    if not gate_open and MOTOR_GATE.grow(.22).has_point(at): return false
    if at.distance_squared_to(FOUNTAIN)<3.62*3.62 or rooms.blocked(at): return false
    for solid in BLOCKS:
        if solid.grow(.24).has_point(at): return false
    for solid in furniture:
        if solid.grow(.20).has_point(at): return false
    for bed in beds:
        if Geometry2D.is_point_in_polygon(at,bed): return false
    return true

func open_motor_gate(open):
    if gate_open == open: return
    gate_open = open
    refresh(Rect2i(15,-13,19,4))

func open_reading_room(open):
    if reading_open == open: return
    reading_open = open
    refresh(Rect2i(-8,-22,17,18))

func hit_floor(origin,ray):
    var lowest = Plane(Vector3.UP,0).intersects_ray(origin,ray)
    if lowest == null: return null
    # Compare against the raised interior at the actual ray intersection.
    for y in [.822,.108,.095]:
        var on_floor = Plane(Vector3.UP,y).intersects_ray(origin,ray)
        if on_floor == null: continue
        var p = Vector2(on_floor.x,on_floor.z)
        if (y>.8 and (READING_ROOM.has_point(p) or VESTIBULE.has_point(p))) or (y==.108 and Rooms.DISPATCH.has_point(p)) or (y==.095 and rooms.in_cafe(p)):
            return p
    return Vector2(lowest.x,lowest.z)

func route(a: Vector2, b: Vector2) -> PackedVector2Array:
    var ia = Vector2i((a/STEP).round())
    var ib = Vector2i((b/STEP).round())
    if not clear(b) or not nav.is_in_boundsv(ia) or not nav.is_in_boundsv(ib) or nav.is_point_solid(ib): return PackedVector2Array()
    var path = nav.get_point_path(ia,ib)
    if not path.is_empty():
        path.remove_at(0)
        path.append(b)
    return path

# Replan around the machines at this instant. The shared pavement grid is
# restored before the next resident asks for a route.
func detour(a,b,machines):
    var blocked = []
    var start = Vector2i((a/STEP).round())
    var goal = Vector2i((b/STEP).round())
    for robot in machines:
        var centre = Vector2i((robot.at/STEP).round())
        for x in range(-2,3):
            for z in range(-2,3):
                var cell = centre+Vector2i(x,z)
                if cell==start or cell==goal or not nav.is_in_boundsv(cell) or nav.is_point_solid(cell): continue
                if (Vector2(cell)*STEP).distance_squared_to(robot.at)<.99:
                    nav.set_point_solid(cell,true)
                    blocked.append(cell)
    var result = route(a,b)
    for cell in blocked: nav.set_point_solid(cell,false)
    return result

func restore_point(at: Vector2) -> Vector2:
    var cell = Vector2i((at/STEP).round())
    if clear(at) and nav.is_in_boundsv(cell) and not nav.is_point_solid(cell): return at
    var closest = ANCHORS.public
    var distance = INF
    for x in range(GRID.position.x,GRID.end.x):
        for z in range(GRID.position.y,GRID.end.y):
            var id = Vector2i(x,z)
            if nav.is_point_solid(id): continue
            var p = Vector2(id)*STEP
            var d = p.distance_squared_to(at)
            if d < distance:
                distance = d
                closest = p
    return closest
