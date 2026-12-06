extends Control

const S = preload("res://records/ui/contact_style.gd")
const INK = Color("#18212af2")
const EDGE = Color("#a28e6b")
const LIGHT = Color("#ffe5a9")
var drone
var link = Label.new()
var warning = Label.new()
var message = Label.new()
var guide = Label.new()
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

func setup(pilot):
    drone = pilot
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    var plate = PanelContainer.new()
    add_child(plate)
    plate.position = Vector2(18,14)
    plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
    plate.add_theme_stylebox_override("panel",S.plate(INK,EDGE,7,5))
    var head = VBoxContainer.new()
    head.mouse_filter = Control.MOUSE_FILTER_IGNORE
    head.add_theme_constant_override("separation",0)
    plate.add_child(head)
    add_line(head,link,18,S.TEXT)
    add_line(head,warning,15,LIGHT)
    var exit_key = S.button(self,"Return to cell",drone.recall)
    exit_key.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    exit_key.offset_left = -154
    exit_key.offset_right = -16
    exit_key.offset_top = 14
    exit_key.offset_bottom = 54
    exit_key.tooltip_text = "Recall the drone  [V / Esc]"
    var footer = PanelContainer.new()
    add_child(footer)
    footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    footer.offset_left = 12
    footer.offset_right = -12
    footer.offset_top = -77
    footer.offset_bottom = -12
    footer.add_theme_stylebox_override("panel",S.plate(INK,EDGE,7,5))
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    footer.add_child(row)
    var lines = VBoxContainer.new()
    lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    lines.add_theme_constant_override("separation",0)
    row.add_child(lines)
    add_line(lines,message,18,S.TEXT)
    add_line(lines,guide,15,S.MUTED)
    message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    guide.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    up = S.button(row,"Rise",func(): pass)
    down = S.button(row,"Dive",func(): pass)
    var ping = S.button(row,"Pulse",drone.pulse,true)
    for button in [up,down,ping,exit_key]:
        button.focus_mode = Control.FOCUS_NONE
        button.custom_minimum_size.y = 42
    gui_input.connect(pointer)
    resized.connect(update_guide)
    update_guide()

func add_line(parent, label, pixels, colour):
    parent.add_child(label)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_override("font",S.HEAVY)
    label.add_theme_font_size_override("font_size",pixels)
    label.add_theme_color_override("font_color",colour)

func update_guide():
    if DisplayServer.is_touchscreen_available():
        guide.text = "Drag left to fly  ·  Drag right to look"
    elif owns_mouse:
        guide.text = "WASD fly  ·  Mouse look  ·  Q/E down/up  ·  Click to pulse  ·  V return"
    else:
        guide.text = "WASD fly  ·  Drag to look or click for mouse look  ·  Q/E down/up  ·  R pulse"

func readout(metres: float):
    if owns_mouse and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
        owns_mouse=false
        update_guide()
    link.text = "SCOUT DRONE    %d / %d m" % [roundi(metres),int(drone.LINK)]
    var at_limit = metres>=drone.LINK-.4
    warning.text = "Link limit  ·  Move the Scout closer" if at_limit else drone.body_warning+" can see the Scout"
    warning.visible = at_limit or drone.body_warning!=""
    message.text = drone.status

func lift() -> float:
    return float(up.button_pressed)-float(down.button_pressed)

func release_controls():
    if owns_mouse:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        owns_mouse = false
        update_guide()
    dragging = false
    drive_finger = -1
    look_finger = -1
    stick = Vector2.ZERO
    drone.velocity = Vector3.ZERO
    queue_redraw()

func _exit_tree():
    if owns_mouse: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(e):
    if not owns_mouse or not drone.flying or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: return
    if e is InputEventMouseMotion:
        drone.look(e.relative*.0035)
    elif e is InputEventMouseButton:
        if e.pressed and e.button_index==MOUSE_BUTTON_LEFT: drone.pulse()
        elif e.pressed and e.button_index==MOUSE_BUTTON_RIGHT: release_controls()
    else: return
    get_viewport().set_input_as_handled()

func pointer(e):
    if not drone.flying: return
    if e is InputEventScreenTouch:
        if e.pressed:
            if e.position.x < size.x*.5 and drive_finger==-1:
                drive_finger=e.index
                stick_origin=e.position
            elif e.position.x>=size.x*.5 and look_finger==-1:
                look_finger=e.index
                look_position=e.position
        elif e.index==drive_finger:
            drive_finger=-1
            stick=Vector2.ZERO
        elif e.index==look_finger: look_finger=-1
    elif e is InputEventScreenDrag:
        if e.index==drive_finger: stick=((e.position-stick_origin)/54.).limit_length()
        elif e.index==look_finger:
            drone.look((e.position-look_position)*.004)
            look_position=e.position
    elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION:
        if e.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
        if e.pressed:
            dragging=true
            drag_length=0.
        else:
            var capture = dragging and drag_length<4. and e.button_index==MOUSE_BUTTON_LEFT
            dragging=false
            if capture:
                Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
                owns_mouse=true
                update_guide()
    elif e is InputEventMouseMotion and dragging and e.device!=InputEvent.DEVICE_ID_EMULATION:
        drag_length+=e.relative.length()
        drone.look(e.relative*.0035)
    accept_event()

func _draw():
    if not drone or not drone.flying: return
    var centre = size*.5
    var r = 10.
    if drone.sweep>=0.: r += 62.*drone.sweep/drone.PULSE_DELAY
    for i in 4:
        var angle=PI*.5*i
        draw_arc(centre,r,angle-.32,angle+.32,10,Color("#2b2b30b0"),4.,true)
        draw_arc(centre,r,angle-.32,angle+.32,10,LIGHT,1.5,true)
    draw_circle(centre,1.4,LIGHT)
    if drive_finger>=0:
        draw_arc(stick_origin,46.,0.,TAU,48,Color("#f4e8bbaa"),1.5,true)
        draw_circle(stick_origin+stick*40.,9.,Color("#e7d4a7bb"))
    if not drone.mark_visible: return
    var g = drone.ui.game
    var body = g.people.nodes[drone.marked]
    var head: Vector3 = body.global_position+Vector3.UP*1.6
    if not g.camera.is_position_in_frustum(head): return
    var at: Vector2 = g.camera.unproject_position(head)
    for sx in [-1.,1.]:
        for sy in [-1.,1.]:
            var corner = at+Vector2(sx*17.,sy*18.)
            draw_polyline(PackedVector2Array([corner-Vector2(sx*7.,0.),corner,corner-Vector2(0.,sy*7.)]),LIGHT,2.,true)
    if drone.marked=="guard":
        var start: Vector3 = body.global_position + Vector3.UP*.12
        var end: Vector3 = start+body.global_basis.z.normalized()*1.6
        if g.camera.is_position_in_frustum(start) and g.camera.is_position_in_frustum(end):
            var p: Vector2 = g.camera.unproject_position(start)
            var q: Vector2 = g.camera.unproject_position(end)
            var dir = p.direction_to(q)
            draw_line(p,q,LIGHT,2.,true)
            draw_polyline(PackedVector2Array([q-dir*6.+dir.orthogonal()*4.,q,q-dir*6.-dir.orthogonal()*4.]),LIGHT,2.,true)
