extends RefCounted

# Metres. The public entrance faces the fountain. The west arcade and the east
# motor court both join the rear dispatch walk, so a contact is never a cul-de-sac.
const ANCHORS = {
    "waitress": Vector2(-10.6, 4.3), "guard": Vector2(.9,-2.0),
    "clerk": Vector2(-10.1,-8.7), "porter": Vector2(9.6,-12.2),
    "driver": Vector2(13.7,.8), "councillor": Vector2(-1.4,-2.4),
    "car": Vector2(-1.8,9.5), "public": Vector2(-.7,-1.2),
    "side": Vector2(11.4,-8.0), "late": Vector2(-10.8,-12.2), "reading": Vector2(-.7,-8.85),
    "rack": Vector2(-10.1,-8.7), "well": Vector2(-3.8,2.2)
}
const CAST = ["waitress","guard","driver","councillor","clerk","porter"]
const CREW = ["Scout","Fixer","Tech","Enforcer"]
const START = [Vector2(-5.3,5.6),Vector2(-4.4,5.0),Vector2(-5.4,6.8),Vector2(-4.1,6.6)]
const BLOCKS = [
    Rect2(-8.1,-15.8,16.2,12.35), Rect2(-23.0,-.7,11.2,8.0),
    Rect2(-18.4,-13.6,6.5,10.35), Rect2(15.7,-14.1,8.0,20.0),
    Rect2(-3.0,.65,3.9,2.25), Rect2(-2.5,10.25,4.5,1.65)
]
const STEP = .5
const MOTOR_GATE = Rect2(8.08,-5.82,7.65,.26)
const READING_ROOM = Rect2(-3.4,-10.35,6.8,5.0)
const VESTIBULE = Rect2(-1.35,-6.15,2.7,3.2)
var nav = AStarGrid2D.new()
var gate_open = false
var reading_open = false

func _init():
    nav.region = Rect2i(-33,-39,68,67)
    nav.cell_size = Vector2.ONE * STEP
    nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    nav.update()
    for x in range(nav.region.position.x,nav.region.end.x):
        for y in range(nav.region.position.y,nav.region.end.y):
            var id = Vector2i(x,y)
            nav.set_point_solid(id,not clear(Vector2(id) * STEP))

func clear(at: Vector2) -> bool:
    if reading_open and (READING_ROOM.has_point(at) or VESTIBULE.has_point(at)): return true
    if not gate_open and MOTOR_GATE.grow(.28).has_point(at): return false
    for solid in BLOCKS:
        if solid.grow(.28).has_point(at):
            return false
    return at.x >= -16.5 and at.x <= 17.0 and at.y >= -19.5 and at.y <= 13.5

func open_motor_gate(open):
    if gate_open == open: return
    gate_open = open
    for x in range(15,34):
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
