extends Panel

const S = preload("res://records/ui/contact_style.gd")
const DARK = Color("#191b1c")
const BEZEL = Color("#8e8068")
const LIGHT = Color("#ffe5ab")
const INSTRUMENT = preload("res://records/ui/drone_phosphor.gdshader")
var drone
var picture = TextureRect.new()
var glass = Control.new()
var head = HBoxContainer.new()
var foot = VBoxContainer.new()
var channel: Label
var distance_read: Label
var message: Label
var warning: Label
var guide: Label
var enlarge: Button
var up: Button
var down: Button
var dragging = false
var drag_length = 0.
var owns_mouse = false
var drive_finger = -1
var look_finger = -1
var stick = Vector2.ZERO
var stick_origin = Vector2.ZERO
var look_position = Vector2.ZERO
var bar_height = 34.

func setup(pilot):
    drone = pilot
    if DisplayServer.is_touchscreen_available(): bar_height = 56.
    mouse_filter = Control.MOUSE_FILTER_STOP
    add_theme_stylebox_override("panel",S.plate(DARK,BEZEL,0,7))
    add_child(picture)
    picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    picture.stretch_mode = TextureRect.STRETCH_SCALE
    picture.mouse_filter = Control.MOUSE_FILTER_STOP
    picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    var phosphor = ShaderMaterial.new()
    phosphor.shader = INSTRUMENT
    picture.material = phosphor
    picture.gui_input.connect(pointer)
    picture.add_child(glass)
    glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
    glass.draw.connect(draw_optics)

    add_child(head)
    head.add_theme_constant_override("separation",7)
    channel = S.type_line(head,"SCOUT OPTICS",16,LIGHT,S.HEAVY)
    channel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    distance_read = S.type_line(head,"",15,S.TEXT,S.HEAVY)
    enlarge = control(head,"Enlarge",drone.toggle_size)
    enlarge.tooltip_text = "Change the size of the drone picture  [F]"
    control(head,"Recall",drone.recall).tooltip_text = "Return the drone to the Scout  [V]"

    add_child(foot)
    foot.add_theme_constant_override("separation",0)
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation",4)
    foot.add_child(row)
    message = S.type_line(row,"",16,S.TEXT,S.HEAVY)
    message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    up = control(row,"Rise",drone.take_controls)
    down = control(row,"Dive",drone.take_controls)
    control(row,"Pulse",drone.pulse).tooltip_text = "Pulse for a person of interest  [R]"
    guide = S.type_line(foot,"",14,S.MUTED)
    guide.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    warning = S.type_line(glass,"",14,LIGHT,S.HEAVY)
    warning.add_theme_stylebox_override("normal",S.plate(Color("#181918dc"),Color("#181918dc"),3,2))
    warning.position = Vector2(7,6)
    warning.hide()

func control(parent, title, callback):
    var b = S.button(parent,title,callback,true)
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(66. if bar_height>34. else 43.,bar_height)
    return b

func layout(extent: Vector2):
    if not is_inside_tree() or not is_instance_valid(enlarge): return
    var extra = bar_height - 34.
    var w = minf(extent.x-20.,clampf(extent.x*.38,380.,500.))
    w = minf(w,maxf(240.,(extent.y-150.-2.*extra)*16./9.))
    var video = Vector2(w-8.,roundf((w-8.)*9./16.))
    if drone.expanded:
        position = Vector2.ZERO
        size = extent
        var usable = Vector2(extent.x-8.,maxf(64.,extent.y-99.-2.*extra))
        var factor = minf(usable.x/16.,usable.y/9.)
        video = (Vector2(16.,9.)*factor).floor()
        picture.position = Vector2((extent.x-video.x)*.5,40.+extra+(usable.y-video.y)*.5).floor()
    else:
        size = Vector2(w,video.y+103.+2.*extra)
        position = Vector2(roundf(extent.x-w-14.),minf(61.,maxf(4.,extent.y-size.y-8.)))
        picture.position = Vector2(4,42.+extra)
    picture.size = video
    head.position = Vector2(10,4)
    head.size = Vector2(size.x-20.,bar_height)
    foot.position = Vector2(10,size.y-58.-extra)
    foot.size = Vector2(size.x-20.,51.+extra)
    enlarge.text = "Inset" if drone.expanded else "Enlarge"
    guide_text()
    glass.queue_redraw()

func guide_text():
    if not drone.piloting:
        var action = "Tap" if DisplayServer.is_touchscreen_available() else "Click"
        guide.text = "Hovering  ·  %s the picture to pilot" % action
    elif DisplayServer.is_touchscreen_available():
        guide.text = "Drag left to fly  ·  Drag right to look"
    elif owns_mouse:
        guide.text = "WASD fly   ·   Mouse look   ·   Click pulse   ·   V recall"
    else:
        guide.text = "WASD fly   ·   Drag to look   ·   Q/E height   ·   R pulse"

func readout(metres: float):
    if owns_mouse and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
        owns_mouse=false
        guide_text()
    distance_read.text = "%d / %d m" % [roundi(metres),int(drone.LINK)]
    var at_limit = metres>=drone.LINK-.4
    warning.text = "Link limit  ·  Move the Scout closer" if at_limit else drone.body_warning+" can see the Scout"
    warning.visible = at_limit or drone.body_warning!=""
    var result: String = drone.status
    message.text = result if result!="" else ("Piloting" if drone.piloting else "Holding position")
    message.tooltip_text = result

func lift() -> float:
    return float(up.button_pressed)-float(down.button_pressed)

func release_controls():
    if owns_mouse:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        owns_mouse = false
    dragging = false
    drive_finger = -1
    look_finger = -1
    stick = Vector2.ZERO
    drone.velocity = Vector3.ZERO
    guide_text()
    glass.queue_redraw()

func _exit_tree():
    if owns_mouse: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(e):
    if not is_visible_in_tree() or not drone.piloting: return
    if owns_mouse and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        if e is InputEventMouseMotion:
            drone.look(e.relative*.0035)
        elif e is InputEventMouseButton:
            if e.pressed and e.button_index==MOUSE_BUTTON_LEFT: drone.pulse()
            elif e.pressed and e.button_index==MOUSE_BUTTON_RIGHT: release_controls()
        else: return
        get_viewport().set_input_as_handled()
    elif not drone.expanded and (e is InputEventMouseButton or e is InputEventScreenTouch):
        if e.pressed and not get_global_rect().has_point(e.position):
            drone.to_squad()

func pointer(e):
    if not drone.flying: return
    if e is InputEventScreenTouch:
        if e.pressed:
            drone.take_controls()
            if e.position.x < picture.size.x*.5 and drive_finger==-1:
                drive_finger=e.index
                stick_origin=e.position
            elif e.position.x>=picture.size.x*.5 and look_finger==-1:
                look_finger=e.index
                look_position=e.position
        elif e.index==drive_finger:
            drive_finger=-1
            stick=Vector2.ZERO
        elif e.index==look_finger: look_finger=-1
    elif e is InputEventScreenDrag:
        if e.index==drive_finger: stick=((e.position-stick_origin)/maxf(28.,picture.size.y*.12)).limit_length()
        elif e.index==look_finger:
            drone.look((e.position-look_position)*.004)
            look_position=e.position
    elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION:
        if e.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
        if e.pressed:
            drone.take_controls()
            dragging=true
            drag_length=0.
        else:
            var capture = drone.expanded and dragging and drag_length<4. and e.button_index==MOUSE_BUTTON_LEFT
            dragging=false
            if capture:
                Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
                owns_mouse=true
                guide_text()
    elif e is InputEventMouseMotion and dragging and e.device!=InputEvent.DEVICE_ID_EMULATION:
        drag_length+=e.relative.length()
        drone.look(e.relative*.0035)
    accept_event()

func on_glass(world: Vector3) -> Vector2:
    return drone.optics.lens.unproject_position(world) * glass.size / Vector2(drone.optics.size)

func draw_optics():
    if not drone or not drone.flying: return
    var centre = glass.size*.5
    var r = 6. if not drone.expanded else 10.
    if drone.sweep>=0.: r += glass.size.y*.12*drone.sweep/drone.PULSE_DELAY
    for i in 4:
        var angle = PI*.5*i
        glass.draw_arc(centre,r,angle-.38,angle+.38,10,Color("#292624c0"),3.,true)
        glass.draw_arc(centre,r,angle-.38,angle+.38,10,LIGHT,1.3,true)
    glass.draw_circle(centre,1.2,LIGHT)
    if drive_finger>=0:
        glass.draw_arc(stick_origin,27.,0.,TAU,36,Color("#f4e8bbaa"),1.5,true)
        glass.draw_circle(stick_origin+stick*23.,5.,Color("#e7d4a7bb"))
    if not drone.mark_visible: return
    var body = drone.ui.game.people.nodes[drone.marked]
    var head_at: Vector3 = body.global_position+Vector3.UP*1.6
    var lens: Camera3D = drone.optics.lens
    if not lens.is_position_in_frustum(head_at): return
    var at = on_glass(head_at)
    var radius = clampf(glass.size.y*.026,8.,18.)
    for sx in [-1.,1.]:
        for sy in [-1.,1.]:
            var corner = at+Vector2(sx,sy)*radius
            glass.draw_polyline(PackedVector2Array([corner-Vector2(sx*radius*.45,0.),corner,corner-Vector2(0.,sy*radius*.45)]),LIGHT,2.,true)
    if drone.marked=="guard":
        var start: Vector3 = body.global_position + Vector3.UP*.12
        var end: Vector3 = start+body.global_basis.z.normalized()*1.6
        if lens.is_position_in_frustum(start) and lens.is_position_in_frustum(end):
            var p = on_glass(start)
            var q = on_glass(end)
            var dir = p.direction_to(q)
            glass.draw_line(p,q,LIGHT,2.,true)
            glass.draw_polyline(PackedVector2Array([q-dir*5.+dir.orthogonal()*3.,q,q-dir*5.-dir.orthogonal()*3.]),LIGHT,2.,true)
