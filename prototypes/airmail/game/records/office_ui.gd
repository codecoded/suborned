extends CanvasLayer

const L = preload("res://records/office_layout.gd")
const FACES = [preload("res://assets/scout_cameo.png"),preload("res://assets/fixer_cameo.png"),
    preload("res://assets/tech_cameo.png"),preload("res://assets/enforcer_cameo.png")]
var game
var root = Control.new()
var goal = Label.new()
var time = Label.new()
var ticker = Label.new()
var dialogue = PanelContainer.new()
var answers = VBoxContainer.new()
var journal = PanelContainer.new()
var entries = VBoxContainer.new()
var strip = HBoxContainer.new()
var buttons = []
var weapon_button:Button
var reset_pending = false
var seen_revision = ""
var places = MenuButton.new()
var rail_map = preload("res://records/skytrain_map.gd").new()
var destinations = []

func portrait(id):
    var tex = AtlasTexture.new()
    tex.atlas = preload("res://records/contacts.png")
    tex.region = Rect2(L.CAST.find(id)*112,0,112,128)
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
    var header = PanelContainer.new()
    header.add_theme_stylebox_override("panel",panel("#18332ef3"))
    root.add_child(header)
    header.position = Vector2(16,14)
    var stack = VBoxContainer.new()
    header.add_child(stack)
    var title = HBoxContainer.new()
    stack.add_child(title)
    label(title,"THE HANDOVER",21).add_theme_color_override("font_color",Color("#f3dcab"))
    title.add_spacer(false)
    title.add_child(time)
    time.add_theme_font_size_override("font_size",13)
    stack.add_child(goal)
    goal.custom_minimum_size.x = 289
    goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    goal.add_theme_font_size_override("font_size",14)
    var journal_btn = action(root,"Journal  [J]",toggle_journal)
    journal_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    journal_btn.offset_left = -119
    journal_btn.offset_right = -16
    journal_btn.offset_top = 14
    places.text="City & rail"
    places.focus_mode=Control.FOCUS_NONE
    root.add_child(places)
    places.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    places.offset_left=-244
    places.offset_right=-126
    places.offset_top=14
    places.add_theme_stylebox_override("normal",panel("#264843"))
    places.about_to_popup.connect(city_menu)
    places.get_popup().id_pressed.connect(city_choice)
    root.add_child(strip)
    strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    strip.offset_left = 16
    strip.offset_top = -56
    for i in 4:
        var b = action(strip,str(i+1),game.select.bind(i,false))
        b.icon = FACES[i]
        b.expand_icon = true
        b.custom_minimum_size = Vector2(56,40)
        b.tooltip_text = str(i+1)+" · "+L.CREW[i]
        buttons.append(b)
    action(strip,"Cell  [0]",game.select.bind(-1,false))
    weapon_button=action(strip,"Draw  [X]",game.fire.action)
    weapon_button.tooltip_text="Draw or holster. Hold on a person or camera to order fire. X ceases an active order."
    root.add_child(ticker)
    ticker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    ticker.offset_left = 16
    ticker.offset_top = -96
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
    dialogue.offset_bottom = -69
    dialogue.grow_vertical = Control.GROW_DIRECTION_BEGIN
    dialogue.add_child(answers)
    dialogue.hide()
    root.add_child(journal)
    journal.add_theme_stylebox_override("panel",panel("#233f37fa"))
    journal.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    journal.offset_top = 62
    journal.offset_left = -331
    journal.offset_right = -16
    journal.add_child(entries)
    journal.hide()
    rail_map.setup(self)
    redraw()
    open_requested_outlook()

func redraw():
    goal.text = "The cell is incapacitated." if game.fire.wiped() else game.mission.goal()
    weapon_button.text=game.fire.button_text()
    weapon_button.disabled=game.fire.selected().is_empty()
    var minutes = game.mission.civil_minute()
    time.text = "%02d:%02d" % [floori(minutes/60.)%24,minutes%60]
    for i in buttons.size():
        buttons[i].disabled=not game.fire.alive(str(i))
        buttons[i].modulate = Color("#ffe6b0") if game.all_selected or i == game.active else Color("#b3c5b8")
    ticker.text = game.mission.note if not game.mission.note.is_empty() else "Click paving or a gallery to move. Click a lift sign to ride, a door to enter, or a person to talk."
    ticker.visible = not dialogue.visible
    if journal.visible and seen_revision != str(game.mission.history)+str(game.mission.met): show_entries()

func clean(parent):
    for child in parent.get_children():
        parent.remove_child(child)
        child.queue_free()

func talk(id):
    if journal.visible: journal.hide()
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
    var name_tag = label(row,game.mission.name_of(id) if id != "car" else "Getaway car",18)
    name_tag.add_theme_color_override("font_color",Color("#f5d597"))
    row.add_spacer(false)
    action(row,"Leave",close_talk)
    var l = label(answers,game.mission.words(id))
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

func close_talk():
    if game.speaker=="cabinet": game.world.streets.cabinet.service.dismiss()
    game.sound.dialogue(false)
    dialogue.hide()
    game.speaker = ""
    ticker.show()

func toggle_journal():
    close_talk()
    if journal.visible:
        game.mission.unread.clear()
        game.save_game()
    journal.visible = not journal.visible
    reset_pending = false
    if journal.visible: show_entries()

func show_entries():
    seen_revision = str(game.mission.history)+str(game.mission.met)
    clean(entries)
    label(entries,"District notebook",22).add_theme_color_override("font_color",Color("#efce93"))
    label(entries,"Cell purse   $"+str(game.mission.balance),14)
    var ids = ["waitress","clerk","driver"]
    for id in game.mission.met:
        if id not in ids and id!="councillor": ids.append(id)
    if game.mission.phase in ["meet","escort","safe"]: ids.append("councillor")
    if game.mission.phase == "escort": ids.append("car")
    for id in ids:
        var seen = id in game.mission.met
        var loc = {"waitress":"Café","clerk":"Dispatch","driver":"Motor pool","councillor":"Popovic","car":"Getaway car","guard":"Public door","porter":"Loading doors"}[id]
        var who = game.mission.name_of(id).get_slice(" ",0) if seen and id != "car" else ""
        var entry = action(entries,"Visit "+loc+("  ·  "+who if who != "" else "")+("   NEW" if id in game.mission.unread else ""),go_to.bind(id))
        if seen and id != "car":
            entry.icon = portrait(id)
            entry.add_theme_constant_override("icon_max_width",24)
    if not game.mission.known.is_empty():
        label(entries,"Recognised by "+game.mission.name_of(game.mission.known[0]),13)
    for record in game.mission.history.slice(0,2):
        var line = label(entries,record,13)
        line.custom_minimum_size.x = 277
        line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var help = label(entries,"Click to move or talk · scroll or pinch to zoom\nWASD, arrows or street drag to pan\nHold Q/E or right-drag to orbit\nF to follow · 1–4 to select · 0 for the cell\nHold on a target to fire · X to cease fire or holster",12)
    help.add_theme_color_override("font_color",Color("#c5d3c7"))
    action(entries,"Start a fresh shift?" if reset_pending else "Play again",reset)

func go_to(id):
    journal.hide()
    game.approach(id)

func reset():
    if reset_pending: game.new_shift()
    else:
        reset_pending = true
        show_entries()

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
    game.follow=false
    game.orbit.survey_bias=view.get("bias",5.)
    game.orbit.survey_sky_tilt=view.get("skyTilt",0.)
    game.orbit.survey_min_distance=view.get("minimumDistance",game.orbit.MIN_DISTANCE)
    game.focus=Vector2(view.focus[0],view.focus[2])
    game.camera_height=view.focus[1]-1.12
    game.pitch=deg_to_rad(view.pitch)
    game.yaw=deg_to_rad(view.yaw)
    game.dist=view.distance
