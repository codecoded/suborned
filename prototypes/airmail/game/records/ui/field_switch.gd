extends Button

const S=preload("res://records/ui/field_style.gd")
var legend=""
var picture
var key_label=""
var lit=false

func make(host, words, image, key, callback):
    legend=words
    picture=image
    key_label=key
    custom_minimum_size=Vector2(51,53)
    focus_mode=Control.FOCUS_NONE
    mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    for state in ["normal","hover","pressed","disabled","focus"]:
        add_theme_stylebox_override(state,StyleBoxEmpty.new())
    host.add_child(self)
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)
    pressed.connect(callback)

func set_mode(words,on):
    if words==legend and on==lit: return
    legend=words
    lit=on
    queue_redraw()

func _draw():
    var centre=Vector2(size.x*.5,19.)
    var edge=Color("#79ebd0") if lit else (S.IVORY if is_hovered() else Color("#abbdb0"))
    draw_circle(centre+Vector2(0,1),17.5,Color("#0f2125d9"),true,-1.,true)
    draw_circle(centre,15.,Color("#23524c") if lit or is_hovered() else Color("#143334"),true,-1.,true)
    draw_arc(centre,15.5,0.,TAU,32,edge,1.4,true)
    draw_arc(centre,12.8,PI,TAU,24,Color("#5e8174"),1.,true)
    draw_texture_rect(picture,Rect2(centre-Vector2.ONE*8.,Vector2.ONE*16.),false,S.IVORY)
    if key_label!="":
        var marker=centre+Vector2(12,-11)
        draw_circle(marker,6.8,S.IVORY,true,-1.,true)
        draw_string(S.HEAVY,marker+Vector2(-6.,3.5),key_label,HORIZONTAL_ALIGNMENT_CENTER,12,10,S.SHELL)
    var width=S.HEAVY.get_string_size(legend,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
    draw_rect(Rect2(centre.x-width*.5-4.,36.,width+8.,15.),Color("#112b2de9"))
    draw_string(S.HEAVY,Vector2(0,47),legend,HORIZONTAL_ALIGNMENT_CENTER,size.x,12,S.IVORY)
