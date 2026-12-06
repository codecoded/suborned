extends Button

const S = preload("res://records/ui/field_style.gd")
var instruction = ""
var caption = "THE HANDOVER"

func _ready():
    clip_contents = true
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)

func set_instruction(words, available):
    var extent = minf(available,27.+S.HEAVY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+15.)
    if words==instruction and is_equal_approx(size.x,ceilf(extent)): return
    instruction = words
    size = Vector2(ceilf(extent),47)
    queue_redraw()

func _draw():
    if instruction=="": return
    var w = size.x
    var rim = S.AMBER if is_hovered() else Color("#b79a60")
    var plate = PackedVector2Array([Vector2(0,0),Vector2(w,0),Vector2(w,32),Vector2(w-10,47),Vector2(0,47)])
    draw_colored_polygon(plate,S.RAISED if is_hovered() else S.SHELL)
    plate.append(plate[0])
    draw_polyline(plate,rim,1.,true)
    draw_rect(Rect2(0,0,3,47),S.AMBER)
    draw_string(S.HEAVY,Vector2(11,14),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,11,S.AMBER)
    var diamond = PackedVector2Array([Vector2(12,32),Vector2(16,27),Vector2(20,32),Vector2(16,37)])
    draw_colored_polygon(diamond,S.AMBER)
    draw_string(S.HEAVY,Vector2(26,39),instruction,HORIZONTAL_ALIGNMENT_LEFT,w-36,21,S.IVORY)
