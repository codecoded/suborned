extends RefCounted

# Metres. The public entrance faces the fountain. The west arcade and the east
# motor court both join the rear dispatch walk, so a contact is never a cul-de-sac.
const ANCHORS = {
    "waitress": Vector2(-10.6, 4.3), "guard": Vector2(.9,-2.0),
    "clerk": Vector2(-14.65,-9.0), "porter": Vector2(15.,-19.2),
    "driver": Vector2(13.7,.8), "councillor": Vector2(-1.4,-2.4),
    "car": Vector2(-1.8,9.5), "public": Vector2(-.7,-1.2),
    "side": Vector2(14.45,-9.3), "late": Vector2(-14.3,-23.0), "reading": Vector2(-.7,-8.85),
    "rack": Vector2(-14.65,-9.0), "well": Vector2(-3.8,2.2)
}
const CAST = ["waitress","guard","driver","councillor","clerk","porter"]
const CREW = ["Scout","Fixer","Tech","Enforcer"]
const START = [Vector2(-5.3,5.6),Vector2(-4.4,5.0),Vector2(-5.4,6.8),Vector2(-4.1,6.6)]
const BLOCKS = [
    Rect2(-8.5,-24.5,17,21), Rect2(-11.7,-17.1,6.2,6.2), Rect2(5.5,-17.1,6.2,6.2),
    Rect2(-30.38,-3.04,18.47,10.48), Rect2(-23.65,-22.2,6.5,19), Rect2(18.85,-22.2,6.5,19),
    Rect2(-2.5,10.25,4.5,1.65), Rect2(-11.65,-.10,1.28,1.30), Rect2(-11.65,5.53,1.28,1.30),
    Rect2(-6.46,-2.28,1.8,.54), Rect2(4.67,-2.28,1.8,.54),
    Rect2(-2.56,-3.5,.26,3.4), Rect2(2.30,-3.5,.26,3.4),
    Rect2(-8.8,-3.42,5.18,1.05), Rect2(3.62,-3.42,5.18,1.05), Rect2(14.32,4.29,2.26,.85)
]
const FOUNTAIN = Vector2(-1.05,1.78)
const STEP = .5
const MOTOR_GATE = Rect2(8.08,-5.82,10.77,.26)
const READING_ROOM = Rect2(-3.4,-10.35,6.8,5.0)
const VESTIBULE = Rect2(-1.35,-6.15,2.7,3.2)
var nav = AStarGrid2D.new()
var gate_open = false
var reading_open = false

func _init():
    nav.region = Rect2i(-45,-62,95,90)
    nav.cell_size = Vector2.ONE * STEP
    nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    nav.update()
    for x in range(nav.region.position.x,nav.region.end.x):
        for y in range(nav.region.position.y,nav.region.end.y):
            var id = Vector2i(x,y)
            nav.set_point_solid(id,not clear(Vector2(id) * STEP))

static func floor_height(at: Vector2) -> float:
    if READING_ROOM.has_point(at) or VESTIBULE.has_point(at): return .75
    if absf(at.x) > 2.3 or at.y <= -3.5 or at.y >= -.20: return 0.
    var risers = clampi(6-floori((at.y+2.)/.36),1,6)
    return risers*.125

func clear(at: Vector2) -> bool:
    if reading_open and (READING_ROOM.has_point(at) or VESTIBULE.has_point(at)): return true
    if not gate_open and MOTOR_GATE.grow(.28).has_point(at): return false
    if at.distance_squared_to(FOUNTAIN) < 1.96*1.96: return false
    for solid in BLOCKS:
        if solid.grow(.28).has_point(at):
            return false
    return at.x >= -22.5 and at.x <= 24.5 and at.y >= -31. and at.y <= 13.5

func open_motor_gate(open):
    if gate_open == open: return
    gate_open = open
    for x in range(15,40):
        for y in range(-13,-9):
            var cell = Vector2i(x,y)
            nav.set_point_solid(cell,not clear(Vector2(cell)*STEP))

func open_reading_room(open):
    if reading_open == open: return
    reading_open = open
    for x in range(-8,9):
        for y in range(-22,-4):
            var cell = Vector2i(x,y)
            nav.set_point_solid(cell,not clear(Vector2(cell)*STEP))

func route(a: Vector2, b: Vector2) -> PackedVector2Array:
    if not clear(b):
        return PackedVector2Array()
    var ia = Vector2i((a / STEP).round())
    var ib = Vector2i((b / STEP).round())
    if not nav.is_in_boundsv(ia) or not nav.is_in_boundsv(ib) or nav.is_point_solid(ib):
        return PackedVector2Array()
    var path = nav.get_point_path(ia,ib)
    if not path.is_empty():
        path.remove_at(0)
        path.append(b)
    return path


# Re-home a pre-restoration save against the same passability grid as click-to-move.
func restore_point(at: Vector2) -> Vector2:
    var id = Vector2i((at/STEP).round())
    if clear(at) and nav.is_in_boundsv(id) and not nav.is_point_solid(id): return at
    var closest = ANCHORS.public
    var distance = INF
    for x in range(nav.region.position.x,nav.region.end.x):
        for z in range(nav.region.position.y,nav.region.end.y):
            var cell = Vector2i(x,z)
            if nav.is_point_solid(cell): continue
            var point = Vector2(cell)*STEP
            var squared = point.distance_squared_to(at)
            if squared < distance:
                distance = squared
                closest = point
    return closest
