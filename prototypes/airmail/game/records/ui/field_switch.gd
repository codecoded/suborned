extends Button

const S = preload("res://records/ui/field_style.gd")
var legend = ""
var picture: Texture2D
var compact = false
var lit = false

func make(host, words, image, callback):
    legend = words
    picture = image
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        add_theme_stylebox_override(state, StyleBoxEmpty.new())
    host.add_child(self)
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)
    button_down.connect(queue_redraw)
    button_up.connect(queue_redraw)
    pressed.connect(callback)
    fit()

func set_mode(words,on):
    if words == legend and on == lit: return
    legend = words
    lit = on
    fit()

func set_compact(value):
    if value == compact: return
    compact = value
    fit()

func fit():
    var label_width = S.HEAVY.get_string_size(legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
    custom_minimum_size = Vector2(36 if compact else 42+ceilf(label_width), 34)
    queue_redraw()

func _draw():
    var c = size*.5
    var accent = S.LIVE if lit else S.IVORY
    if is_hovered() or button_pressed:
        draw_rect(Rect2(2,3,size.x-4.,size.y-6.),Color("#2c4e4b"))
    var x = c.x-9. if compact else 9.
    draw_texture_rect(picture,Rect2(x,c.y-9.,18,18),false,accent)
    if not compact: draw_string(S.HEAVY,Vector2(x+25.,c.y+5.),legend,HORIZONTAL_ALIGNMENT_LEFT,size.x-x-25.,14,accent)
    if lit: draw_line(Vector2(x,c.y+12.),Vector2(x+15.,c.y+12.),accent,1.8,true)
    if get_index()>0: draw_line(Vector2(.5,c.y-7.),Vector2(.5,c.y+7.),Color("#63776e"),1.,true)
