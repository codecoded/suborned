extends Button

const S = preload("res://records/ui/field_style.gd")
const FACES = preload("res://records/ui/street-faces.webp")
const FITTINGS = preload("res://records/ui/face-fittings.webp")
const EYE = preload("res://records/ui/eye_open.png")
const ACTIONS = ["Moving", "Talking", "Firing", "In transit", "Down", "Ready", "Working", "Weapon drawn", "Watching", "Listening"]
var slot = 0
var role = ""
var chosen = false
var lead = false
var hp = 5
var capacity = 5
var activity = 5
var expression = 0
var tight = false
var assignment = ""
var reveal = 0.
var animation: Tween

func setup(index, title):
    slot = index
    role = title
    custom_minimum_size = Vector2(184, 74)
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        add_theme_stylebox_override(state, StyleBoxEmpty.new())
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)
    update_hint()

func update_hint():
    tooltip_text = "%d  %s  ·  %s  ·  %d/%d health" % [slot+1, role, status_line(), hp, capacity]

func status_line():
    return assignment if assignment != "" else ACTIONS[activity]

func show_state(selected, primary, health, maximum, doing, face, task = ""):
    if chosen == selected and lead == primary and hp == health and capacity == maximum and activity == doing and expression == face and assignment == task:
        return
    if lead != primary:
        if animation: animation.kill()
        animation = create_tween()
        animation.tween_method(set_reveal, reveal, 1. if primary else 0., .14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    chosen = selected
    lead = primary
    hp = health
    capacity = maximum
    activity = doing
    expression = face
    assignment = task
    disabled = hp <= 0
    update_hint()
    queue_redraw()

func set_reveal(value: float):
    reveal = value
    queue_redraw()

func compact(value):
    if tight == value: return
    tight = value
    custom_minimum_size = Vector2(139, 52) if tight else Vector2(184, 74)
    queue_redraw()

# The empty part of an unselected row belongs to the street.
func _has_point(point: Vector2) -> bool:
    var c = centre()
    if point.distance_squared_to(c) <= pow(radius()+9., 2): return true
    return (lead or is_hovered()) and Rect2(c.x, c.y-18., wing_width(), 36.).has_point(point)

func centre():
    return Vector2(27, 26) if tight else Vector2(38, 36)

func radius():
    return 20.5 if tight else 30.5

func wing_width():
    var line_width = maxf(S.HEAVY.get_string_size(role, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, S.FONT.get_string_size(status_line(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
    return minf(size.x-centre().x-2., radius()+line_width+29.)

func _draw():
    var c = centre()
    var r = radius()
    var wing = reveal if not is_hovered() else 1.
    if wing > .01: draw_wing(c, r, wing)
    var rim = S.LIVE if lead else (S.IVORY if chosen or is_hovered() else Color("#c9c1a8"))
    draw_circle(c+Vector2(0, 2), r+3.5, Color("#091a20b0"), true, -1., true)
    draw_circle(c, r+2.4, S.LACQUER, true, -1., true)
    draw_circle(c, r+1.1, rim, true, -1., true)
    draw_texture_rect_region(FACES, Rect2(c-Vector2.ONE*r, Vector2.ONE*r*2.), Rect2(slot*128, expression*128, 128, 128))
    if lead: draw_arc(c, r+3., PI*.59, PI*1.6, 38, S.LIVE, 2., true)
    # The number and a short arc of lamps stay outside the eyes and mouth.
    var pitch = minf(.22, 1.22/maxi(capacity-1, 1))
    for i in capacity:
        var angle = (i-(capacity-1)*.5)*pitch
        var p = c+Vector2.RIGHT.rotated(angle)*(r+5.)
        var colour = (S.ALARM if hp<=2 else S.LIVE) if i<hp else Color("#596563")
        draw_circle(p, 2.85, S.LACQUER, true, -1., true)
        draw_circle(p, 1.85, colour, true, -1., true)
    var key = c + Vector2(-r*.83, -r*.73)
    var key_radius = 7.8 if tight else 9.
    draw_circle(key, key_radius+1.3, S.LACQUER, true, -1., true)
    draw_circle(key, key_radius, S.IVORY, true, -1., true)
    draw_string(S.HEAVY, key+Vector2(-9., 4.), str(slot+1), HORIZONTAL_ALIGNMENT_CENTER, 18., 12, S.LACQUER)
    if activity != 5:
        var badge = c+Vector2(r*.66, r*.78)
        var alert = activity in [2,4]
        draw_circle(badge, 10., S.LACQUER, true, -1., true)
        draw_arc(badge, 9.3, 0., TAU, 28, S.ALARM if alert else rim, 1.4, true)
        var box = Rect2(badge-Vector2.ONE*7., Vector2.ONE*14.)
        if activity == 8: draw_texture_rect(EYE,box,false,S.IVORY)
        elif activity == 9:
            for radius_px in [3.,6.]: draw_arc(badge-Vector2(2.,0.),radius_px,-1.2,1.2,10,S.IVORY,1.5,true)
            draw_circle(badge-Vector2(3.,0.),1.3,S.IVORY)
        else:
            var region = Rect2(64*(activity%4)+8, 64*floori(activity/4.)+8, 48, 48)
            draw_texture_rect_region(FITTINGS,box,region,S.IVORY)

func draw_wing(c: Vector2, r: float, amount: float):
    var length = wing_width()
    var right = c.x+length-8.*(1.-amount)
    var half = 16. if tight else 19.
    var a = c-Vector2(0, half)
    var b = Vector2(right, a.y)
    var d = c+Vector2(0, half)
    var e = Vector2(right-12., d.y)
    draw_colored_polygon(PackedVector2Array([a, b, e, d]), Color(S.LACQUER, amount*.98))
    draw_line(a+Vector2.DOWN*.7, b+Vector2.DOWN*.7, Color(S.PALE, amount*.7), 1., true)
    draw_line(b-Vector2.RIGHT*1.2, e-Vector2.RIGHT*1.2, Color(S.LIVE, amount), 2., true)
    var x = c.x+r+11.
    draw_string(S.HEAVY, Vector2(x,c.y-.5), role, HORIZONTAL_ALIGNMENT_LEFT, right-x-6., 16 if tight else 19, Color(S.IVORY, amount))
    draw_string(S.FONT, Vector2(x,c.y+12.), status_line(), HORIZONTAL_ALIGNMENT_LEFT, right-x-10., 12 if tight else 13, Color(Color("#cde1d7"), amount))
