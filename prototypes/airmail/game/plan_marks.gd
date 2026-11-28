extends Node2D

# Project the foot circles through the play camera. They keep the same ground
# plane as the person, including when a solid roof covers that person.
var city
var focus = -1
var active = false
var following = false
var followed = -1
var pan = Vector3.ZERO
var axis_x = Vector2.ZERO
var axis_z = Vector2.ZERO
enum Ring { SELECTED, ALLY, CONTACT, DESTINATION }
const CORNERS = [Vector2(-1.7, -1.7), Vector2(1.7, -1.7), Vector2(1.7, 1.7), Vector2(-1.7, 1.7)]
var vertices = PackedVector2Array()
var uvs = PackedVector2Array()
var indices = PackedInt32Array()


func _ready():
    var ring_material = ShaderMaterial.new()
    ring_material.shader = preload("res://plan_rings.gdshader")
    material = ring_material


func carrier() -> int:
    if city.orders.pending.is_empty():
        return -1
    return city.orders.chain[city.orders.heard]


func toggle_follow():
    if following:
        following = false
    elif carrier() >= 0:
        followed = carrier()
        following = true


func advance(street, dt: float):
    city = street
    if not city.iso:
        following = false
        pan = Vector3.ZERO
        return
    var target = carrier()
    if city.dialogue.speaker >= 0:
        following = false
    if following and target >= 0:
        followed = target
    var target_position = city.orders.person(followed).position if following else city.cell.centre()
    var offset = target_position - city.guide.position
    pan = pan.lerp(offset, 1. - exp(-minf(dt, .1) * 5.8))


func update_selection(street):
    city = street
    if active != city.iso:
        active = city.iso
        city.block.detail.set_plan(active)
        city.court.detail.set_plan(active)
        city.cell.strip.visible = active
        city.cell.refresh()
        city.arcade_light.plan_light(active)
        if not active:
            following = false
            pan = Vector3.ZERO
    var selected = -1
    if active:
        selected = city.dialogue.speaker if city.dialogue.speaker >= 0 else city.dialogue.approach
        if selected < 0:
            selected = followed if following else carrier()
    if selected != focus:
        if focus >= 0:
            city.mark_figure(city.orders.person(focus), false, true)
        if selected >= 0:
            city.mark_figure(city.orders.person(selected), true, true)
        focus = selected
    visible = active and (city.hud.visible or city.timings != null)
    if visible:
        queue_redraw()


func ring(at: Vector3, radius: float, kind: Ring):
    var centre = city.camera.unproject_position(at)
    var base = vertices.size()
    for corner in CORNERS:
        vertices.append(centre + radius * (axis_x * corner.x + axis_z * corner.y))
        uvs.append(corner + Vector2(kind * 4., 0.))
    for i in [0, 1, 2, 0, 2, 3]:
        indices.append(base + i)


func _draw():
    if not city or not city.iso:
        return
    vertices.clear()
    uvs.clear()
    indices.clear()
    var origin = city.camera.unproject_position(city.guide.position)
    axis_x = city.camera.unproject_position(city.guide.position + Vector3.RIGHT) - origin
    axis_z = city.camera.unproject_position(city.guide.position + Vector3.BACK) - origin
    for i in city.cell.members.size():
        var at = city.cell.members[i].position
        if not city.cell.has_member(i):
            ring(at, .36, Ring.ALLY)
            continue
        ring(at, .48, Ring.SELECTED)
        var goal = city.cell.goal_for(i)
        if goal != null:
            var end = Vector3(goal.x, at.y, goal.y)
            if end.distance_squared_to(at) > 1.:
                ring(end, .31, Ring.DESTINATION)
    if focus >= 0:
        ring(city.orders.person(focus).position, .55, Ring.CONTACT)
    RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, vertices, PackedColorArray(), uvs)
