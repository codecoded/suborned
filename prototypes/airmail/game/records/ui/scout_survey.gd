extends Control

const Style = preload("res://records/ui/contact_style.gd")
const SITES = {"waitress":"Café terrace", "driver":"Official pickup"}
const PULSE_REACH = 27.0

class Bearing extends Button:
    var listening = false
    func _draw():
        var centre = size * .5
        draw_circle(centre,6.,Color("#2a2728cc"))
        draw_arc(centre,6.,0.,TAU,24,Color("#f4c87a"),2.,true)
        draw_circle(centre,1.5,Color("#fff0cc"))
        if listening or is_hovered() or has_focus():
            draw_arc(centre,10.,-.9,.9,12,Color("#f4c87a"),1.5,true)
            draw_arc(centre,10.,PI-.9,PI+.9,12,Color("#f4c87a"),1.5,true)

var ui
var marks = {}
var remaining = 0.
var refresh_in = 0.
var heard = ""
var words = []
var line_index = 0
var line_left = 0.
var subtitle = Label.new()
var barred = {}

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
    subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    subtitle.add_theme_font_override("font",Style.BODY)
    subtitle.add_theme_font_size_override("font_size",17)
    subtitle.add_theme_color_override("font_color",Style.TEXT)
    subtitle.add_theme_stylebox_override("normal",Style.plate(Color("#24272df5"),Style.RULE,7))
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
    return origin.distance_squared_to(target) <= pow(g.mission.lead_range(verb,g.active),2) and g.fire.targets.clear_line(origin,target)

func pulse():
    if not scout_selected() or ui.game.orbit.modal_open(ui.game): return
    remaining = 8.
    refresh_in = 0.
    var scout = ui.game.people.nodes["0"].global_position
    for id in SITES:
        if (eligible(id,"watch") or eligible(id,"listen")) and scout.distance_squared_to(ui.game.people.nodes[id].global_position) <= PULSE_REACH*PULSE_REACH:
            ui.game.feedback("Scout picked up a nearby voice. Select the ring.")
            return
    ui.game.feedback("No new voices in reach. Try the café terrace or the official pickup.")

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
    subtitle.position = Vector2((size.x-subtitle.size.x)*.5,size.y-subtitle.size.y-92.).round()
    subtitle.show()
    line_left = clampf(1.5+subtitle.text.length()*.044,2.7,7.)

func cancel():
    heard = ""
    words = []
    subtitle.hide()

func _process(dt):
    if not ui or not ui.game.is_node_ready(): return
    var g = ui.game
    remaining = maxf(0.,remaining-dt)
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
            line_left -= dt
            if line_left <= 0.:
                line_index += 1
                if line_index < words.size(): show_line()
                else:
                    var id = heard
                    cancel()
                    if g.mission.read_lead(id,"listen",g.active):
                        g.save_game()
                        ui.redraw()
                        g.feedback(g.mission.scout_evidence[id].listen)
    # Test sight at walking cadence. Two screen positions can still follow the camera every frame.
    refresh_in -= dt
    if refresh_in <= 0.:
        refresh_in = .14
        for id in SITES:
            var local = g.mission.scout_evidence.get(id,{})
            var sees = not local.has("watch") and eligible(id,"watch")
            var hears = not local.has("listen") and eligible(id,"listen")
            var at = g.people.nodes[id].global_position+Vector3.UP*1.55
            barred[id] = not (sees or hears) or not g.fire.targets.clear_line(g.camera.global_position,at)
            marks[id].listening = remaining>0. or heard==id
            marks[id].tooltip_text = SITES[id]+(" · Listen" if local.has("watch") and hears else " · Observe")
            marks[id].queue_redraw()
    for id in SITES:
        var at = g.people.nodes[id].global_position+Vector3.UP*1.55
        var mark = marks[id]
        mark.visible = not barred.get(id,true) and heard=="" and g.camera.is_position_in_frustum(at)
        if mark.visible: mark.position = (g.camera.unproject_position(at)-mark.size*.5+Vector2(22.,-12.)).round()
