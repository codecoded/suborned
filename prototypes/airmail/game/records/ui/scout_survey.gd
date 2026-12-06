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
var heard = ""
var words = []
var line_index = 0
var line_left = 0.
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
    if id not in SITES or g.all_selected or not g.fire.alive(str(g.active)) or not g.fire.alive(id): return false
    if not g.mission.can_read_lead(id,verb,g.active): return false
    var origin = g.people.nodes[str(g.active)].global_position + Vector3.UP*1.55
    var target = g.people.nodes[id].global_position + Vector3.UP*1.45
    var reach_sq = pow(g.mission.lead_range(verb,g.active),2)
    if origin.distance_squared_to(target) > reach_sq or not g.fire.targets.clear_line(origin,target): return false
    if verb != "listen": return true
    var partner = g.people.listening_partner(id)
    if partner == null: return false
    var other_voice = partner + Vector3.UP * 1.45
    return origin.distance_squared_to(other_voice) <= reach_sq and g.fire.targets.clear_line(origin,other_voice)

func pulse():
    if not scout_selected() or ui.game.orbit.modal_open(ui.game): return
    echoes.clear()
    refresh_in = 0.
    var scout = ui.game.people.nodes["0"].global_position
    for id in SITES:
        if ui.game.people.listening_partner(id) == null: continue
        if scout.distance_squared_to(ui.game.people.nodes[id].global_position) <= PULSE_REACH*PULSE_REACH and (eligible(id,"watch") or eligible(id,"listen")):
            echoes[id] = true
    remaining = 0. if echoes.is_empty() else 8.
    ui.hud.redraw()
    ui.game.feedback("No new voices in reach. Try the café terrace or the official pickup." if echoes.is_empty() else "Scout picked up nearby voices. Select the gold ring.")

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
        g.feedback("Move the Scout within earshot of "+SITES[id].to_lower()+".")

func begin(id,verb):
    if not eligible(id,verb): return
    var g = ui.game
    if verb == "watch":
        if g.mission.read_lead(id,verb,g.active):
            g.save_game()
            ui.redraw()
            g.feedback(g.mission.scout_evidence[id][verb])
        return
    if heard == id: return
    cancel()
    words = g.mission.lead_lines(id)
    if words.is_empty(): return
    heard = id
    line_index = 0
    show_line()

func show_line():
    subtitle.size.x = minf(460.,size.x-24.)
    subtitle.text = words[line_index]
    subtitle.size.y = subtitle.get_minimum_size().y
    place_subtitle()
    subtitle.show()
    line_left = clampf(1.5+subtitle.text.length()*.044,2.7,7.)

func place_subtitle():
    var g = ui.game
    var at = g.camera.unproject_position(g.people.nodes[heard].global_position+Vector3.UP*1.4)
    var lower = Vector2((size.x-subtitle.size.x)*.5,size.y-subtitle.size.y-92.)
    # Keep the listeners' faces and the space between them clear as the player orbits.
    var covers_people = Rect2(lower,subtitle.size).grow(52.).has_point(at)
    subtitle.position = Vector2(lower.x,62. if covers_people else lower.y).round()

func cancel():
    heard = ""
    words = []
    subtitle.hide()

func next_line():
    if heard == "": return
    if not eligible(heard,"listen"):
        cancel()
        ui.game.feedback("The voices are out of earshot.")
        return
    line_index += 1
    if line_index < words.size():
        show_line()
        return
    var id = heard
    cancel()
    if ui.game.mission.read_lead(id,"listen",ui.game.active):
        ui.game.save_game()
        ui.redraw()
        ui.game.feedback(ui.game.mission.scout_evidence[id].listen)

func place_mark(id):
    var g = ui.game
    var mark = marks[id]
    var head = g.people.nodes[id].global_position+Vector3.UP*1.55
    var direct = camera_sight.get(id,false) and g.camera.is_position_in_frustum(head)
    mark.visible = can_sense.get(id,false) and heard=="" and (direct or echoes.has(id))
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
    if not scout_selected() or g.orbit.modal_open(g):
        if heard != "": cancel()
        if visible: hide()
        return
    if not visible:
        show()
        refresh_in = 0.
    if heard != "":
        if not eligible(heard,"listen"):
            cancel()
            g.feedback("The voices are out of earshot.")
        else:
            place_subtitle()
            line_left -= dt
            if line_left <= 0.: next_line()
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
            marks[id].listening = echoes.has(id) or heard==id
            marks[id].tooltip_text = SITES[id]+(" · Listen" if local.has("watch") and hears else " · Observe")
            marks[id].queue_redraw()
    for id in SITES: place_mark(id)
