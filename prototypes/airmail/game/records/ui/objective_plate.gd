extends Button

const S=preload("res://records/ui/field_style.gd")
var instruction=""
var caption="THE HANDOVER"

func _ready():
    clip_contents=true
    focus_mode=Control.FOCUS_NONE
    mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)

func set_instruction(words, available):
    var extent=clampf(80.+S.HEAVY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,180.,maxf(180.,available))
    if words==instruction and is_equal_approx(size.x,ceilf(extent)): return
    instruction=words
    size=Vector2(ceilf(extent),54)
    queue_redraw()

func _draw():
    if instruction=="": return
    var rim=S.AMBER if is_hovered() else S.PALE
    var bounds=Rect2(Vector2.ZERO,size)
    S.enamel_box().draw(get_canvas_item(),bounds)
    var seal=Vector2(27,27)
    draw_circle(seal,14.5,Color("#112f32"),true,-1.,true)
    draw_arc(seal,13.,0.,TAU,36,rim,1.3,true)
    draw_arc(seal,10.5,0.,TAU,36,Color("#74938c"),.8,true)
    draw_colored_polygon(PackedVector2Array([seal+Vector2.UP*7.,seal+Vector2.RIGHT*4.,seal+Vector2.DOWN*7.,seal+Vector2.LEFT*4.]),rim)
    draw_string(S.HEAVY,Vector2(49,20),caption,HORIZONTAL_ALIGNMENT_LEFT,size.x-62.,11,rim)
    draw_string(S.HEAVY,Vector2(48,40),instruction,HORIZONTAL_ALIGNMENT_LEFT,size.x-74.,19,S.IVORY)
