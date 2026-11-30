extends RefCounted

const TURN_RATE = deg_to_rad(78.)
const DRAG_SLOP = 4.
var button = 0
var rotating = false
var dragged = false
var origin = Vector2.ZERO
var speed = 0.
var indoor = 0.
var survey_bias = 18.

func reset():
    button = 0
    dragged = false
    rotating = false
    speed = 0.

func turn(g, dt, direction):
    # Integrate the exponential response, so short presses and release coasting
    # travel the same distance at 30, 60 and 120 Hz.
    var target = direction * TURN_RATE
    var decay = exp(-15. * dt)
    g.yaw = wrapf(g.yaw + target * dt + (speed-target) * (1.-decay)/15., -PI, PI)
    speed = target + (speed-target) * decay

func pan(g, delta):
    var metres = g.dist * .0014
    g.focus -= Vector2(delta.x,delta.y/maxf(.30,sin(g.pitch))).rotated(-g.yaw)*metres
    g.follow = false

func motion(g,e):
    if button==0: return
    if not dragged:
        if origin.distance_to(e.position)<DRAG_SLOP: return
        dragged=true
        apply_drag(g,e.position-origin)
    else: apply_drag(g,e.relative)

func apply_drag(g,delta):
    if rotating:
        g.yaw=wrapf(g.yaw-deg_to_rad(delta.x*.32),-PI,PI)
        g.pitch=clampf(g.pitch+deg_to_rad(delta.y*.21),deg_to_rad(12.),deg_to_rad(58.))
        speed=0.
    else: pan(g,delta)

func press(e):
    button=e.button_index
    origin=e.position
    rotating=button==MOUSE_BUTTON_RIGHT or (button==MOUSE_BUTTON_LEFT and (e.alt_pressed or e.ctrl_pressed))
    dragged=false

func release(g,e):
    if button!=e.button_index: return
    var click=button==MOUSE_BUTTON_LEFT and not rotating and not dragged and origin.distance_to(e.position)<DRAG_SLOP
    button=0
    dragged=false
    if click and g.get_viewport().gui_get_hovered_control()==null: g.click_street(e.position)

func update(g,dt):
    var modal=g.ui.root.is_inside_tree() and (g.ui.dialogue.visible or g.ui.journal.visible)
    var usable=not modal and not g.running_test and g.get_window().has_focus()
    var direction=0
    if usable: direction=int(Input.is_physical_key_pressed(KEY_E))-int(Input.is_physical_key_pressed(KEY_Q))
    turn(g,dt,direction)
    if usable:
        var arrow=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
        if arrow.length_squared()>.01:
            g.follow=false
            g.focus+=arrow.rotated(-g.yaw)*dt*g.dist*.52
    var active_node=g.people.nodes[str(g.active)]
    var subject=active_node.position
    if g.all_selected:
        subject=Vector3.ZERO
        for i in 4: subject+=g.people.nodes[str(i)].position*.25
    if g.follow:
        g.focus=g.focus.lerp(Vector2(subject.x,subject.z),1.-exp(-dt*5.))
        g.camera_height=lerpf(g.camera_height,subject.y,1.-exp(-dt*5.))
    var limits=g.L.HARBOUR.data.surveyBounds
    g.focus=g.focus.clamp(Vector2(limits[0],limits[1]),Vector2(limits[2],limits[3]))
    var at=g.location(str(g.active))
    var grounded=g.people.on_ground(str(g.active))
    var room=g.nav.rooms.at_room(at) if grounded else ""
    var entering=room!="" and (g.follow or g.focus.distance_to(at)<4.)
    indoor=lerpf(indoor,float(entering),1.-exp(-dt*6.5))
    var aim=Vector3(g.focus.x,lerpf(1.12+g.camera_height,1.07,indoor),g.focus.y)
    var elevation=lerpf(g.pitch,maxf(g.pitch,deg_to_rad(38.)),indoor)
    var radius=lerpf(g.dist,clampf(g.dist*.59,7.,17.),indoor)
    g.camera.position=aim+Vector3(sin(g.yaw)*cos(elevation),sin(elevation),cos(g.yaw)*cos(elevation))*radius
    g.camera.look_at(aim)
    var lift=minf(18. if g.follow else survey_bias,rad_to_deg(elevation)*.82)
    g.camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(lerpf(lift,1.,indoor)))
    g.nav.rooms.draw_for(room if entering else "")
    g.world.reading_room.visible=room=="records_door" and entering
    g.world.reading_wicket.visible=not g.nav.reading_open
    g.world.heritage.room_view(g.world.reading_room.visible,aim)
