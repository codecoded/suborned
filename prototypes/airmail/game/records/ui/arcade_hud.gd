extends Control

const S = preload("res://records/ui/field_style.gd")
const CONTACTS = preload("res://records/ui/contact_style.gd")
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
var command_rail = PanelContainer.new()
var commands=HBoxContainer.new()
var all
var journal_key: Button
var scan_key
var drone_key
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
    var strip = PanelContainer.new()
    top_bar.add_child(strip)
    strip.size_flags_horizontal = Control.SIZE_SHRINK_END
    strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    strip.add_theme_stylebox_override("panel", S.plate(CONTACTS.SURFACE,Color("#6b6054"),4,2))
    strip.add_child(instruments)
    instruments.add_theme_constant_override("separation",7)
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
    ui.time.add_theme_font_size_override("font_size",17)
    ui.time.add_theme_color_override("font_color",S.IVORY)
    divider(status_box)
    cash = S.type_line(status_box,"",14,S.IVORY,S.HEAVY)
    risk = S.type_line(status_box,"",13,S.ALARM,S.HEAVY)
    divider(status_box)
    journal_key = S.field_button(instruments,"Journal",FILE,ui.toggle_journal)
    journal_key.tooltip_text = "Journal  [J]"
    CONTACTS.skin(journal_key,true)
    journal_key.add_theme_color_override("icon_normal_color",CONTACTS.TEXT)
    journal_key.add_theme_color_override("icon_hover_color",CONTACTS.TEXT)
    var button_hover = S.plate(Color("#473c34"),Color("#776958"),2,2)
    journal_key.add_theme_constant_override("icon_max_width",16)
    journal_key.custom_minimum_size.y=27
    divider(instruments)
    instruments.add_child(ui.places)
    ui.places.flat = false
    ui.places.icon = MAP
    ui.places.text = "City"
    ui.places.tooltip_text = "City and transit   ·   M opens the rail map"
    ui.places.focus_mode = Control.FOCUS_NONE
    ui.places.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
    ui.places.add_theme_stylebox_override("hover",button_hover)
    ui.places.add_theme_stylebox_override("pressed",button_hover)
    ui.places.add_theme_color_override("font_color",S.IVORY)
    ui.places.add_theme_color_override("icon_normal_color",S.IVORY)
    ui.places.add_theme_font_size_override("font_size",14)
    ui.places.add_theme_constant_override("icon_max_width",16)
    ui.places.add_theme_font_override("font",S.HEAVY)
    ui.places.about_to_popup.connect(ui.city_menu)
    ui.places.get_popup().id_pressed.connect(ui.city_choice)
    add_child(squad)
    squad.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    squad.position = Vector2(12,12)
    squad.add_theme_constant_override("separation",2)
    squad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for i in 4:
        var badge = BADGE.new()
        badge.setup(i,ui.L.CREW[i])
        squad.add_child(badge)
        badge.pressed.connect(ui.select_field.bind(i))
        badge.gui_input.connect(double_select.bind(i))
        ui.buttons.append(badge)
    add_child(command_rail)
    command_rail.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    command_rail.grow_vertical = Control.GROW_DIRECTION_BEGIN
    command_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    command_rail.add_theme_stylebox_override("panel",S.rail_skin(24,6))
    command_rail.add_child(commands)
    commands.add_theme_constant_override("separation",0)
    commands.mouse_filter=Control.MOUSE_FILTER_IGNORE
    all=SWITCH.new()
    all.make(commands,"Cell",GROUP,ui.select_field.bind(-1))
    all.tooltip_text="Select the whole cell  [0]"
    ui.weapon_button=SWITCH.new()
    ui.weapon_button.make(commands,"Draw",AIM,ui.game.fire.action)
    ui.weapon_button.tooltip_text="Draw, holster or cease fire  [X]"
    scan_key=SWITCH.new()
    scan_key.make(commands,"Scan",EYE,ui.field_scan)
    scan_key.tooltip_text="Show nearby contacts and controls   ·   hold Space"
    drone_key=SWITCH.new()
    drone_key.make(commands,"Drone",preload("res://records/ui/drone.png"),ui.drone.launch)
    drone_key.tooltip_text="Pilot the Scout’s drone  [V]"
    drone_key.accessibility_name="Pilot Scout drone"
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
    var note_skin = S.plate(Color("#102b2bf5"), S.PALE, 7, 1)
    note_skin.set_border_width_all(0)
    note_skin.border_width_left = 2
    note_skin.set_content_margin(SIDE_LEFT,10)
    notice.add_theme_stylebox_override("normal",note_skin)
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

func divider(parent):
    var rule = ColorRect.new()
    rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rule.custom_minimum_size = Vector2(1,14)
    rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    rule.color = Color("#809388")
    parent.add_child(rule)

func layout():
    if not is_instance_valid(journal_key): return
    var compact = size.x < 790
    var unread = ui.game.mission.unread.size()
    journal_key.text = ("J" if compact else "Journal") + ("  NEW %d"%unread if unread else "")
    ui.places.text = "" if compact else "City"
    status_box.visible = size.x>=590
    if not objective.instruction.is_empty(): objective.set_instruction(objective.instruction,objective_limit())
    for face in ui.buttons: face.compact(size.y<590)
    for key in commands.get_children(): key.set_compact(size.x<700)
    var show_scope = size.y>=550 and size.x>=590
    command_rail.get_theme_stylebox("panel").set_content_margin(SIDE_LEFT,24 if show_scope else 6)
    command_rail.offset_left = 78 if show_scope else 8
    command_rail.offset_right = command_rail.offset_left + command_rail.get_combined_minimum_size().x
    command_rail.offset_bottom = -25 if show_scope else -10
    command_rail.offset_top = command_rail.offset_bottom - command_rail.get_combined_minimum_size().y
    scope.visible=show_scope and not ui.dialogue.visible
    if not notice.text.is_empty(): fit_notice()
    align_objective()

func objective_limit():
    return clampf(size.x-(158. if size.x<700 else 350.), 150., 402.)

func align_objective():
    objective.position=Vector2(size.x-objective.size.x-15.,size.y-objective.size.y-13.)
    notice.size.y=notice.get_minimum_size().y
    notice.position.y=objective.position.y-notice.size.y-4.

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
        "escort":
            if m.velvet.relay!="": return ["Follow the porter’s call","porter"]
            if m.velvet.blocked(): return ["Break the Velvet Set blockade","car"] if m.velvet.phase=="fight" else ["Answer the captain at the car","car"]
            return ["Get Popovic to the car","car"]
        "meet": return ["Meet Popovic in the reading room" if m.route=="front" else "Meet Popovic at the service bay","councillor"]
        "relay":
            if m.leg>=2: return ["Follow Popovic’s file","councillor"]
            if m.route=="front": return ["Follow Inez’s call","guard"]
            return ["Track the blue docket","clerk" if m.leg==0 else "porter"]
    if m.tray: return ["Return the café tray","clerk"]
    var g = ui.game
    if (g.all_selected or ui.survey.scout_selected()) and g.fire.alive("0"):
        var nearby = ui.survey.SITES.keys().filter(func(id): return g.fire.alive(id) and (id != "waitress" or not m.front_refused))
        var scout_at = g.location("0")
        nearby.sort_custom(func(a,b): return scout_at.distance_squared_to(g.location(a)) < scout_at.distance_squared_to(g.location(b)))
        for verb in ["listen","watch"]:
            for id in nearby:
                if not m.scout_evidence.get(id,{}).has(verb): continue
                if verb == "watch": return ["Listen at the café" if id == "waitress" else "Listen at the pickup",id]
                var name_parts = m.name_of(id).split(" ")
                var called = name_parts[0] if id == "waitress" else name_parts[-1]
                return [("Bring the Fixer to " if g.fire.alive("1") else "Speak with ")+called,id]
        for id in nearby:
            if ui.survey.echoes.has(id): return ["Watch the café terrace" if id=="waitress" else "Watch the official pickup",id]
        if not nearby.is_empty() and not m.front_refused: return ["Follow a lead on Popovic" if m.handover_discovered() else "Scout the square","survey"]
    if m.front_refused and g.fire.alive("driver"): return ["Find Popovic’s driver","driver"]
    if m.front_refused or not g.fire.alive("waitress"):
        if g.fire.alive("clerk"): return ["Speak to dispatch","clerk"]
        if g.fire.alive("driver"): return ["Find the motor pool driver","driver"]
        return ["Check street leads",""]
    return ["Visit the café terrace","waitress"]

func show_lead():
    if pin == "survey":
        if not ui.game.fire.alive("0"):
            ui.toggle_journal()
            return
        ui.game.select(0,false)
        ui.survey.pulse()
    elif pin == "":
        ui.toggle_journal()
    elif ui.game.pending == pin:
        ui.game.follow = true
        ui.game.camera_at(1.)
    elif ui.game.mission.phase=="relay": ui.locate(pin)
    else:
        var id = pin # Selecting another operative redraws their own objective.
        if (ui.game.all_selected or ui.survey.scout_selected()) and id in ui.survey.SITES:
            var evidence = ui.game.mission.scout_evidence.get(id,{})
            if evidence.has("listen") and ui.game.fire.alive("1"):
                ui.game.select(1,false)
            elif evidence.has("watch") and not evidence.has("listen"):
                if ui.game.all_selected: ui.game.select(0,false)
                ui.survey.follow_sound(id)
                return
            elif ui.survey.echoes.has(id):
                if ui.game.all_selected: ui.game.select(0,false)
                ui.survey.inspect(id)
                return
        ui.go_to(id)

func redraw():
    var g = ui.game
    var show_drone = ui.drone.flying or ui.drone.available()
    if drone_key.visible!=show_drone:
        drone_key.visible=show_drone
        layout()
    drone_key.set_mode("Drone",ui.drone.flying)
    var lead_info = objective_data()
    pin = lead_info[1]
    objective.set_instruction(lead_info[0],objective_limit())
    var source = str(g.mission.heard_from.get(pin,""))
    var credit = ""
    if g.mission.phase in ["relay","meet"] and source in ui.L.CAST and pin in ui.L.CAST:
        credit = (g.mission.name_of(source).get_slice(" ",0)+" → "+short_name(pin)).to_upper()
    var hide_identity = pin in ["waitress","driver"] and pin not in g.mission.met and not g.mission.scout_evidence.get(pin,{}).has("listen")
    objective.set_contacts(-1 if hide_identity else ui.L.CAST.find(pin),ui.L.CAST.find(source) if credit!="" else -1,credit)
    align_objective()
    update_objective_hint()
    var minutes = g.mission.civil_minute()
    ui.time.text = "%02d:%02d" % [floori(minutes/60.)%24, minutes%60]
    cash.text = "$%d" % g.mission.balance
    risk.text = "Alert %d  ·  Trail %d" % [g.fire.alert,g.fire.trail]
    risk.visible = g.fire.alert>0 or g.fire.trail>0
    var count = g.mission.unread.size()
    journal_key.text = ("Journal" if size.x>=790 else "J") + ("  NEW %d"%count if count else "")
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
    fit_notice()
    align_objective()
    toast_until = Time.get_ticks_msec()+roundi(seconds*1000.)
    notice.visible = not ui.dialogue.visible and not ui.journal.visible

func fit_notice():
    var measured = S.HEAVY.get_string_size(notice.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
    notice.size.x = minf(ceilf(measured)+23.,minf(size.x-64.,505.))
    notice.position.x = size.x-18.-notice.size.x

func update_objective_hint():
    var g = ui.game
    var hint = "Send selected operative"
    if pin == "": hint = "Open journal"
    elif pin == "survey": hint = "Select the Scout and listen for an opportunity"
    elif g.pending == pin: hint = "Follow the operative"
    elif g.mission.phase == "relay": hint = "Show courier on street"
    elif (g.all_selected or ui.survey.scout_selected()) and pin in ui.survey.SITES:
        var evidence = g.mission.scout_evidence.get(pin,{})
        if evidence.has("listen") and g.fire.alive("1"): hint = "Send the Fixer to this contact"
        elif evidence.has("watch"): hint = "Move into earshot or listen from here"
    objective.tooltip_text = g.mission.goal()+"\n"+hint

func short_name(id):
    return "Popovic" if id=="councillor" else ui.game.mission.name_of(id).get_slice(" ",0)

func walk_label(id):
    match id:
        "clerk": return "To dispatch"
        "cabinet": return "To cabinet"
        "car": return "To the car"
    if id in ui.L.CAST:
        return "To "+(short_name(id) if id in ui.game.mission.met else {"waitress":"café","driver":"pickup"}.get(id,ui.journal.ROLES[id]))
    return ""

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
        elif g.observations.jobs.has(i): doing=9 if g.observations.jobs[i].verb=="listen" else 8
        elif g.people.aims.has(id): doing=0
        elif f.armed: doing=7
        var face=0
        if hp<=0: face=5
        elif hp<=2: face=4
        elif g.fire.clock-f.last_hit<.85: face=3
        elif doing==2 and f.flash_end>0. and g.fire.clock<f.flash_end+.15: face=2
        elif doing!=5: face=1
        var task = walk_label(g.pending) if i==g.active and doing==0 else ""
        ui.buttons[i].show_state(hp>0 and (g.all_selected or i==g.active),i==g.active,hp,max_hp,doing,face,task)

func tick():
    objective.visible = ui.survey.heard == ""
    var now=Time.get_ticks_msec()
    if now>=face_update:
        face_update=now+100
        update_faces()
        scope.refresh()
    var en_route = pin!="" and ui.game.pending==pin
    var caption = ui.L.CREW[ui.game.active].to_upper()+" EN ROUTE" if en_route else "THE HANDOVER"
    if not en_route and objective.credit!="": caption = objective.credit
    if not en_route and ui.game.mission.phase=="safe": caption = "HARBOUR"
    if objective.caption!=caption or objective.travelling!=en_route:
        objective.caption = caption
        objective.travelling = en_route
        update_objective_hint()
        objective.queue_redraw()
    var scout = ui.survey.scout_selected()
    scanned = ui.survey.remaining>0. if scout else ui.scan_visible()
    scan_key.set_mode("Pulse" if scout else "Scan",scanned)
    scan_key.tooltip_text = "Pulse for nearby voices  [R]" if scout else "Show nearby contacts and controls  [Space]"
    if notice.visible and (Time.get_ticks_msec()>=toast_until or ui.dialogue.visible or ui.journal.visible or ui.orders.visible):
        notice.hide()
