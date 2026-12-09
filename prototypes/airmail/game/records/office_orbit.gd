extends RefCounted

const Records = preload("res://records/records_plan.gd")
const TURN_RATE = deg_to_rad(78.)
const DRAG_SLOP = 4.
const SCROLL_GAIN = 1. / 36.
const PINCH_GAIN = .5
const MIN_DISTANCE = 11.
const MAX_DISTANCE = 85.
var button = 0
var rotating = false
var dragged = false
var origin = Vector2.ZERO
var pressed_at=0
var target=""
var secondary=false
var speed = 0.
var indoor = 0.
var survey_room = ""
var survey_bias = 18.
var survey_sky_tilt = 0.
var survey_min_distance = MIN_DISTANCE
var records_survey_pitch = 26.

func reset():
    button = 0
    target=""
    dragged = false
    rotating = false
    speed = 0.

func restore_view(g,view):
    g.yaw=view[0]
    g.dist=view[1]
    g.focus=Vector2(view[2],view[3])
    g.follow=view[4]
    g.pitch=clampf(view[5],deg_to_rad(12.),deg_to_rad(58.)) if view.size()>5 else deg_to_rad(22.05)
    survey_bias=float(view[6]) if view.size()>6 else 18.
    g.camera_height=float(view[7]) if view.size()>7 else 0.
    reset()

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

func modal_open(g):
    return g.ui.root.is_inside_tree() and (g.ui.drone.piloting or g.ui.dialogue.visible or g.ui.journal.visible or g.ui.rail_map.visible or g.ui.orders.visible)

func zoom(g, log_change):
    if log_change == 0. or not is_finite(log_change) or modal_open(g): return
    # Add travel in log space so splitting a gesture across events preserves its distance.
    var nearest=MIN_DISTANCE if g.follow else survey_min_distance
    g.dist = exp(clampf(log(g.dist) + log_change, log(nearest), log(MAX_DISTANCE)))

func scroll(g, amount):
    zoom(g, amount * SCROLL_GAIN)

func pinch(g, scale):
    if scale > 0. and is_finite(scale): zoom(g, -log(scale) * PINCH_GAIN)

func pan_strength(action, key, letters):
    return maxf(Input.get_action_strength(action), float(letters and Input.is_physical_key_pressed(key)))

func keyboard_pan():
    var letters = not (Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_ALT))
    var right = pan_strength("ui_right", KEY_D, letters) - pan_strength("ui_left", KEY_A, letters)
    var down = pan_strength("ui_down", KEY_S, letters) - pan_strength("ui_up", KEY_W, letters)
    return Vector2(right, down).limit_length()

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

func press(e,g=null):
    button=e.button_index
    origin=e.position
    pressed_at=Time.get_ticks_msec()
    secondary=button==MOUSE_BUTTON_RIGHT or (button==MOUSE_BUTTON_LEFT and e.ctrl_pressed)
    target=""
    if g and button!=MOUSE_BUTTON_MIDDLE and not e.alt_pressed and not modal_open(g):
        var picked=g.pick(origin,true)
        target=g.fire.targets.at_pointer(g,origin,picked)
        if target=="": target=picked
    rotating=button==MOUSE_BUTTON_RIGHT or (button==MOUSE_BUTTON_LEFT and (e.alt_pressed or e.ctrl_pressed))
    dragged=false

func release(g,e):
    if button!=e.button_index: return
    var steady=not dragged and origin.distance_to(e.position)<DRAG_SLOP
    var primary=button==MOUSE_BUTTON_LEFT and not rotating
    var at=target
    var elapsed=(Time.get_ticks_msec()-pressed_at)*.001
    target=""
    button=0
    dragged=false
    if not steady or modal_open(g): return
    # A browser can still report the control from the last mouse motion.
    var hovered = g.get_viewport().gui_get_hovered_control()
    if hovered and hovered.is_visible_in_tree() and hovered.get_global_rect().has_point(e.position): return
    if primary and e.shift_pressed and g.people.lives.observe(g,e.position): return
    if at!="" and not at.is_valid_int() and (primary or secondary):
        if secondary and g.fire.available(at):
            var required = g.fire.CIVILIAN_HOLD if g.fire.civilian(at) else g.fire.HOLD
            var retarget = at in g.fire.targets.POSTS and g.fire.selected().any(func(id): return g.fire.fighters[id].order!="")
            if elapsed>=required or retarget:
                if at==g.fire.targets.at_pointer(g,e.position): g.fire.issue(at)
            return
        if primary and elapsed>=g.fire.HOLD:
            var picked = g.pick(e.position,true)
            if at==picked or at==g.fire.targets.at_pointer(g,e.position,picked): g.ui.orders.open_target(at,e.position)
            return
    if primary: g.click_street(e.position)

func unhandled(g,e):
    if g.ui.rail_map.visible:
        if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_M]:
            g.ui.rail_map.hide()
        g.get_viewport().set_input_as_handled()
        return
    if g.ui.journal.visible or g.ui.orders.visible or g.ui.dialogue.visible:
        if e is InputEventKey and e.pressed and not e.echo:
            if e.keycode == KEY_J: g.ui.toggle_journal()
            elif e.keycode == KEY_ESCAPE:
                if g.ui.journal.visible: g.ui.journal.back()
                elif g.ui.orders.visible: g.ui.orders.dismiss()
                else: g.cancel_talk()
            elif g.ui.journal.visible and e.keycode >= KEY_1 and e.keycode <= KEY_4:
                g.ui.journal.browse(g.ui.journal.TABS[e.keycode-KEY_1])
            elif not g.ui.journal.visible:
                var key = int(e.keycode)
                if g.ui.orders.visible and key==KEY_ENTER: g.ui.orders.activate(0)
                elif key>=KEY_1 and key<=KEY_9:
                    if g.ui.orders.visible: g.ui.orders.activate(key-KEY_1)
                    elif g.ui.dialogue.visible: g.ui.dialogue.activate(key-KEY_1)
            g.get_viewport().set_input_as_handled()
        return
    if e is InputEventMouseButton and e.pressed:
        if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]: press(e,g)
        elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            # Mouse wheel drivers without a precision delta report zero for a notch.
            var amount = absf(e.factor) if e.factor != 0. else 1.
            scroll(g,-amount if e.button_index==MOUSE_BUTTON_WHEEL_UP else amount)
    elif e is InputEventMouseMotion: motion(g,e)
    elif e is InputEventPanGesture: scroll(g,e.delta.y)
    elif e is InputEventMagnifyGesture: pinch(g,e.factor)
    elif e is InputEventKey and e.pressed and not e.echo:
        match e.keycode:
            KEY_1,KEY_2,KEY_3,KEY_4: g.ui.select_field(e.keycode-KEY_1)
            KEY_0: g.ui.select_field(-1)
            KEY_M: g.ui.rail_map.show()
            KEY_J: g.ui.toggle_journal()
            KEY_R: g.ui.survey.pulse()
            KEY_V: g.ui.drone.launch()
            KEY_ESCAPE: g.cancel_talk(); g.ui.journal.hide()
            KEY_F: g.follow = true
            KEY_X: g.fire.action()

func update(g,dt):
    var usable=not modal_open(g) and not g.running_test and g.get_window().has_focus()
    var direction=0
    if usable: direction=int(Input.is_physical_key_pressed(KEY_E))-int(Input.is_physical_key_pressed(KEY_Q))
    turn(g,dt,direction)
    if usable:
        var movement=keyboard_pan()
        if movement.length_squared()>.01:
            g.follow=false
            g.focus+=movement.rotated(-g.yaw)*dt*g.dist*.52
    var active_node=g.people.nodes[str(g.active)]
    var subject=active_node.position
    var id=str(g.active)
    var at=g.location(id)
    var room=Records.room_for(at,g.people.layers[id],g.people.trips.get(id,{}))
    if room=="" and g.people.on_ground(id): room=g.nav.rooms.at_room(at)
    var under_one_roof=true
    if g.all_selected:
        for i in 4:
            var peer=str(i)
            if absf(g.people.nodes[peer].position.y-subject.y)>2.1 or (Records.room_for(g.location(peer),g.people.layers[peer],g.people.trips.get(peer,{}))=="records_door")!=(room=="records_door"):
                under_one_roof=false
                break
    if g.all_selected and under_one_roof:
        subject=Vector3.ZERO
        for i in 4: subject+=g.people.nodes[str(i)].position*.25
    if g.follow:
        survey_sky_tilt=0.
        if g.dist<MIN_DISTANCE:
            g.dist=lerpf(g.dist,MIN_DISTANCE,1.-exp(-dt*5.))
        g.focus=g.focus.lerp(Vector2(subject.x,subject.z),1.-exp(-dt*5.))
        g.camera_height=lerpf(g.camera_height,subject.y,1.-exp(-dt*5.))
    var limits=g.L.HARBOUR.data.surveyBounds
    g.focus=g.focus.clamp(Vector2(limits[0],limits[1]),Vector2(limits[2],limits[3]))
    var entering=room!="" and (g.follow or g.focus.distance_to(at)<4.)
    var in_survey=Records.AREA.has_point(g.focus) if survey_room=="records_door" else g.nav.rooms.at_room(g.focus)==survey_room
    if g.follow or not in_survey: survey_room=""
    if survey_room!="":
        room=survey_room
        entering=true
    indoor=lerpf(indoor,float(entering),1.-exp(-dt*6.5))
    var eye_height=1.12+g.camera_height
    var aim=Vector3(g.focus.x,lerpf(eye_height,eye_height if room=="records_door" else 1.07,indoor),g.focus.y)
    var record_pitch=records_survey_pitch if survey_room=="records_door" else 26.
    var elevation=lerpf(g.pitch,maxf(g.pitch,deg_to_rad(record_pitch if room=="records_door" else 38.)),indoor)
    var minimum_radius=minf(7.,survey_min_distance*.59) if survey_room!="" else 7.
    var radius=lerpf(g.dist,clampf(g.dist*.59,minimum_radius,17.),indoor)
    g.camera.position=aim+Vector3(sin(g.yaw)*cos(elevation),sin(elevation),cos(g.yaw)*cos(elevation))*radius
    g.camera.look_at(aim)
    var lift=minf(18. if g.follow else survey_bias,rad_to_deg(elevation)*.82)
    g.camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(lerpf(lift+survey_sky_tilt,1.,indoor)))
    g.nav.rooms.draw_for(room if entering else "")
    var in_records=room=="records_door" and entering
    g.world.records_hall.view(g,in_records,g.camera_height,g.camera.position)
    g.world.heritage.room_view(in_records,aim)
