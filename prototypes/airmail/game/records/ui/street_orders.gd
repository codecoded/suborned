extends Control

const S = preload("res://records/ui/field_style.gd")
const ICONS = {"talk":preload("res://records/ui/ask.png"), "file":preload("res://records/ui/papers.png"),
    "look":preload("res://records/ui/eye_open.png"), "enter":preload("res://records/ui/enter.png"),
    "fire":preload("res://records/ui/fire.png")}
var ui
var target = ""
var hub = Vector2.ZERO
var pointer = Vector2.ZERO
var actions = []
var chips = []
var subject: Label
var doer: Label

func build(owner_ui):
    ui = owner_ui
    ui.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    subject = S.type_line(self, "", 18, S.PAPER, S.title_font())
    doer = S.type_line(self, "", 12, S.BRASS)
    for line in [doer, subject]:
        line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    resized.connect(arrange)
    hide()

func title_for(id):
    var g = ui.game
    if id in g.L.Rooms.TITLES: return g.L.Rooms.TITLES[id]
    if id in g.L.CAST and id not in g.mission.met: return ui.journal.ROLES[id]
    return g.fire.targets.name_for(g, id)

func primary(id):
    var g = ui.game
    if id in g.fire.targets.POSTS or g.fire.targets.camera_id(id): return ["fire", "Fire"]
    if id in g.L.Rooms.DOORS:
        var inside = g.people.on_ground(str(g.active)) and g.nav.rooms.at_room(g.location(str(g.active))) == id
        return ["enter", "Leave" if inside else "Enter"]
    if id in g.mission.PANELS: return ["operate", "Work circuit" if g.active == 2 else "Call Tech"]
    if id in g.L.Services.SITES: return ["use", "Inspect"]
    if id == "car": return ["use", "Go to car"]
    return ["talk", "Talk"]

func open_target(id, at):
    var g = ui.game
    if id == "" or id.is_valid_int() or g.fire.wiped(): return
    if not g.fire.alive(id):
        g.feedback(title_for(id)+" is down.")
        return
    for chip in chips:
        remove_child(chip)
        chip.queue_free()
    chips.clear()
    target = id
    pointer = at
    actions = [primary(id), ["look", "Observe"]]
    if id in g.mission.met: actions.append(["file","Dossier"])
    if g.mission.crossing.can_send(g, id): actions.append(["request","Ask a favour"])
    var first = actions[0][0]
    var actor = g.L.CREW[g.active]
    if first == "operate": actor = "Tech"
    if g.all_selected and first in ["enter","fire"]: actor = "Cell"
    doer.text = actor.to_upper() + ("  ·  "+g.fire.report_cost() if first == "fire" else "")
    subject.text = title_for(id)
    for pair in actions:
        var b = S.button(self, pair[1], choose.bind(pair[0]))
        b.focus_mode = Control.FOCUS_NONE
        b.icon = ICONS.talk if pair[0] == "request" else ICONS.get(pair[0], ICONS.enter)
        b.add_theme_constant_override("icon_max_width", 18)
        b.custom_minimum_size = Vector2(106, 37)
        b.add_theme_stylebox_override("normal", S.plate(S.GREEN if chips.is_empty() else S.INK, S.BRASS if chips.is_empty() else S.PALE.darkened(.3), 6, 17))
        if pair[0] == "operate": b.disabled = not g.fire.alive("2")
        if pair[0] == "fire": b.disabled = not g.fire.available(id)
        chips.append(b)
    g.hover.hide()
    show()
    arrange()

func arrange():
    if chips.is_empty(): return
    var inset = Vector2(166, 116).min(size * .5)
    var side = -1. if pointer.x > size.x*.62 else 1.
    hub = (pointer + Vector2(120.*side,-42.)).clamp(inset, size - inset)
    var offsets = [Vector2(0,-76),Vector2(0,76)] if chips.size() == 2 else [Vector2(0,-76),Vector2(-82,57),Vector2(82,57)]
    if chips.size() == 4:
        offsets = [Vector2(-68,-62),Vector2(68,62),Vector2(-68,62),Vector2(68,-62)]
    for i in chips.size():
        var b = chips[i]
        b.size = b.get_combined_minimum_size()
        b.position = (hub + offsets[i] - b.size*.5).round()
    subject.position = hub + Vector2(-109, -4)
    subject.size = Vector2(218, 29)
    doer.position = hub + Vector2(-106, -21)
    doer.size = Vector2(212, 18)
    queue_redraw()

func _draw():
    if not visible: return
    if hub.distance_to(pointer)>12.:
        draw_line(hub, pointer, S.BRASS, 1.5, true)
        draw_arc(pointer, 5., 0., TAU, 16, S.BRASS, 1.5, true)
    draw_circle(hub, 75., Color("#102e29bb"), true, -1., true)
    draw_arc(hub, 72., 0., TAU, 80, S.BRASS, 1.25, true)
    draw_arc(hub, 66., .15, PI-.15, 40, Color("#e8cd9560"), 1., true)
    draw_arc(hub, 66., PI+.15, TAU-.15, 40, Color("#e8cd9560"), 1., true)
    draw_style_box(S.plate(Color("#152e2bf5"), S.PALE.darkened(.27), 0, 4), Rect2(hub-Vector2(110,25),Vector2(220,52)))

func dismiss():
    hide()
    target = ""

func _gui_input(event):
    if event is InputEventMouseButton and event.pressed:
        if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
            dismiss()
        accept_event()

func choose(verb):
    var id = target
    dismiss()
    commit(id, verb)

func commit(id, verb):
    var g = ui.game
    if id == "" or g.fire.wiped(): return
    if not g.fire.alive(id):
        g.feedback(title_for(id)+" is down.")
        return
    match verb:
        "look": ui.locate(id)
        "file": ui.journal.read_file(id)
        "request": ui.journal.compose(id)
        "fire":
            if g.fire.available(id): g.fire.issue(id)
        "operate":
            if g.fire.alive("2"):
                if g.active != 2: g.select(2, false)
                ui.go_to(id)
        _: ui.go_to(id)
