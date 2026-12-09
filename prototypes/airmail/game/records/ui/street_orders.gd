extends Control

const S = preload("res://records/ui/field_style.gd")
const DIALOGUE = preload("res://records/ui/ask.png")
const EYE = preload("res://records/ui/eye_open.png")
const ICONS = {"talk":DIALOGUE, "listen":DIALOGUE, "request":DIALOGUE, "file":preload("res://records/ui/papers.png"),
    "look":EYE, "watch":EYE, "enter":preload("res://records/ui/enter.png"),
    "fire":preload("res://records/ui/fire.png")}
var ui
var target = ""
var pointer = Vector2.ZERO
var actions = []
var chips = []
var panel = PanelContainer.new()
var options = HBoxContainer.new()
var subject: Label
var doer: Label

func build(owner_ui):
    ui = owner_ui
    ui.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(panel)
    panel.add_theme_stylebox_override("panel",S.plate(S.SHELL,S.AMBER,7,2))
    var rows = VBoxContainer.new()
    panel.add_child(rows)
    var header = HBoxContainer.new()
    rows.add_child(header)
    subject = S.type_line(header,"",16,S.IVORY,S.HEAVY)
    header.add_spacer(false)
    doer = S.type_line(header,"",12,S.AMBER,S.HEAVY)
    rows.add_child(options)
    options.add_theme_constant_override("separation",3)
    resized.connect(arrange)
    hide()

func title_for(id):
    var g = ui.game
    if id in g.L.Rooms.TITLES: return g.L.Rooms.TITLES[id]
    if id in g.L.CAST: return ui.journal.file_name(id)
    return g.fire.targets.name_for(g, id)

func primary(id):
    var g = ui.game
    if id in g.fire.targets.POSTS: return ["fire","Fire"] if g.mission.velvet.phase=="fight" else ["talk","Speak"]
    if g.fire.targets.camera_id(id): return ["fire", "Fire"]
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
    ui.clean(options)
    chips.clear()
    target = id
    pointer = at
    actions = [primary(id), ["look","Look"]]
    if id in g.fire.targets.POSTS and actions[0][0]!="fire": actions.append(["fire","Fire"])
    for verb in ["watch","listen"]:
        var scout_watch = g.all_selected and id in g.fire.targets.POSTS and verb=="watch" and g.observations.can_observe(0,id,verb)
        if scout_watch or ui.survey.eligible(id,verb): actions.append([verb,verb.capitalize()])
    if g.mission.has_file(id): actions.append(["file","File"])
    if g.mission.crossing.can_send(g,id): actions.append(["request","Favour"])
    var first = actions[0][0]
    var actor = "Tech" if first=="operate" else g.L.CREW[g.active]
    if g.all_selected and first in ["enter","fire"]: actor = "Cell"
    doer.text = actor.to_upper() + ("  ·  "+g.fire.report_cost() if first=="fire" else "")
    subject.text = title_for(id)
    for i in actions.size():
        var pair = actions[i]
        var icon = ICONS.get(pair[0],ICONS.enter)
        var b = S.field_button(options,"%d  %s" % [i+1,pair[1]],icon,activate.bind(i))
        if i==0: b.add_theme_stylebox_override("normal",S.instrument(true))
        if pair[0]=="operate": b.disabled = not g.fire.alive("2")
        if pair[0]=="fire":
            b.disabled = not g.fire.available(id)
            b.tooltip_text = g.fire.report_cost()
        chips.append(b)
    g.hover.hide()
    ui.hud.notice.hide()
    show()
    arrange()
    arrange.call_deferred()

func arrange():
    if not visible or chips.is_empty(): return
    panel.reset_size()
    var dimensions = panel.get_combined_minimum_size()
    var origin = pointer + Vector2(14,-dimensions.y-10)
    if origin.x+dimensions.x>size.x-8: origin.x = pointer.x-14.-dimensions.x
    if origin.y<8: origin.y = pointer.y+12.
    panel.position = origin.clamp(Vector2(8,8),(size-dimensions-Vector2(8,8)).max(Vector2(8,8))).round()
    queue_redraw()

func _draw():
    if visible: draw_arc(pointer,6.,0.,TAU,18,S.AMBER,2.,true)

func activate(index):
    if visible and index>=0 and index<chips.size() and not chips[index].disabled: choose(actions[index][0])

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
        "watch","listen":
            if g.all_selected and id in g.fire.targets.POSTS: g.select(0,false)
            ui.survey.begin(id,verb)
        "file": ui.journal.read_file(id)
        "request": ui.journal.compose(id)
        "fire":
            if g.fire.available(id): g.fire.issue(id)
        "operate":
            if g.fire.alive("2"):
                if g.active != 2: g.select(2, false)
                ui.go_to(id)
        _: ui.go_to(id)
