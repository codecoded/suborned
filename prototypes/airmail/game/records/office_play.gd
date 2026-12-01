extends Node3D

const L = preload("res://records/office_layout.gd")
const Mission = preload("res://records/office_mission.gd")
const World = preload("res://records/office_set.gd")
const People = preload("res://records/office_people.gd")
const Interface = preload("res://records/office_ui.gd")
const SAVE = "user://civic-handover-v1.json"
var nav = L.new()
var mission = Mission.new()
var world = World.new()
var people = People.new()
var runner = preload("res://records/office_runner.gd").new()
var ui = Interface.new()
var camera = Camera3D.new()
var focus = Vector2(L.HARBOUR.data.focus[0],L.HARBOUR.data.focus[2])
var yaw = deg_to_rad(L.HARBOUR.data.opening.yaw)
var pitch = deg_to_rad(L.HARBOUR.data.opening.pitch)
var dist = float(L.HARBOUR.data.opening.distance)
var follow = true
var camera_height = 0.
var vertical = preload("res://roadkit/operations.gd").new()
var active = 1
var all_selected = true
var pending = ""
var speaker = ""
var orbit = preload("res://records/office_orbit.gd").new()
var profiles = preload("res://records/office_profiles.gd").new()
var ring
var destination
var hover = Label3D.new()
var running_test = false
var reviewing = false
var street_reflections = preload("res://records/harbour_street_reflection.gd").new()
var trial
var elapsed_save = 0.
var last_display_minute = -1
var last_goals = {}
var notice = ""
var notice_left = 0.
var docket
var contact_tags = {}
var room_tone = AudioStreamPlayer.new()
var chime = AudioStreamPlayer.new()
var closing = false

func _ready():
    running_test = "--office-test" in OS.get_cmdline_user_args()
    reviewing = reviewing or "--office-review" in OS.get_cmdline_user_args()
    world.layout = nav
    add_child(world)
    add_child(people)
    people.setup(nav)
    add_child(street_reflections)
    street_reflections.setup(self,world.street_surfaces)
    runner.setup(world,people,mission)
    add_child(runner)
    people.machine = runner
    people.traffic = world.traffic
    profiles.setup(people)
    get_window().focus_exited.connect(orbit.reset)
    add_child(camera)
    camera.current = true
    camera.near = L.HARBOUR.data.lens.near
    camera.far = L.HARBOUR.data.lens.far
    camera.fov = L.HARBOUR.data.lens.fov
    ring = make_ring(.46,Color("#5ae4ca"))
    destination = make_ring(.30,Color("#eec16a"))
    destination.hide()
    add_child(hover)
    hover.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    hover.pixel_size = .009
    hover.font_size = 35
    hover.outline_size = 5
    hover.modulate = Color("#ffedc0")
    hover.hide()
    var folder = BoxMesh.new()
    folder.size = Vector3(.26,.30,.048)
    docket = world.model(self,folder,Vector3.ZERO,Vector3.ONE,0,world.paint("blue_copy","#76c5d0",.12,.58))
    for id in ["waitress","clerk","driver","councillor"]:
        var tag = Label3D.new()
        tag.text = {"waitress":"Inez","clerk":"Dispatch","driver":"Driver","councillor":"Popovic"}[id]
        tag.font_size = 32
        tag.pixel_size = .0095
        tag.outline_size = 5
        tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        tag.modulate = Color("#fff0c9")
        add_child(tag)
        contact_tags[id] = tag
    if not running_test and not reviewing: restore_game()
    if reviewing:
        for arg in OS.get_cmdline_user_args():
            if not arg.begins_with("--floor-view="): continue
            for site in world.FLOOR_LIGHT.data.probes:
                if site.name==arg.trim_prefix("--floor-view="):
                    follow=false
                    focus=Vector2(site.at[0],site.at[2])
                    camera_height=site.at[1]
                    dist=21.
                    yaw=deg_to_rad(25.)
                    pitch=deg_to_rad(22.05)
    camera_at(1.)
    add_child(ui)
    ui.setup(self)
    if not running_test:
        room_tone.stream = preload("res://assets/yard_ambience.wav")
        room_tone.volume_db = -19.
        add_child(room_tone)
        room_tone.play()
        chime.stream = preload("res://assets/yard_cafe_bell.wav")
        chime.volume_db = -14.
        add_child(chime)
        if not reviewing:
            get_tree().auto_accept_quit = false
            get_window().close_requested.connect(leave_office)
    else:
        room_tone.free()
        chime.free()
    if running_test:
        trial = preload("res://records/office_test.gd").new()
        trial.call_deferred("run",self)

func silence():
    for player in [room_tone,chime]:
        if is_instance_valid(player):
            player.stop()
            player.stream = null

func leave_office():
    if closing: return
    closing = true
    save_game()
    set_process(false)
    set_process_unhandled_input(false)
    silence()
    await get_tree().create_timer(.16,true,false,true).timeout
    get_tree().quit()

func make_ring(radius,colour):
    var m = TorusMesh.new()
    m.inner_radius = radius-.035
    m.outer_radius = radius+.035
    m.rings = 36
    m.ring_segments = 4
    var mat = StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = colour
    var n = world.model(self,m,Vector3.ZERO,Vector3(1,.32,1),0,mat)
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return n

func select(i, _shift):
    all_selected = i < 0
    if i >= 0: active = i
    follow = true
    cancel_talk()
    ui.redraw()

func cancel_talk():
    pending = ""
    if ui.root.is_inside_tree(): ui.close_talk()

func location(id):
    if id == "car": return L.ANCHORS.car
    if id in nav.controls: return nav.controls[id]
    if id in L.Rooms.DOORS: return L.Rooms.DOORS[id]
    return people.point(people.nodes[id])

func move_to(p,level=0,lift=-1):
    cancel_talk()
    if (level==0 and not nav.clear(p)) or (level>0 and not nav.levels.contains(p,level)): return false
    var success = false
    for i in 4:
        if i == active or all_selected:
            var id=str(i)
            if world.rail.tickets.has(id):
                if world.rail.tickets[id].on>=0: continue
                world.rail.tickets.erase(id)
            var target = p+Vector2((i%2-.5)*1.18,(floori(i/2.)-.5)*1.05) if all_selected else p
            if people.walk(str(i),target,level,lift) or (all_selected and people.walk(str(i),p,level,lift)): success = true
    if success:
        destination.position = people.place(p,level)+Vector3.UP*.04
        destination.show()
        save_game()
    return success

func approach(id):
    if id in L.Rooms.DOORS:
        var inside = people.on_ground(str(active)) and nav.rooms.at_room(location(str(active))) == id
        var threshold = L.Rooms.OUTSIDE[id] if inside else L.Rooms.INSIDE[id]
        if move_to(threshold): follow = true
        return
    if id != "car" and not people.nodes.has(id) and id not in nav.controls: return
    cancel_talk()
    var who = people.point(people.nodes[str(active)])
    var target = location(id)
    var candidates = [target+(who-target).normalized()*.95]
    for i in 8: candidates.append(target+Vector2.RIGHT.rotated(i*PI*.25)*1.1)
    var room_id = nav.rooms.at_room(target)
    for p in candidates:
        if room_id != "" and nav.rooms.at_room(p) != room_id: continue
        if people.walk(str(active),p,int(people.layers.get(id,0))):
            pending = id
            follow = true
            return
    feedback("The way is blocked. Try the other entrance.")

func attempt_talk():
    if pending == "": return
    var at = people.point(people.nodes[str(active)])
    if not people.on_ground(str(active)) and people.layers[str(active)]!=people.layers.get(pending,0): return
    if absf(people.nodes[str(active)].position.y-people.place(location(pending),people.layers.get(pending,0)).y)>1.85: return
    var room_id = nav.rooms.at_room(location(pending))
    if at.distance_to(location(pending)) <= 1.8 and (room_id == "" or nav.rooms.at_room(at) == room_id):
        var id = pending
        pending = ""
        people.paths[str(active)] = PackedVector2Array()
        people.aims.erase(str(active))
        people.animate(str(active),"idle")
        if id in L.CAST: mission.discover(id)
        speaker = id
        ui.talk(id)
        save_game()
    elif not people.aims.has(str(active)):
        var id = pending
        approach(id)

func choose(id,verb):
    if speaker != id or people.point(people.nodes[str(active)]).distance_to(location(id)) > 2.05:
        ui.close_talk()
        approach(id)
        return
    if id in nav.controls and active != 2:
        select(2,false)
        approach(id)
        return
    if verb == "leave" and (not people.on_ground("councillor") or location("councillor").distance_to(L.ANCHORS.car) > 2.55):
        feedback("Popovic is still on foot. Bring his escort over to the car.")
        ui.close_talk()
        return
    if mission.act(id,verb,active):
        ui.close_talk()
        last_goals.clear()
        sync_goals()
        ui.redraw()
        save_game()

func sync_access():
    var motor_open = mission.route in ["dispatch","driver"] and mission.leg >= 2
    nav.open_motor_gate(motor_open)
    var admit = mission.phase == "safe" or (mission.route == "front" and mission.heard_from.has("guard"))
    if nav.reading_open != admit:
        nav.open_reading_room(admit)
        world.admission_sign.text = "READING ROOM OPEN" if admit else "BY APPOINTMENT"

func sync_goals():
    sync_access()
    for id in mission.targets:
        var target = mission.targets[id]
        if last_goals.get(id) != target or not people.aims.has(id):
            if people.walk(id,target): last_goals[id] = target
    if mission.phase == "escort":
        var anchor = people.point(people.nodes[str(int(mission.escort))])
        var at = location("councillor")
        if anchor.distance_squared_to(L.ANCHORS.car) < 5.75:
            anchor = L.ANCHORS.car
        var escort_id = str(int(mission.escort))
        var floor_level = int(people.layers[escort_id])
        if people.trips.has(escort_id): return
        if (anchor.distance_to(at)>1.5 or people.layers.councillor!=floor_level) and (not people.aims.has("councillor") or people.aims.councillor.distance_to(anchor)>1.1 or people.goal_layers.get("councillor",0)!=floor_level):
            people.walk("councillor",anchor,floor_level)

func advance(dt):
    var before_phase = mission.phase
    var before_note = mission.note
    var before_shift = mission.shift_passed
    mission.advance(dt)
    runner.advance(dt,people,camera,mission.service_patrol)
    world.traffic.advance(dt,mission.clock,people,camera.position)
    if mission.phase == "escort" and people.on_ground("councillor"):
        world.streets.observe(nav,mission,location("councillor"))
    sync_goals()
    for id in people.move_actors(dt):
        if mission.targets.has(id):
            mission.arrived(id)
            last_goals.erase(id)
    world.rail.advance(mission.clock)
    world.rail.update_passengers(self)
    attempt_talk()
    if before_phase != mission.phase or before_note != mission.note or before_shift != mission.shift_passed:
        if not running_test and (before_shift != mission.shift_passed or mission.phase == "meet"): chime.play()
        if speaker != "": ui.talk(speaker)
        ui.redraw()
        save_game()

func _process(dt):
    if not is_node_ready(): return
    if not running_test: advance(minf(dt,.25))
    people.update_crowd(dt,mission.clock)
    world.street_time(mission.clock)
    for id in world.streets.lamps: world.streets.lamps[id].visible = not mission.held.get(id,false)
    if nav.gate_open:
        world.motor_gate.rotation.z = move_toward(world.motor_gate.rotation.z,1.42,dt*.89)
        world.official_car.position.z = move_toward(world.official_car.position.z,-15.65,dt*2.3)
    if mission.route == "dispatch" and mission.phase == "relay" and mission.leg <= 1:
        var carrier = people.nodes.clerk if mission.leg == 0 else people.nodes.porter
        docket.visible = true
        docket.global_transform = carrier.global_transform * Transform3D(Basis(),Vector3(.30,.98,.14))
    elif mission.phase in ["meet","escort"]:
        docket.visible = true
        docket.global_transform = people.nodes.councillor.global_transform * Transform3D(Basis(),Vector3(.30,.98,.14))
    else: docket.hide()
    for id in contact_tags:
        var tag = contact_tags[id]
        tag.visible = speaker == "" and ((id=="councillor" and mission.phase=="meet") or
            (mission.phase=="open" and id in ["waitress","clerk","driver"] and id not in mission.met))
        tag.position = people.place(contact_marker(id))+Vector3.UP*2.22
    if mission.phase == "safe": people.nodes.councillor.hide()
    ring.position = people.nodes[str(active)].position+Vector3.UP*.048
    destination.visible = not pending and people.aims.has(str(active)) and speaker == ""
    if destination.visible: destination.position = people.place(people.aims[str(active)],int(people.goal_layers.get(str(active),0)))+Vector3.UP*.04
    camera_at(dt)
    if not running_test: hover_contact()
    var minute = mission.civil_minute()
    if minute != last_display_minute:
        last_display_minute = minute
        world.set_station_clock(minute)
        ui.redraw()
    elapsed_save += dt
    if elapsed_save >= 5.:
        elapsed_save = 0
        save_game()
    if notice_left > 0:
        notice_left -= dt
        ui.ticker.text = notice
        if notice_left <= 0: ui.redraw()

func feedback(words):
    notice = words
    notice_left = 3.5
    ui.ticker.text = words

func camera_at(dt):
    orbit.update(self,dt)
    profiles.update(self)

func contact_marker(id):
    if id == "councillor" and mission.route == "front" and mission.phase == "meet" and not world.reading_room.visible:
        return L.ANCHORS.public
    return location(id)

func pick(pos,include_cell):
    var nearest = ""
    var best = INF
    var cover=world.infrastructure.hit(camera.project_ray_origin(pos),camera.project_ray_normal(pos))
    for id in people.nodes.keys()+["car"]+nav.controls.keys()+L.Rooms.DOORS.keys():
        if id.is_valid_int() and not include_cell: continue
        if id == "councillor" and mission.phase == "safe": continue
        var world_pos = people.nodes[id].position if id in people.nodes and contact_marker(id)==location(id) else people.place(contact_marker(id))
        if not id.is_valid_int() and cover!=null and camera.global_position.distance_to(world_pos+Vector3.UP)>cover[2]+1.8: continue
        if camera.is_position_behind(world_pos): continue
        var a = camera.unproject_position(world_pos+Vector3.UP*.15)
        var b = camera.unproject_position(world_pos+Vector3.UP*(1.8 if id != "car" else 1.2))
        var distance = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,a,b))
        if distance < clampf(a.distance_to(b)*.25,11.,34.) and distance < best:
            nearest = id
            best = distance
    return nearest

func hover_contact():
    if orbit.dragged or ui.dialogue.visible or ui.journal.visible or get_viewport().gui_get_hovered_control() != null:
        hover.hide()
        return
    var id = pick(get_viewport().get_mouse_position(),true)
    if id=="" and vertical.hover_lift(self): return
    hover.visible = id != ""
    if hover.visible:
        hover.position = (people.nodes[id].position if id in people.nodes else people.place(location(id)))+Vector3.UP*2.12
        if id in L.Rooms.DOORS:
            hover.text = ("Leave " if nav.rooms.at_room(location(str(active))) == id else "Enter ") + L.Rooms.TITLES[id]
            return
        hover.text = L.CREW[int(id)] if id.is_valid_int() else ("Getaway car" if id=="car" else mission.name_of(id))

func click_street(pos):
    var id=pick(pos,true)
    if id.is_valid_int(): select(int(id),false)
    elif id!="": approach(id)
    elif ui.rail_map.hits_case(self,camera.project_ray_origin(pos),camera.project_ray_normal(pos)):
        ui.rail_map.show()
    elif not vertical.click(self,pos): feedback("Choose a pavement, gallery or lift sign.")

# Finish a drag even when the pointer moves over the journal or a HUD button.
func _input(e):
    if e is InputEventMouseButton and not e.pressed and orbit.button==e.button_index:
        orbit.release(self,e)

func _unhandled_input(e):
    if ui.rail_map.visible:
        if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
            ui.rail_map.hide()
        get_viewport().set_input_as_handled()
        return
    if e is InputEventMouseButton and e.pressed:
        if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]: orbit.press(e)
        elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            # Mouse wheel drivers without a precision delta report zero for a notch.
            var amount = absf(e.factor) if e.factor != 0. else 1.
            orbit.scroll(self,-amount if e.button_index==MOUSE_BUTTON_WHEEL_UP else amount)
    elif e is InputEventMouseMotion: orbit.motion(self,e)
    elif e is InputEventPanGesture: orbit.scroll(self,e.delta.y)
    elif e is InputEventMagnifyGesture: orbit.pinch(self,e.factor)
    elif e is InputEventKey and e.pressed and not e.echo:
        match e.keycode:
            KEY_1,KEY_2,KEY_3,KEY_4: select(e.keycode-KEY_1,false)
            KEY_0: select(-1,false)
            KEY_J: ui.toggle_journal()
            KEY_ESCAPE: cancel_talk(); ui.journal.hide()
            KEY_F: follow = true

func snapshot():
    var positions = {}
    var aims = {}
    for id in people.nodes:
        var at = location(id)
        positions[id] = [at.x,at.y]
    for id in people.aims:
        var at = people.aims[id]
        aims[id] = [at.x,at.y]
    return {"version":1,"layout":7,"rail":world.rail.save(),"transit":vertical.save(people),"story":mission.state(),"actors":positions,"aims":aims,"active":active,"all":all_selected,
        "camera":[yaw,dist,focus.x,focus.y,follow,pitch]}

func apply_snapshot(data):
    if typeof(data) != TYPE_DICTIONARY or data.get("version") != 1 or not data.has_all(["story","actors","aims","camera","active","all"]): return false
    mission.restore(data.story)
    sync_access()
    var previous = int(data.get("layout",1))
    var old_layout = previous < 3
    if old_layout:
        for id in mission.targets:
            mission.targets[id] = migrate_point(mission.targets[id],previous)
    var transit = data.get("transit",{})
    if typeof(transit) != TYPE_DICTIONARY: transit = {}
    if previous<7: transit=vertical.migrate_quay(transit,nav.levels.HEIGHT)
    vertical.restore_state(people,transit)
    for id in data.actors:
        if not people.nodes.has(id): continue
        var at = Vector2(data.actors[id][0],data.actors[id][1])
        if previous<5 and transit.get("rides",{}).has(id):
            var old=transit.rides[id]
            var i=int(old.lift)
            if i>=0 and i<nav.levels.lifts.size():
                at=nav.levels.lifts[i].at if old.stage=="riding" else nav.levels.sill(i,int(old.source))
        if vertical.restore_ride(people,transit,id,at,previous<7): continue
        if old_layout: at = migrate_point(at,previous)
        elif previous<7: at=nav.levels.walk.nearest(at,int(people.layers[id]))
        people.nodes[id].position = people.place(at,int(people.layers[id]))
    for id in data.aims:
        if not people.nodes.has(id) or people.trips.has(id): continue
        var aim = Vector2(data.aims[id][0],data.aims[id][1])
        var floor_level=int(transit.get("goals",{}).get(id,0))
        if old_layout: aim=migrate_point(aim,previous)
        elif previous<7: aim=nav.levels.walk.nearest(aim,floor_level)
        people.walk(id,aim,floor_level)
    world.rail.restore(self,data.get("rail",{}))
    active = clampi(int(data.active),0,3)
    all_selected = data.all
    yaw = data.camera[0]
    dist = data.camera[1]
    focus = Vector2(data.camera[2],data.camera[3])
    follow = data.camera[4]
    pitch = clampf(data.camera[5],deg_to_rad(12.),deg_to_rad(58.)) if data.camera.size()>5 else deg_to_rad(22.05)
    orbit.reset()
    return true

func migrate_point(at: Vector2, version: int) -> Vector2:
    const PREVIOUS = {"clerk":Vector2(-10.1,-8.7),"porter":Vector2(9.6,-12.2),
        "side":Vector2(11.4,-8.0),"late":Vector2(-10.8,-12.2)}
    const FORECOURT = {"waitress":Vector2(-10.6,4.3),"cafe_call":Vector2(-9.45,4.3),"clerk":Vector2(-14.65,-9.),
        "porter":Vector2(15.,-19.2),"driver":Vector2(13.7,.8),"car":Vector2(-1.8,9.5),"side":Vector2(14.45,-9.3),"late":Vector2(-14.3,-23.)}
    for key in FORECOURT:
        if at.distance_squared_to(FORECOURT[key]) < .012: return L.ANCHORS[key]
    if version > 1: return nav.restore_point(at)
    for key in PREVIOUS:
        if at.distance_squared_to(PREVIOUS[key]) < .01: return L.ANCHORS[key]
    return nav.restore_point(at)

func save_game():
    if running_test or reviewing: return
    var f = FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
    if f == null: return
    f.store_string(JSON.stringify(snapshot()))
    f.close()
    DirAccess.rename_absolute(SAVE+".tmp",SAVE)

func restore_game():
    if FileAccess.file_exists(SAVE): apply_snapshot(JSON.parse_string(FileAccess.get_file_as_string(SAVE)))

func new_shift():
    silence()
    if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(SAVE)
    get_tree().reload_current_scene()
