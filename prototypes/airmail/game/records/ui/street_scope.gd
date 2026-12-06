extends Button

const S=preload("res://records/ui/field_style.gd")
const CHART=preload("res://records/ui/scope-chart.png")
const R=42.
const RANGE=39.
const C=Vector2(53,53)
var hud
var last=0
var polygon=PackedVector2Array()

func build(owner_hud):
    hud=owner_hud
    for i in 56: polygon.append(C+Vector2.RIGHT.rotated(TAU*i/56.)*R)
    custom_minimum_size=Vector2(106,106)
    mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    focus_mode=Control.FOCUS_NONE
    tooltip_text="Centre view on the selected operative  [F]"
    for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
    pressed.connect(func(): hud.ui.game.follow=true; hud.ui.game.camera_at(1.))
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)

func refresh():
    var now=Time.get_ticks_msec()
    if visible and now>=last:
        last=now+125
        queue_redraw()

func _draw():
    if not hud or not is_instance_valid(hud.ui.game.camera): return
    var game=hud.ui.game
    var centre=game.location(str(game.active))
    var bounds=game.L.HARBOUR.data.surveyBounds
    var origin=Vector2(bounds[0],bounds[1])
    var extent=Vector2(bounds[2],bounds[3])-origin
    var uv=PackedVector2Array()
    for p in polygon: uv.append((centre+(p-C)*(RANGE/R)-origin)/extent)
    draw_circle(C+Vector2(0,2),R+5.5,Color("#0b2028b2"),true,-1.,true)
    draw_circle(C,R+3.5,S.LACQUER,true,-1.,true)
    draw_colored_polygon(polygon,Color.WHITE,uv,CHART)
    for i in 16:
        var v=Vector2.RIGHT.rotated(i*TAU/16.)
        var major=i%4==0
        draw_line(C+v*(R-(5. if major else 2.2)),C+v*R,Color("#bfbd9f") if major else Color("#80958b"),1.,true)
    draw_arc(C,R+1.,0.,TAU,72,S.IVORY if is_hovered() else Color("#d9c9a7"),1.6,true)
    var direction=-game.camera.global_basis.z
    var forward=Vector2(direction.x,direction.z).normalized()
    draw_colored_polygon(PackedVector2Array([C,C+forward.rotated(-.46)*20.,C+forward.rotated(.46)*20.]),Color("#b9e9d443"))
    if hud.pin!="" and hud.pin!="survey":
        var d=(game.contact_marker(hud.pin)-centre)*(R/RANGE)
        var lead=C+d.limit_length(R-5.)
        var diamond=PackedVector2Array([lead+Vector2.UP*4.,lead+Vector2.RIGHT*4.,lead+Vector2.DOWN*4.,lead+Vector2.LEFT*4.])
        draw_colored_polygon(diamond,S.AMBER)
        draw_polyline(PackedVector2Array([diamond[0],diamond[1],diamond[2],diamond[3],diamond[0]]),S.LACQUER,1.,true)
    for i in 4:
        if i==game.active or not game.fire.alive(str(i)): continue
        var v=(game.location(str(i))-centre)*(R/RANGE)
        if v.length()<R-3.: draw_circle(C+v,2.3,Color("#a8fff0"),true,-1.,true)
    var arrow=PackedVector2Array([C+forward*6.8,C+forward.rotated(2.45)*5.,C-forward*2.,C+forward.rotated(-2.45)*5.])
    draw_colored_polygon(arrow,S.LIVE)
    draw_circle(C+Vector2.UP*R,7.,S.LACQUER,true,-1.,true)
    draw_string(S.HEAVY,Vector2(C.x-6.,C.y-R+4.),"N",HORIZONTAL_ALIGNMENT_CENTER,12,10,S.IVORY)
