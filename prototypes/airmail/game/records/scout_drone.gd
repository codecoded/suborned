extends Control

const LINK = 32.
const SCAN_REACH = 16.
const SPEED = 6.
const PULSE_DELAY = .7
const MARK_TIME = 5.
var ui
var flying = false
var air = preload("res://records/drone_airspace.gd").new()
var feed = preload("res://records/ui/drone_feed.gd").new()
var heading = 0.
var tilt = 0.
var velocity = Vector3.ZERO
var saved_lens: Vector3
var saved_pose: Transform3D
var sweep = -1.
var marked = ""
var mark_left = 0.
var mark_visible = false
var readout_in = 0.
var status = ""
var body_warning = ""

func setup(host):
    ui = host
    ui.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    hide()
    add_child(feed)
    feed.setup(self)
    ui.game.get_window().focus_exited.connect(feed.release_controls)

func home() -> Vector3:
    return ui.game.people.nodes["0"].global_position + Vector3.UP*1.65

func available() -> bool:
    var g = ui.game
    return (g.all_selected or g.active==0) and g.fire.alive("0")

func launch():
    var g = ui.game
    if flying or not available() or g.orbit.modal_open(g): return false
    if g.people.trips.has("0") or g.world.rail.tickets.has("0") or g.fire.fighters["0"].order!="":
        g.feedback("The Scout needs a free hand and a place to stand.")
        return false
    var origin = home()
    var start = origin+Vector3.UP*.55
    air.prepare(g,origin,LINK)
    if not air.open_flight(g,origin,start):
        g.feedback("Move the Scout into open air to launch.")
        return false
    saved_lens = Vector3(g.camera.fov,g.camera.near,g.camera.far)
    saved_pose = g.camera.transform
    heading = atan2(g.camera.basis.z.x,g.camera.basis.z.z)
    tilt = deg_to_rad(-8.)
    g.orbit.reset()
    g.observations.cancel(0)
    g.people.paths["0"] = PackedVector2Array()
    g.people.aims.erase("0")
    g.people.formation.erase("0")
    g.people.animate("0","idle")
    if g.active==0: g.pending=""
    g.hover.hide()
    g.nav.rooms.draw_for("")
    g.world.reading_room.hide()
    g.world.heritage.room_view(false,origin)
    flying = true
    velocity = Vector3.ZERO
    sweep = -1.
    marked = ""
    mark_visible = false
    mark_left = 0.
    status = "Look towards street activity and pulse."
    g.camera.fov = 69.
    g.camera.near = .12
    g.camera.position = start
    apply_look()
    show()
    refresh()
    ui.update_visibility()
    return true

func recall():
    if not flying: return
    flying = false
    feed.release_controls()
    hide()
    var g = ui.game
    g.camera.fov = saved_lens.x
    g.camera.near = saved_lens.y
    g.camera.far = saved_lens.z
    g.camera.transform = saved_pose
    g.orbit.reset()
    ui.update_visibility()
    ui.redraw()

func apply_look():
    ui.game.camera.rotation = Vector3(tilt,heading,0.)

func look(delta: Vector2):
    heading = wrapf(heading-delta.x,-PI,PI)
    tilt = clampf(tilt-delta.y,deg_to_rad(-84.),deg_to_rad(79.))
    apply_look()

func pulse():
    if not flying or sweep >= 0.: return
    sweep = 0.
    marked = ""
    mark_visible = false
    status = "Scanning…"
    refresh()

func optical_contact(id: String) -> bool:
    var g = ui.game
    var body = g.people.nodes[id]
    if not g.fire.alive(id) or not body.is_visible_in_tree(): return false
    var eye: Vector3 = g.camera.global_position
    var head: Vector3 = body.global_position + Vector3.UP*1.6
    return eye.distance_squared_to(head)<=SCAN_REACH*SCAN_REACH and g.camera.is_position_in_frustum(head) and air.clear_span(eye, head)

func finish_pulse():
    sweep = -1.
    var g = ui.game
    var best = -INF
    for id in g.mission.DATA.data.scout_reads:
        if not optical_contact(id): continue
        var head: Vector3 = g.people.nodes[id].global_position+Vector3.UP*1.6
        var alignment = -g.camera.global_basis.z.dot(g.camera.global_position.direction_to(head))
        if alignment > best:
            marked = id
            best = alignment
    if marked == "":
        status = "No contact. Try another angle."
    else:
        var fresh = not g.mission.has_file(marked)
        g.mission.record_sighting(marked,g.people.nodes[marked].global_position)
        status = ui.journal.file_name(marked)+("  ·  Added to journal" if fresh else "  ·  Sighting updated")
        mark_left = MARK_TIME
        g.sound.cue("camera_click")
        g.save_game()
    refresh()

func key_axis(positive, negative) -> float:
    return float(Input.is_physical_key_pressed(positive))-float(Input.is_physical_key_pressed(negative))

func advance(dt: float):
    var g = ui.game
    if not flying: return
    if not available() or g.people.trips.has("0") or g.world.rail.tickets.has("0"):
        recall()
        return
    var move = Vector3.ZERO
    if g.get_window().has_focus() and not g.running_test and not (Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_ALT)):
        look(Vector2(key_axis(KEY_RIGHT,KEY_LEFT),key_axis(KEY_DOWN,KEY_UP))*dt*1.7)
        move = Vector3(key_axis(KEY_D,KEY_A),key_axis(KEY_E,KEY_Q),key_axis(KEY_S,KEY_W))
    move += Vector3(feed.stick.x,feed.lift(),feed.stick.y)
    step(move, dt)
    if sweep >= 0.:
        sweep += dt
        if sweep>=PULSE_DELAY: finish_pulse()
    mark_left = maxf(0.,mark_left-dt)
    readout_in -= dt
    if readout_in<=0.: refresh()
    if sweep>=0. or mark_visible or feed.stick!=Vector2.ZERO: feed.queue_redraw()

func step(motion: Vector3, dt: float):
    var g = ui.game
    var target = motion.limit_length(1.).rotated(Vector3.UP,heading)*SPEED
    velocity = velocity.lerp(target,1.-exp(-dt*11.))
    if velocity.length_squared()<.0001:
        velocity = Vector3.ZERO
        return
    var start: Vector3 = g.camera.position
    g.camera.position = air.slide(g,start,start+velocity*dt,home(),LINK)

func refresh():
    var g = ui.game
    readout_in = .14
    mark_visible = marked!="" and mark_left>0. and optical_contact(marked)
    body_warning = g.world.streets.visible_camera_at(g,0)
    feed.readout(g.camera.global_position.distance_to(home()))
    feed.queue_redraw()

func handle_key(e):
    if not flying: return false
    if e is InputEventKey and e.pressed and not e.echo:
        match e.keycode:
            KEY_ESCAPE,KEY_V: recall()
            KEY_R: pulse()
            KEY_0,KEY_1,KEY_2,KEY_3,KEY_4:
                recall()
                ui.select_field(e.keycode-KEY_1 if e.keycode!=KEY_0 else -1)
            KEY_J:
                recall()
                ui.toggle_journal()
    return true
