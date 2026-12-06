extends Button

const S = preload("res://records/ui/field_style.gd")
const FACES = preload("res://records/ui/cell-portraits.webp")
const W = 79
const H = 86
var slot = 0
var role = ""
var chosen = false
var lead = false
var hp = 1.
var armed = false

func setup(index, title):
    slot = index
    role = title
    tooltip_text = "%d  %s   ·   Ready" % [index+1,title]
    custom_minimum_size = Vector2(W,H)
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    for state in ["normal","hover","pressed","disabled","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)

func show_state(selected, primary, fraction, drawn):
    if chosen == selected and lead == primary and hp == fraction and armed == drawn: return
    chosen = selected
    lead = primary
    hp = fraction
    armed = drawn
    disabled = hp <= 0.
    tooltip_text = "%d  %s   ·   %s" % [slot+1, role, ("Down" if disabled else ("Armed" if armed else "Ready"))]
    queue_redraw()

func _draw():
    var w = size.x
    var h = size.y
    var rim = S.AMBER if chosen else (S.IVORY if is_hovered() else Color("#82908f"))
    var outer = PackedVector2Array([Vector2(8,0),Vector2(w,0),Vector2(w,h-8),Vector2(w-8,h),Vector2(0,h),Vector2(0,8)])
    draw_colored_polygon(outer,S.SHELL)
    var face = PackedVector2Array([Vector2(9,3),Vector2(w-3,3),Vector2(w-3,h-24),Vector2(3,h-24),Vector2(3,9)])
    var uv = PackedVector2Array()
    for p in face:
        uv.append(Vector2((slot+(p.x-3.)/(w-6.))*.25, .045+(p.y-3.)/(h-27.)*.85))
    var tone = Color.WHITE if chosen or is_hovered() else Color("#ced1cb")
    if disabled: tone = Color("#666a6c")
    draw_polygon(face,PackedColorArray([tone]),uv,FACES)
    outer.append(outer[0])
    draw_polyline(outer,rim,2. if chosen else 1.,true)
    draw_rect(Rect2(2,4,19,18),S.AMBER if lead else S.SHELL)
    draw_string(S.HEAVY,Vector2(2,18),str(slot+1),HORIZONTAL_ALIGNMENT_CENTER,19,13,S.SHELL if lead else S.IVORY)
    draw_string(S.HEAVY,Vector2(3,h-9),role.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,w-6,13,S.IVORY)
    draw_rect(Rect2(6,h-5,w-17,2),Color("#485453"))
    draw_rect(Rect2(6,h-5,(w-17)*hp,2),S.ALARM if hp<=.35 else rim)
    if lead: draw_line(Vector2(24,1),Vector2(w-2,1),S.AMBER,3.,true)
    if armed: draw_texture_rect(preload("res://records/ui/fire.png"),Rect2(w-21,3,18,18),false,S.ALARM)
    if disabled:
        draw_line(Vector2(12,15),Vector2(w-12,h-33),S.ALARM,2.,true)
        draw_line(Vector2(w-12,15),Vector2(12,h-33),S.ALARM,2.,true)
