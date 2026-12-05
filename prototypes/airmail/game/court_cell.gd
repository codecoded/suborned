extends Node

const ROLES = ["Scout", "Fixer", "Tech", "Enforcer"]
const FIGURES = [preload("res://assets/scout.glb"), null, preload("res://assets/tech.glb"), preload("res://assets/enforcer.glb")]
const FACES = [preload("res://assets/scout_cameo.png"), preload("res://assets/fixer_cameo.png"),
    preload("res://assets/tech_cameo.png"), preload("res://assets/enforcer_cameo.png")]
const FIXER = 1
const ALL = 15
const START = [Vector2(-1.65, -.95), Vector2.ZERO, Vector2(-.25, 2.78), Vector2(2.15, -1.2)]
const SPACING = [Vector2(-1.15, -.76), Vector2(.95, -.76), Vector2(-.95, .82), Vector2(1.15, .82)]

var city
var members = []
var routes = []
var walking = [false, false, false, false]
var selection = 1 << FIXER
var active_index = FIXER
var strip = HBoxContainer.new()
var camera_choice = OptionButton.new()
var faces = []
var rules = []


func setup(street):
    city = street
    for i in ROLES.size():
        var actor = city.guide
        if i != FIXER:
            actor = FIGURES[i].instantiate()
            add_child(actor)
            var at = city.orders.point(city.guide) + START[i]
            actor.position = city.orders.position3(at)
            actor.rotation.y = city.guide.rotation.y + (i - 1.5) * .32
            var anim = city.animation(actor, "idle")
            if anim:
                anim.seek(i * .23, true)
        for prop in actor.find_children("CellWeapon*","MeshInstance3D",true,false): prop.hide()
        members.append(actor)
        routes.append(PackedVector2Array())
    make_strip()
    refresh()


func has_member(i: int) -> bool:
    return (selection & (1 << i)) != 0


func solo() -> int:
    for i in members.size():
        if selection == 1 << i:
            return i
    return -1


func centre(whole_cell = false) -> Vector3:
    var point = Vector3.ZERO
    var count = 0
    for i in members.size():
        if whole_cell or has_member(i):
            point += members[i].position
            count += 1
    return point / count


func street_member():
    var only = solo()
    return members[only if only >= 0 else FIXER]


func select_member(i: int, add = false):
    var mask = ALL if i < 0 else 1 << i
    if i >= 0 and add:
        mask = selection ^ mask
    if mask == 0:
        return
    selection = mask
    if i >= 0 and has_member(i):
        active_index = i
    elif not has_member(active_index):
        for j in members.size():
            if has_member(j):
                active_index = j
                break
    city.plan_marks.following = false
    if not has_member(FIXER) and (city.dialogue.speaker >= 0 or city.dialogue.approach >= 0):
        city.dialogue.close()
    refresh()


func refresh():
    camera_choice.set_item_text(2, "Follow " + ROLES[active_index])
    for i in members.size():
        var selected = has_member(i)
        faces[i].modulate = Color.WHITE if selected else Color(.76, .76, .76)
        rules[i].color = Color("#91eee1") if selected else Color.TRANSPARENT
        if city.plan_marks:
            city.mark_figure(members[i], city.iso and selected)


func pick(mouse: Vector2) -> int:
    var nearest = -1
    var error = INF
    for i in members.size():
        var p = members[i].position
        if city.camera.is_position_behind(p):
            continue
        var a = city.camera.unproject_position(p + Vector3.UP * 1.82)
        var b = city.camera.unproject_position(p)
        var d = mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse, a, b))
        if d < clampf(a.distance_to(b) * .15, 7., 24.) and d < error:
            nearest = i
            error = d
    return nearest


func issue(goal: Vector2) -> bool:
    if not city.block.clear_at(goal):
        return false
    var single = solo() >= 0
    var reserved = []
    var orders = {}
    for i in members.size():
        if not has_member(i):
            continue
        var start = city.orders.point(members[i])
        var offset = Vector2.ZERO if single else SPACING[i].rotated(-city.yaw)
        var choices = [goal + offset]
        if not single:
            for ring in [1.25, 2.3, 3.15]:
                for n in 8:
                    choices.append(goal + offset.normalized().rotated(n * TAU / 8.) * ring)
        for spot in choices:
            if reserved.any(func(at): return at.distance_squared_to(spot) < .85):
                continue
            var route = city.route_between(start, spot)
            if route.is_empty():
                continue
            orders[i] = route
            reserved.append(spot)
            break
    # An order in a narrow lane either has space for everyone selected or waits.
    for i in members.size():
        if has_member(i) and not orders.has(i):
            return false
    for i in orders:
        if i == FIXER:
            city.waypoints = orders[i]
        else:
            routes[i] = orders[i]
    city.plan_marks.following = false
    return true


func tick(dt: float, axis: Vector2):
    if axis != Vector2.ZERO:
        city.plan_marks.following = false
    var stride = minf(dt, .1) * 3.
    for i in members.size():
        if i == FIXER:
            continue
        var path: PackedVector2Array = routes[i]
        var actor = members[i]
        var from = city.orders.point(actor)
        var direction = Vector2.ZERO
        var distance = stride
        if axis != Vector2.ZERO and has_member(i):
            path.clear()
            direction = axis.normalized().rotated(-city.yaw)
        elif not path.is_empty():
            var step = path[0] - from
            direction = step.normalized()
            distance = minf(distance, step.length())
            if step.length() <= stride:
                path.remove_at(0)
        routes[i] = path
        var to = from + direction * distance
        var moved = distance > .0001 and direction != Vector2.ZERO and city.block.clear_at(to)
        if moved:
            actor.position = city.orders.position3(to)
            actor.rotation.y = atan2(direction.x, direction.y)
        if walking[i] != moved:
            city.animation(actor, "walk" if moved else "idle")
            walking[i] = moved


func goal_for(i: int):
    var path = city.waypoints if i == FIXER else routes[i]
    return path[-1] if not path.is_empty() else null


func make_strip():
    city.hud.add_child(strip)
    strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    strip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
    strip.offset_right = -20.
    strip.offset_bottom = -19.
    strip.add_theme_constant_override("separation", 4)
    strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for i in ROLES.size():
        var button = Button.new()
        strip.add_child(button)
        button.flat = true
        button.focus_mode = Control.FOCUS_NONE
        button.custom_minimum_size = Vector2(64, 71)
        button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        button.tooltip_text = "Select " + ROLES[i] + "   ·   Shift to add or remove"
        button.pressed.connect(func(): select_member(i, Input.is_key_pressed(KEY_SHIFT)))
        var face = TextureRect.new()
        button.add_child(face)
        face.texture = FACES[i]
        face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        face.position = Vector2(8, 0)
        face.size = Vector2(48, 48)
        face.mouse_filter = Control.MOUSE_FILTER_IGNORE
        faces.append(face)
        var label = Label.new()
        button.add_child(label)
        label.text = "%s %s" % [i + 1, ROLES[i]]
        label.position = Vector2(0, 48)
        label.size.x = 64
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.add_theme_font_size_override("font_size", 13)
        label.add_theme_color_override("font_outline_color", Color("#203032"))
        label.add_theme_constant_override("outline_size", 4)
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var rule = ColorRect.new()
        button.add_child(rule)
        rule.position = Vector2(12, 68)
        rule.size = Vector2(40, 2)
        rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
        rules.append(rule)
    var all = Button.new()
    strip.add_child(all)
    all.text = "0  All"
    all.tooltip_text = "Select the whole cell"
    all.flat = true
    all.focus_mode = Control.FOCUS_NONE
    all.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    all.add_theme_font_size_override("font_size", 14)
    all.add_theme_color_override("font_outline_color", Color("#203032"))
    all.add_theme_constant_override("outline_size", 4)
    all.pressed.connect(select_member.bind(-1))
    strip.add_child(camera_choice)
    camera_choice.add_item("Free pan")
    camera_choice.add_item("Follow cell")
    camera_choice.add_item("Follow agent")
    camera_choice.select(2)
    camera_choice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    camera_choice.tooltip_text = "Camera follow target   ·   C to cycle"
    camera_choice.item_selected.connect(func(index): city.plan_marks.set_subject(index))
    strip.hide()
