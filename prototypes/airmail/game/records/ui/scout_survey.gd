extends Control

const Style = preload("res://records/ui/contact_style.gd")
const SITES = {"waitress":"Café terrace", "driver":"Official pickup"}
const PULSE_REACH = 27.0

class Bearing extends Button:
    var listening = false
    var direction = Vector2.ZERO
    func _draw():
        var centre = size * .5
        draw_circle(centre,6.,Color("#2a2728cc"))
        draw_arc(centre,6.,0.,TAU,24,Color("#f4c87a"),2.,true)
        draw_circle(centre,1.5,Color("#fff0cc"))
        if listening or is_hovered() or has_focus():
            draw_arc(centre,10.,-.9,.9,12,Color("#f4c87a"),1.5,true)
            draw_arc(centre,10.,PI-.9,PI+.9,12,Color("#f4c87a"),1.5,true)
        if direction != Vector2.ZERO:
            var base = centre+direction*11.
            var tip = centre+direction*15.
            draw_polyline(PackedVector2Array([base+direction.orthogonal()*4.,tip,base-direction.orthogonal()*4.]),Color("#ffe2a8"),2.,true)

var ui
var marks = {}
var remaining = 0.
var refresh_in = 0.
var heard: String:
    get:
        if not ui or ui.game.all_selected: return ""
        var job = ui.game.observations.jobs.get(ui.game.active, {})
        return job.role if job.get("verb") == "listen" else ""
var subtitle = Button.new()
var can_sense = {}
var camera_sight = {}
var echoes = {}

func setup(owner_ui):
    ui = owner_ui
    ui.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    for id in SITES:
        var mark = Bearing.new()
        mark.flat = true
        mark.size = Vector2(44,44)
        mark.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        mark.accessibility_name = SITES[id]
        mark.pressed.connect(inspect.bind(id))
        mark.hide()
        add_child(mark)
        marks[id] = mark
    add_child(subtitle)
    subtitle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    subtitle.tooltip_text = "Next line"
    subtitle.accessibility_name = "Next line of the conversation"
    subtitle.pressed.connect(next_line)
    subtitle.add_theme_font_override("font",Style.BODY)
    subtitle.add_theme_font_size_override("font_size",17)
    subtitle.add_theme_color_override("font_color",Style.TEXT)
    var plate = Style.plate(Color("#24272df5"),Style.RULE,7)
    for state in ["normal","hover","pressed"]: subtitle.add_theme_stylebox_override(state,plate)
    subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    subtitle.hide()

func scout_selected():
    return ui.game.active == 0 and not ui.game.all_selected and ui.game.fire.alive("0")

func eligible(id, verb):
    var g = ui.game
    return not g.all_selected and g.observations.can_observe(g.active, id, verb)

func pulse():
    if not scout_selected() or ui.game.orbit.modal_open(ui.game): return
    var g = ui.game
    var origin = g.people.nodes["0"].global_position
    echoes.clear()
    refresh_in = 0.
    var filed = 0
    for id in g.mission.DATA.data.scout_reads:
        var at = g.people.nodes[id].global_position
        if origin.distance_squared_to(at) > PULSE_REACH * PULSE_REACH: continue
        if not g.observations.in_reach(0, id, "watch"): continue
        if not g.mission.has_file(id): filed += 1
        g.mission.record_sighting(id, at)
        if id in SITES and g.people.listening_partner(id) != null and (eligible(id,"watch") or eligible(id,"listen")):
            echoes[id] = true
    remaining = 0. if echoes.is_empty() else 8.
    g.save_game()
    ui.redraw()
    var report = "No new voices in reach. Try the café terrace or the official pickup."
    if not echoes.is_empty(): report = "Voices nearby. Select the gold ring."
    elif filed > 0: report = "New face in the journal."
    if not g.mission.velvet.spotted:
        for id in g.fire.targets.POSTS:
            if g.fire.crew.hostile(id) and g.fire.alive(id) and g.observations.in_reach(0,id,"watch"):
                if g.mission.velvet.spot(g.mission):
                    report+=" Velvet Set sighting filed under Leads."
                    g.ui.redraw()
                    g.save_game()
                break
    var camera = g.world.streets.visible_camera_at(g,0)
    if camera != "": report = camera + " can see me. " + report
    g.feedback(report)

func follow_sound(id):
    if not scout_selected() or id not in SITES: return
    if eligible(id,"listen"):
        begin(id,"listen")
        return
    var g = ui.game
    var partner = g.people.listening_partner(id)
    if partner == null:
        g.feedback("The conversation has broken up. Check back or follow the other lead.")
        return
    var target = (g.location(id) + Vector2(partner.x,partner.z)) * .5
    var direction = target.direction_to(g.location("0"))
    if direction.is_zero_approx(): direction = Vector2.RIGHT
    var speaker = g.people.nodes[id].global_position + Vector3.UP * 1.45
    for turn in [0.,.25,-.25,.5,-.5,.75,-.75,1.]:
        var pad = target + direction.rotated(turn * PI) * 2.5
        var ear = g.people.place(pad) + Vector3.UP * 1.55
        if g.nav.clear(pad) and g.fire.targets.clear_line(ear,speaker) and g.fire.targets.clear_line(ear,partner+Vector3.UP*1.45) and g.move_to(pad):
            g.follow = true
            g.feedback("Listen when the voices come into reach.")
            return
    g.feedback("Try the other side to get within earshot.")

func inspect(id):
    var g = ui.game
    var local = g.mission.scout_evidence.get(id,{})
    if not local.has("watch") and eligible(id,"watch"):
        begin(id,"watch")
    elif eligible(id,"listen"):
        begin(id,"listen")
    else:
        g.feedback("Move closer to "+SITES[id].to_lower()+".")

func begin(id,verb):
    if not ui.game.all_selected and ui.game.observations.begin(ui.game.active, id, verb):
        sync_caption()

func sync_caption():
    if not ui: return
    if heard == "" or ui.game.orbit.modal_open(ui.game):
        subtitle.hide()
        return
    var job = ui.game.observations.jobs[ui.game.active]
    var line = job.lines[job.index]
    var width = minf(460., size.x - 24.)
    if subtitle.text != line or subtitle.size.x != width:
        subtitle.size.x = width
        subtitle.text = line
        subtitle.size.y = subtitle.get_minimum_size().y
    place_subtitle()
    subtitle.show()

func place_subtitle():
    var g = ui.game
    var at = g.camera.unproject_position(g.people.nodes[heard].global_position+Vector3.UP*1.4)
    var lower = Vector2((size.x-subtitle.size.x)*.5,size.y-subtitle.size.y-92.)
    # Keep the listeners' faces and the space between them clear as the player orbits.
    var covers_people = Rect2(lower,subtitle.size).grow(52.).has_point(at)
    subtitle.position = Vector2(lower.x,62. if covers_people else lower.y).round()

func next_line():
    if heard != "":
        ui.game.observations.next_line(ui.game.active)
        sync_caption()

func place_mark(id):
    var g = ui.game
    var mark = marks[id]
    var head = g.people.nodes[id].global_position+Vector3.UP*1.55
    var direct = camera_sight.get(id,false) and g.camera.is_position_in_frustum(head)
    mark.visible = can_sense.get(id,false) and heard=="" and (direct or (scout_selected() and echoes.has(id)))
    if not mark.visible: return
    var point = g.camera.unproject_position(head)+Vector2(22.,-12.)
    mark.direction = Vector2.ZERO
    if not direct:
        # The sound comes from this direction. Keep its cue by the Scout when the camera cannot see the pair.
        var origin = g.people.nodes["0"].global_position+Vector3.UP
        var delta = head-origin
        var basis = g.camera.global_basis
        mark.direction = Vector2(delta.dot(basis.x),-delta.dot(basis.y)).normalized()
        var anchor = g.camera.unproject_position(origin) if g.camera.is_position_in_frustum(origin) else size*.5
        point = (anchor+mark.direction*52.).clamp(Vector2(60,58),size-Vector2(60,85))
    mark.position = (point-mark.size*.5).round()

func _process(dt):
    if not ui or not ui.game.is_node_ready(): return
    var g = ui.game
    remaining = maxf(0.,remaining-dt)
    if remaining == 0. and not echoes.is_empty():
        echoes.clear()
        ui.hud.redraw()
    if g.all_selected or not g.fire.alive(str(g.active)) or g.orbit.modal_open(g):
        subtitle.hide()
        if visible: hide()
        return
    if not visible:
        show()
        refresh_in = 0.
    sync_caption()
    # Test sight at walking cadence. Two screen positions can still follow the camera every frame.
    refresh_in -= dt
    if refresh_in <= 0.:
        refresh_in = .14
        for id in SITES:
            var local = g.mission.scout_evidence.get(id,{})
            var sees = not local.has("watch") and eligible(id,"watch")
            var hears = not local.has("listen") and eligible(id,"listen")
            var at = g.people.nodes[id].global_position+Vector3.UP*1.55
            can_sense[id] = sees or hears
            camera_sight[id] = can_sense[id] and g.fire.targets.clear_line(g.camera.global_position,at)
            marks[id].listening = (scout_selected() and echoes.has(id)) or heard==id
            marks[id].tooltip_text = SITES[id]+(" · Listen" if local.has("watch") and hears else " · Observe")
            marks[id].queue_redraw()
    for id in SITES: place_mark(id)
