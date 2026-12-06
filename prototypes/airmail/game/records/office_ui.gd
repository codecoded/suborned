extends CanvasLayer

const L = preload("res://records/office_layout.gd")
const S = preload("res://records/ui/field_style.gd")
const FACES = [preload("res://assets/scout_cameo.png"),preload("res://assets/fixer_cameo.png"),
    preload("res://assets/tech_cameo.png"),preload("res://assets/enforcer_cameo.png")]
var game
var root = Control.new()
var goal = Label.new()
var time = Label.new()
var ticker = Label.new()
var dialogue = PanelContainer.new()
var answers = VBoxContainer.new()
var journal = preload("res://records/ui/contact_book.gd").new()
var orders = preload("res://records/ui/street_orders.gd").new()
var journal_btn: Button
var cell_button: Button
var agent_normal = S.plate(Color("#17332ef2"), Color("#52675a"), 4)
var agent_selected = S.plate(Color("#35594df5"), S.BRASS, 4)
var strip = HBoxContainer.new()
var buttons = []
var weapon_button:Button
var condition: Label
var reset_pending = false
var places = MenuButton.new()
var rail_map = preload("res://records/skytrain_map.gd").new()
var destinations = []

func portrait(id):
    var tex = AtlasTexture.new()
    tex.atlas = preload("res://records/ui/handover-faces.jpg")
    tex.region = Rect2(L.CAST.find(id)*148,0,148,148)
    return tex

func panel(colour):
    var s = StyleBoxFlat.new()
    s.bg_color = Color(colour)
    s.set_corner_radius_all(4)
    s.set_content_margin_all(11)
    s.border_color = Color("#a89369")
    s.border_width_left = 2
    return s

func label(parent,words,px=15):
    var l = Label.new()
    l.text = words
    l.add_theme_font_size_override("font_size",px)
    parent.add_child(l)
    return l

func action(parent,words,fn):
    var b = Button.new()
    b.text = words
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_stylebox_override("normal",panel("#264843"))
    b.add_theme_stylebox_override("hover",panel("#3a6358"))
    b.add_theme_font_size_override("font_size",14)
    b.pressed.connect(fn)
    parent.add_child(b)
    return b

func setup(city):
    game = city
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var dress = Theme.new()
    dress.default_font = S.FONT
    root.theme = dress
    var header = PanelContainer.new()
    header.add_theme_stylebox_override("panel",panel("#18332ef3"))
    root.add_child(header)
    header.position = Vector2(16,14)
    var stack = VBoxContainer.new()
    header.add_child(stack)
    var title = HBoxContainer.new()
    stack.add_child(title)
    var heading = S.type_line(title,"The Handover",23,S.PAPER,S.title_font())
    heading.tooltip_text = "Current objective"
    title.add_spacer(false)
    title.add_child(time)
    time.add_theme_font_size_override("font_size",13)
    stack.add_child(goal)
    goal.custom_minimum_size.x = 289
    goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    goal.add_theme_font_size_override("font_size",14)
    condition = S.type_line(stack,"",13,S.PALE)
    journal_btn = action(root,"Journal  [J]",toggle_journal)
    journal_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    journal_btn.offset_left = -153
    journal_btn.offset_right = -16
    journal_btn.offset_top = 14
    places.text="City & rail"
    places.focus_mode=Control.FOCUS_NONE
    root.add_child(places)
    places.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    places.offset_left=-274
    places.offset_right=-159
    places.offset_top=14
    places.add_theme_stylebox_override("normal",panel("#264843"))
    places.about_to_popup.connect(city_menu)
    places.get_popup().id_pressed.connect(city_choice)
    root.add_child(strip)
    strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    strip.offset_left = 16
    strip.offset_top = -77
    strip.offset_bottom = -12
    for i in 4:
        var b = action(strip,"%d  %s" % [i+1,L.CREW[i]],game.select.bind(i,false))
        b.icon = FACES[i]
        b.expand_icon = true
        b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
        b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
        b.alignment = HORIZONTAL_ALIGNMENT_CENTER
        b.add_theme_constant_override("icon_max_width",36)
        b.add_theme_font_size_override("font_size",13)
        b.custom_minimum_size = Vector2(79,62)
        buttons.append(b)
    cell_button = action(strip,"Cell  [0]",game.select.bind(-1,false))
    cell_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
    weapon_button=action(strip,"Draw  [X]",game.fire.action)
    weapon_button.tooltip_text="Draw or holster. Hold secondary on a target to fire. X ceases an active order."
    root.add_child(ticker)
    ticker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    ticker.offset_left = 16
    ticker.offset_top = -119
    ticker.offset_right = 700
    ticker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    ticker.add_theme_font_size_override("font_size",15)
    ticker.add_theme_constant_override("outline_size",5)
    ticker.add_theme_color_override("font_outline_color",Color("#142c29"))
    root.add_child(dialogue)
    dialogue.add_theme_stylebox_override("panel",panel("#17322df5"))
    dialogue.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    dialogue.offset_left = -238
    dialogue.offset_right = 238
    dialogue.offset_bottom = -89
    dialogue.grow_vertical = Control.GROW_DIRECTION_BEGIN
    dialogue.add_child(answers)
    dialogue.hide()
    rail_map.setup(self)
    orders.build(self)
    journal.build(self)
    redraw()
    open_requested_outlook()

func redraw():
    goal.text = "The cell is incapacitated." if game.fire.wiped() else game.mission.goal()
    weapon_button.text=game.fire.button_text()
    weapon_button.disabled=game.fire.selected().is_empty()
    var minutes = game.mission.civil_minute()
    time.text = "%02d:%02d" % [floori(minutes/60.)%24,minutes%60]
    for i in buttons.size():
        var id = str(i)
        var alive = game.fire.alive(id)
        var chosen = alive and (game.all_selected or i == game.active)
        buttons[i].disabled = not alive
        buttons[i].add_theme_stylebox_override("normal",agent_selected if chosen else agent_normal)
        var state = "Down" if not alive else ("Weapon drawn" if game.fire.fighters[id].armed else "Ready")
        buttons[i].tooltip_text = L.CREW[i]+"  ·  "+state
    cell_button.add_theme_stylebox_override("normal",agent_selected if game.all_selected else agent_normal)
    condition.text = "Cell purse  $%d" % game.mission.balance
    if game.fire.trail > 0 or game.fire.alert > 0:
        condition.text += "    ·    Alert %d    Trail %d" % [game.fire.alert,game.fire.trail]
    var unread = game.mission.unread.size()
    journal_btn.text = "Journal  [J]" if unread == 0 else "Journal  [J]  ·  %d" % unread
    ticker.text = game.mission.note if not game.mission.note.is_empty() else "Click paving to move. Click a person for orders. J opens your leads."
    if game.pending != "":
        ticker.text = L.CREW[game.active]+"  ›  "+orders.title_for(game.pending)
    ticker.visible = not dialogue.visible
    if journal.visible: journal.refresh_if_changed()

func clean(parent):
    for child in parent.get_children():
        parent.remove_child(child)
        child.queue_free()

func talk(id):
    orders.dismiss()
    game.sound.dialogue(id in L.CAST)
    clean(answers)
    var cabinet=id=="cabinet"
    dialogue.anchor_left=0. if cabinet else .5
    dialogue.anchor_right=dialogue.anchor_left
    dialogue.offset_left=16. if cabinet else -238.
    dialogue.offset_right=330. if cabinet else 238.
    dialogue.show()
    ticker.hide()
    var row = HBoxContainer.new()
    answers.add_child(row)
    if id in L.CAST:
        var photo = TextureRect.new()
        photo.texture = portrait(id)
        photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        photo.custom_minimum_size = Vector2(42,48)
        row.add_child(photo)
    var name_tag = S.type_line(row,game.mission.name_of(id),20,S.PAPER,S.title_font())
    name_tag.add_theme_color_override("font_color",Color("#f5d597"))
    row.add_spacer(false)
    if id in L.CAST: action(row,"File",open_speaker_file.bind(id))
    action(row,"Leave",close_talk)
    var spoken = game.mission.words(id)
    if id in L.CAST: game.mission.record_words(id,spoken)
    var l = label(answers,spoken)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size.x = 278 if cabinet else 432
    if cabinet and game.world.streets.cabinet.service.pending_verb!="":
        l.text=["The Tech is turning the camera selector.","The Tech is throwing the entrance light switch.","The Tech is setting the dispatch dial."][game.world.streets.cabinet.service.circuit]
        return
    if id in game.nav.controls and game.active != 2:
        action(answers,"Call the Tech over.",game.choose.bind(id,"tech"))
        return
    for item in game.mission.choices(id):
        var btn = action(answers,item[1],game.choose.bind(id,item[0]))
        btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    if game.mission.crossing.can_send(game,id):
        action(answers,"Ask for a pedestrian crossing hold…",journal.compose.bind(id))

func close_talk():
    if game.speaker=="cabinet": game.world.streets.cabinet.service.dismiss()
    game.sound.dialogue(false)
    dialogue.hide()
    game.speaker = ""
    ticker.show()

func open_speaker_file(id):
    close_talk()
    journal.read_file(id)

func toggle_journal():
    game.orbit.reset()
    orders.dismiss()
    reset_pending = false
    if journal.visible:
        journal.hide()
        game.save_game()
    else:
        close_talk()
        journal.open()
    redraw()

func go_to(id):
    journal.hide()
    game.approach(id)
    redraw()

func locate(id):
    journal.hide()
    var point: Vector3
    if game.fire.targets.camera_id(id):
        point = game.fire.targets.subject(game,id)
    elif id in game.people.nodes and game.contact_marker(id) == game.location(id):
        point = game.people.nodes[id].global_position
    else: point = game.people.place(game.contact_marker(id))
    look_at_point(point,orders.title_for(id))

func locate_crossing(passage):
    for crossing in game.world.traffic.crossings:
        if crossing.passage == passage:
            journal.hide()
            look_at_point(game.people.place(crossing.at),game.mission.crossing.PLACES[passage])
            return

func look_at_point(point, title):
    game.follow = false
    game.focus = Vector2(point.x,point.z)
    game.camera_height = point.y
    game.orbit.survey_bias = 5.
    game.orbit.survey_sky_tilt = 0.
    game.orbit.survey_room = game.nav.rooms.at_room(game.focus)
    game.camera_at(0.)
    game.feedback(title+"    ·    F to return to the cell")

func reset():
    if reset_pending: game.new_shift()
    else:
        reset_pending = true
        journal.refresh()

func city_menu():
    var menu=places.get_popup()
    menu.clear()
    menu.add_item("Follow active cell member",1)
    menu.add_item("Skytrain map",2)
    menu.add_separator("Look across the city")
    for i in L.HARBOUR.data.outlooks.size():
        menu.add_item(L.HARBOUR.data.outlooks[i].name,10+i)
    destinations=game.world.rail.offers(game)
    if destinations.is_empty(): return
    menu.add_separator("Travel by skytrain")
    for i in destinations.size(): menu.add_item(destinations[i].label,100+i)

func city_choice(id):
    if id==1:
        game.follow=true
    elif id==2:
        rail_map.show()
    elif id>=100:
        if not game.world.rail.book(game,destinations[id-100]): game.feedback("Select agents in the same district with a route to the station.")
    else:
        look_across(L.HARBOUR.data.outlooks[id-10].camera)

func open_requested_outlook():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--outlook="):
            var wanted=arg.trim_prefix("--outlook=")
            for place in game.L.HARBOUR.data.outlooks:
                if String(place.name).to_lower().replace(" ","-")==wanted:
                    look_across(place.camera)
                    game.camera_at(0.)
                    return

func look_across(view):
    game.orbit.survey_room=""
    game.follow=false
    game.orbit.survey_bias=view.get("bias",5.)
    game.orbit.survey_sky_tilt=view.get("skyTilt",0.)
    game.orbit.survey_min_distance=view.get("minimumDistance",game.orbit.MIN_DISTANCE)
    game.focus=Vector2(view.focus[0],view.focus[2])
    game.camera_height=view.focus[1]-1.12
    game.pitch=deg_to_rad(view.pitch)
    game.yaw=deg_to_rad(view.yaw)
    game.dist=view.distance
