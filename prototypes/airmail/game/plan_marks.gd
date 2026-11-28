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
const EDGE = Color("#192e30")
const CELL = Color("#91eee1")
const CONTACT = Color("#ffe0a3")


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


func arc_at(at: Vector3, radius: float, begin: float, end: float, color: Color):
    var points = PackedVector2Array()
    var centre = city.camera.unproject_position(at)
    for i in 25:
        var angle = lerpf(begin, end, float(i) / 24.)
        points.append(centre + radius * (axis_x * cos(angle) + axis_z * sin(angle)))
    var width = clampf(get_viewport_rect().size.y / 430., 1.4, 3.)
    draw_polyline(points, EDGE, width + 2., true)
    draw_polyline(points, color, width, true)


func _draw():
    if not city or not city.iso:
        return
    var origin = city.camera.unproject_position(city.guide.position)
    axis_x = city.camera.unproject_position(city.guide.position + Vector3.RIGHT) - origin
    axis_z = city.camera.unproject_position(city.guide.position + Vector3.BACK) - origin
    for i in city.cell.members.size():
        var at = city.cell.members[i].position
        if not city.cell.has_member(i):
            arc_at(at, .36, .35, PI - .35, Color("#8fb8ab"))
            continue
        arc_at(at, .48, 0., TAU, CELL)
        var goal = city.cell.goal_for(i)
        if goal != null:
            var end = Vector3(goal.x, at.y, goal.y)
            if end.distance_squared_to(at) > 1.:
                for j in 4:
                    var start = PI * .5 * j
                    arc_at(end, .31, start, start + .75, CELL)
    if focus >= 0:
        var at = city.orders.person(focus).position
        for i in 3:
            var start = i * TAU / 3.
            arc_at(at, .55, start + .18, start + TAU / 3. - .18, CONTACT)
