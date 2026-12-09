extends CanvasLayer

const L = preload("res://records/office_layout.gd")
const S = preload("res://records/ui/field_style.gd")
var game
var root = Control.new()
var time = Label.new()
var hud = preload("res://records/ui/arcade_hud.gd").new()
var drone = preload("res://records/scout_drone.gd").new()
var survey = preload("res://records/ui/scout_survey.gd").new()
var dialogue = preload("res://records/ui/street_dialogue.gd").new()
var journal = preload("res://records/ui/contact_book.gd").new()
var orders = preload("res://records/ui/street_orders.gd").new()
var rail_map = preload("res://records/skytrain_map.gd").new()
var buttons = []
var weapon_button
var places = MenuButton.new()
var destinations = []
var reset_pending = false
var scan_latched = false

func setup(city):
    game = city
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var dress = Theme.new()
    dress.default_font = S.FONT
    root.theme = dress
    drone.ui = self
    hud.build(self)
    survey.setup(self)
    dialogue.build(self)
    rail_map.setup(self)
    orders.build(self)
    journal.build(self)
    drone.setup(self)
    dialogue.visibility_changed.connect(update_visibility)
    journal.visibility_changed.connect(update_visibility)
    rail_map.visibility_changed.connect(update_visibility)
    orders.visibility_changed.connect(update_visibility)
    update_visibility()
    redraw()
    open_requested_outlook()
    if game.mission.file_ids().is_empty() and not game.mission.handover_discovered():
        hud.message("The café terrace overlooks Records. Select the Scout and pulse to find a voice.", 7.)

func update_visibility():
    drone.show_over_street(not (journal.visible or rail_map.visible or dialogue.visible or orders.visible))
    hud.visible = not drone.expanded and not journal.visible and not rail_map.visible
    hud.squad.visible = not dialogue.visible
    hud.scope.visible = not dialogue.visible and hud.size.y>=550 and hud.size.x>=590
    hud.command_rail.visible = not dialogue.visible
    hud.objective.visible = not dialogue.visible

func redraw():
    hud.redraw()
    survey.sync_caption()
    if journal.visible: journal.refresh_if_changed()

func select_field(i):
    var was_following = game.follow
    game.select(i,false)
    game.follow = was_following

func toggle_scan():
    scan_latched = not scan_latched

func field_scan():
    if survey.scout_selected(): survey.pulse()
    else: toggle_scan()

func scan_visible():
    return not game.orbit.modal_open(game) and (scan_latched or (game.get_window().has_focus() and Input.is_physical_key_pressed(KEY_SPACE)))

func action(parent, words, fn):
    return S.field_button(parent,words,null,fn)

func portrait(id):
    var tex = AtlasTexture.new()
    tex.atlas = preload("res://records/ui/handover-faces.jpg")
    tex.region = Rect2(L.CAST.find(id)*148,0,148,148)
    return tex

func clean(parent):
    for child in parent.get_children():
        parent.remove_child(child)
        child.queue_free()

func talk(id):
    drone.to_squad()
    orders.dismiss()
    game.sound.dialogue(id in L.CAST)
    if id in game.fire.targets.POSTS:
        game.mission.velvet.spot(game.mission)
        if id=="bay_lookout": game.mission.velvet.identify(game.mission)
    var words = game.mission.words(id)
    if id in L.CAST:
        game.mission.record_words(id,words)
        game.people.motion.activity(game.people,str(game.active),"talk")
    elif id=="cabinet" and game.active==2: game.people.motion.activity(game.people,"2","work_panel")
    dialogue.open_for(id,words)

func close_talk():
    if game.speaker!="" and game.people.motion.resting.get(str(game.active)) in ["talk","work_panel"]:
        game.people.motion.resting.erase(str(game.active))
        game.people.motion.still(game.people,str(game.active),game)
    if game.speaker=="cabinet": game.world.streets.cabinet.service.dismiss()
    game.sound.dialogue(false)
    dialogue.hide()
    game.speaker = ""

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

func locate(id, last_sighting = false):
    journal.hide()
    var point: Vector3
    if last_sighting:
        var at = game.mission.sightings.get(id)
        point = Vector3(at[0],at[1],at[2]) if at is Array else game.people.place(L.ANCHORS[id])
    elif game.fire.targets.camera_id(id):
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
    if "--pilot-drone" in OS.get_cmdline_user_args() and game.fire.alive("0"):
        if not game.all_selected and game.active!=0: select_field(0)
        drone.launch()
        return
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--outlook="):
            var wanted=arg.trim_prefix("--outlook=")
            if wanted in L.Records.OUTLOOKS:
                look_across(L.Records.OUTLOOKS[wanted])
                if wanted!="records-staff-door":
                    game.orbit.survey_room="records_door"
                    game.orbit.indoor=1.
                game.camera_at(0.)
                return
            for place in game.L.HARBOUR.data.outlooks:
                if String(place.name).to_lower().replace(" ","-")==wanted:
                    look_across(place.camera)
                    game.camera_at(0.)
                    return

func look_across(view):
    game.orbit.survey_room=""
    game.orbit.records_survey_pitch=view.get("interiorPitch",26.)
    game.follow=false
    game.orbit.survey_bias=view.get("bias",5.)
    game.orbit.survey_sky_tilt=view.get("skyTilt",0.)
    game.orbit.survey_min_distance=view.get("minimumDistance",game.orbit.MIN_DISTANCE)
    game.focus=Vector2(view.focus[0],view.focus[2])
    game.camera_height=view.focus[1]-1.12
    game.pitch=deg_to_rad(view.pitch)
    game.yaw=deg_to_rad(view.yaw)
    game.dist=view.distance
