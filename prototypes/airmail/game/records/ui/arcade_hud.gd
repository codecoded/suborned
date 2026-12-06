extends Control

const S = preload("res://records/ui/field_style.gd")
const SWITCH = preload("res://records/ui/field_switch.gd")
const BADGE = preload("res://records/ui/operative_badge.gd")
const GROUP = preload("res://records/ui/units.png")
const MAP = preload("res://records/ui/map.png")
const EYE = preload("res://records/ui/eye_open.png")
const FILE = preload("res://records/ui/papers.png")
const AIM = preload("res://records/ui/fire.png")
const WATCH = preload("res://records/ui/p_time.png")
var ui
var squad = VBoxContainer.new()
var scope = preload("res://records/ui/street_scope.gd").new()
var face_update = 0
var instruments = HBoxContainer.new()
var objective = preload("res://records/ui/objective_plate.gd").new()
var cash: Label
var risk: Label
var status_box: HBoxContainer
var commands=HBoxContainer.new()
var all
var journal_key: Button
var scan_key
var pin = ""
var notice = Label.new()
var previous_note = ""
var toast_until = 0
var scanned = false

func build(host):
    ui = host
    previous_note = ui.game.mission.note
    host.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(objective)
    objective.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    objective.pressed.connect(show_lead)
    var top_bar = MarginContainer.new()
    add_child(top_bar)
    top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top_bar.offset_left = 108
    top_bar.offset_right = -16
    top_bar.offset_top = 14
    top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var enamel=PanelContainer.new()
    top_bar.add_child(enamel)
    enamel.size_flags_horizontal=Control.SIZE_SHRINK_END
    enamel.mouse_filter=Control.MOUSE_FILTER_IGNORE
    enamel.add_theme_stylebox_override("panel",S.enamel_box())
    enamel.add_child(instruments)
    instruments.add_theme_constant_override("separation",8)
    instruments.mouse_filter=Control.MOUSE_FILTER_IGNORE
    status_box=HBoxContainer.new()
    instruments.add_child(status_box)
    status_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
    status_box.add_theme_constant_override("separation",6)
    var watch = TextureRect.new()
    watch.texture = WATCH
    watch.custom_minimum_size = Vector2(16,16)
    watch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    watch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    watch.mouse_filter = Control.MOUSE_FILTER_IGNORE
    status_box.add_child(watch)
    status_box.add_child(ui.time)
    ui.time.add_theme_font_override("font",S.HEAVY)
    ui.time.add_theme_font_size_override("font_size",19)
    ui.time.add_theme_color_override("font_color",S.IVORY)
    cash = S.type_line(status_box,"",14,S.AMBER,S.HEAVY)
    risk = S.type_line(status_box,"",13,S.ALARM,S.HEAVY)
    journal_key = S.field_button(instruments,"Journal",FILE,ui.toggle_journal)
    journal_key.tooltip_text = "Journal  [J]"
    journal_key.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
    journal_key.custom_minimum_size.y=26
    instruments.add_child(ui.places)
    ui.places.flat = false
    ui.places.icon = MAP
    ui.places.text = "City"
    ui.places.tooltip_text = "City and transit   ·   M opens the rail map"
    ui.places.focus_mode = Control.FOCUS_NONE
    ui.places.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
    ui.places.add_theme_constant_override("icon_max_width",19)
    ui.places.add_theme_font_override("font",S.HEAVY)
    ui.places.about_to_popup.connect(ui.city_menu)
    ui.places.get_popup().id_pressed.connect(ui.city_choice)
    add_child(squad)
    squad.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    squad.position = Vector2(11,12)
    squad.add_theme_constant_override("separation",3)
    squad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for i in 4:
        var badge = BADGE.new()
        badge.setup(i,ui.L.CREW[i])
        squad.add_child(badge)
        badge.pressed.connect(ui.select_field.bind(i))
        badge.gui_input.connect(double_select.bind(i))
        ui.buttons.append(badge)
    add_child(commands)
    commands.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    commands.grow_vertical=Control.GROW_DIRECTION_BEGIN
    commands.offset_bottom=-13
    commands.add_theme_constant_override("separation",3)
    commands.mouse_filter=Control.MOUSE_FILTER_IGNORE
    all=SWITCH.new()
    all.make(commands,"Cell",GROUP,"0",ui.select_field.bind(-1))
    all.tooltip_text="Select the whole cell  [0]"
    ui.weapon_button=SWITCH.new()
    ui.weapon_button.make(commands,"Draw",AIM,"X",ui.game.fire.action)
    ui.weapon_button.tooltip_text="Draw, holster or cease fire  [X]"
    scan_key=SWITCH.new()
    scan_key.make(commands,"Scan",EYE,"",ui.toggle_scan)
    scan_key.tooltip_text="Show nearby contacts and controls   ·   hold Space"
    add_child(scope)
    scope.build(self)
    scope.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    scope.grow_vertical=Control.GROW_DIRECTION_BEGIN
    scope.offset_left=7
    scope.offset_right=113
    scope.offset_top=-112
    scope.offset_bottom=-6
    add_child(notice)
    notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    notice.add_theme_font_override("font",S.HEAVY)
    notice.add_theme_font_size_override("font_size",15)
    notice.add_theme_stylebox_override("normal",S.plate(Color("#112329ee"),Color("#465b57"),5,2))
    notice.add_theme_color_override("font_color",S.IVORY)
    notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    notice.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
    notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
    notice.offset_right=-18
    notice.offset_bottom=-77
    notice.hide()
    resized.connect(layout)
    layout()

func layout():
    if not is_instance_valid(journal_key): return
    var compact = size.x < 790
    journal_key.text = "J" if compact else "Journal"
    ui.places.text = "" if compact else "City"
    status_box.visible = size.x>=590
    if not objective.instruction.is_empty(): objective.set_instruction(objective.instruction,objective_limit())
    for face in ui.buttons: face.compact(size.y<590)
    commands.offset_left=111 if size.y>=550 else 10
    scope.visible=size.y>=550 and not ui.dialogue.visible
    align_objective()

func objective_limit():
    return maxf(180.,minf(365.,size.x-118.))

func align_objective():
    objective.position=Vector2(size.x-objective.size.x-15.,size.y-objective.size.y-13.)

func double_select(event, i):
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
        ui.game.select(i,false)

func objective_data():
    var m = ui.game.mission
    if ui.game.fire.wiped(): return ["Cell incapacitated",""]
    match m.phase:
        "safe":
            if m.carbon_filed and not m.docket_corrected: return ["Check the pickup record","clerk"]
            return ["Explore Harbour",""]
        "escort": return ["Get Popovic to the car","car"]
        "meet": return ["Meet Popovic in the reading room" if m.route=="front" else "Meet Popovic at the service bay","councillor"]
        "relay":
            if m.leg>=2: return ["Follow Popovic’s file","councillor"]
            if m.route=="front": return ["Follow Inez’s call","guard"]
            return ["Track the blue docket","clerk" if m.leg==0 else "porter"]
    if m.tray: return ["Return the café tray","clerk"]
    if m.shift_passed or not ui.game.fire.alive("waitress"):
        if ui.game.fire.alive("clerk"): return ["Speak to dispatch","clerk"]
        if ui.game.fire.alive("driver"): return ["Find the motor pool driver","driver"]
        return ["Check street leads",""]
    return ["Talk to Inez at the café","waitress"]

func show_lead():
    if pin == "":
        ui.toggle_journal()
    elif ui.game.mission.phase=="relay": ui.locate(pin)
    else: ui.go_to(pin)

func redraw():
    var g = ui.game
    var lead_info = objective_data()
    pin = lead_info[1]
    objective.set_instruction(lead_info[0],objective_limit())
    align_objective()
    var hint = "Open journal" if pin=="" else ("Show courier on street" if g.mission.phase=="relay" else "Send selected operative")
    objective.tooltip_text = g.mission.goal()+"\n"+hint
    var minutes = g.mission.civil_minute()
    ui.time.text = "%02d:%02d" % [floori(minutes/60.)%24, minutes%60]
    cash.text = "$%d" % g.mission.balance
    risk.text = "Alert %d  ·  Trail %d" % [g.fire.alert,g.fire.trail]
    risk.visible = g.fire.alert>0 or g.fire.trail>0
    var count = g.mission.unread.size()
    journal_key.text = ("Journal" if size.x>=790 else "J") + ("  •  %d"%count if count else "")
    update_faces()
    all.set_mode("Cell",g.all_selected)
    var weapon=g.fire.button_text().replace("  [X]","")
    ui.weapon_button.set_mode(weapon,weapon!="Draw")
    ui.weapon_button.disabled = g.fire.selected().is_empty()
    if g.mission.note != previous_note:
        previous_note = g.mission.note
        if previous_note!="": message(previous_note)

func message(words, seconds = 3.5):
    notice.text = words
    var measured = S.HEAVY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
    notice.offset_left = -18-minf(measured+16.,minf(size.x-124.,505.))
    toast_until = Time.get_ticks_msec()+roundi(seconds*1000.)
    notice.visible = not ui.dialogue.visible and not ui.journal.visible

func update_faces():
    var g=ui.game
    for i in ui.buttons.size():
        var id=str(i)
        var f=g.fire.fighters[id]
        var hp=g.fire.health[id]
        var max_hp=g.fire.R["health-enforcer" if i==3 else "health-op"]
        var doing=5
        if hp<=0: doing=4
        elif f.order!="": doing=2
        elif g.people.trips.has(id) or g.world.rail.tickets.has(id): doing=3
        elif i==g.active and g.speaker!="": doing=6 if g.speaker=="cabinet" else 1
        elif g.people.aims.has(id): doing=0
        elif f.armed: doing=7
        var face=0
        if hp<=0: face=5
        elif hp<=2: face=4
        elif g.fire.clock-f.last_hit<.85: face=3
        elif doing==2 and f.flash_end>0. and g.fire.clock<f.flash_end+.15: face=2
        elif doing!=5: face=1
        ui.buttons[i].show_state(hp>0 and (g.all_selected or i==g.active),i==g.active,hp,max_hp,doing,face)

func tick():
    var now=Time.get_ticks_msec()
    if now>=face_update:
        face_update=now+100
        update_faces()
        scope.refresh()
    var en_route = pin!="" and ui.game.pending==pin
    var caption = ui.L.CREW[ui.game.active].to_upper()+" EN ROUTE" if en_route else "THE HANDOVER"
    if objective.caption!=caption:
        objective.caption = caption
        objective.queue_redraw()
    var requested = ui.scan_visible()
    if requested != scanned:
        scanned = requested
        scan_key.set_mode("Scan",scanned)
    if notice.visible and (Time.get_ticks_msec()>=toast_until or ui.dialogue.visible or ui.journal.visible or ui.orders.visible):
        notice.hide()
