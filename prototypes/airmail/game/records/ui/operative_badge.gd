extends Button

const S = preload("res://records/ui/field_style.gd")
const FACES = preload("res://records/ui/street-faces.webp")
const FITTINGS = preload("res://records/ui/face-fittings.webp")
const TURQUOISE = Color("#76edcf")
const ACTIONS = ["Moving","Talking","Firing","In transit","Down","Ready","Working","Weapon drawn"]
var slot = 0
var role = ""
var chosen = false
var lead = false
var hp = 5
var capacity = 5
var activity = 5
var expression = 0
var tight = false

func setup(index, title):
    slot = index
    role = title
    custom_minimum_size = Vector2(78,78)
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    for state in ["normal","hover","pressed","disabled","focus"]:
        add_theme_stylebox_override(state,StyleBoxEmpty.new())
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)
    update_hint()

func update_hint():
    tooltip_text = "%d  %s  ·  %s  ·  %d/%d health" % [slot+1,role,ACTIONS[activity],hp,capacity]

func show_state(selected, primary, health, maximum, doing, face):
    if chosen==selected and lead==primary and hp==health and capacity==maximum and activity==doing and expression==face: return
    chosen=selected
    lead=primary
    hp=health
    capacity=maximum
    activity=doing
    expression=face
    disabled=hp<=0
    update_hint()
    queue_redraw()

func compact(value):
    if value==tight: return
    tight=value
    custom_minimum_size=Vector2(64,60) if tight else Vector2(78,78)
    queue_redraw()

func _draw():
    var radius=21. if tight else 28.
    var c=Vector2(29 if tight else 37,radius+5.)
    var size2=Vector2.ONE*radius
    var ink=Color("#102728")
    var rim=TURQUOISE if chosen else Color("#ded6bc")
    draw_circle(c+Vector2(1,2),radius+4.,Color("#081f25a8"),true,-1.,true)
    draw_circle(c,radius+1.,S.IVORY,true,-1.,true)
    draw_texture_rect_region(FACES,Rect2(c-size2,size2*2.),Rect2(slot*128,expression*128,128,128))
    if chosen or is_hovered():
        var bezel=radius+4.
        var area=Rect2(c-Vector2.ONE*bezel,Vector2.ONE*bezel*2.)
        draw_texture_rect_region(FITTINGS,area,Rect2(0 if lead else 128,0,128,128))
    var pitch=4.7 if tight else 5.5
    for i in capacity:
        var pos=c+Vector2(radius+6.,(i-(capacity-1)*.5)*pitch)
        draw_circle(pos,2.7,ink,true,-1.,true)
        draw_circle(pos,1.7,(S.ALARM if hp<=2 else TURQUOISE) if i<hp else Color("#64716a"),true,-1.,true)
    var key=c+Vector2(-radius*.86,-radius*.68)
    draw_circle(key,8.5,ink,true,-1.,true)
    draw_arc(key,8.1,0.,TAU,24,rim,1.,true)
    draw_string(S.HEAVY,key+Vector2(-8,4),str(slot+1),HORIZONTAL_ALIGNMENT_CENTER,16,11,S.IVORY)
    if activity!=5 or lead:
        var act=c+Vector2(radius*.74,radius*.66)
        draw_circle(act,10.5,ink,true,-1.,true)
        draw_arc(act,9.,0.,TAU,24,S.ALARM if activity in [2,4] else rim,1.4,true)
        draw_texture_rect_region(FITTINGS,Rect2(act-Vector2.ONE*7.5,Vector2.ONE*15),Rect2(256+64*(activity%4)+8,64*floori(activity/4.)+8,48,48),S.IVORY)
    var baseline=c.y+radius+(10 if tight else 12)
    var width=S.HEAVY.get_string_size(role,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
    var label=Rect2(c.x-width*.5-5.,baseline-11.,width+10.,14.)
    draw_rect(label,Color("#102828ed"))
    draw_string(S.HEAVY,Vector2(label.position.x,baseline),role,HORIZONTAL_ALIGNMENT_CENTER,label.size.x,12,S.IVORY)
