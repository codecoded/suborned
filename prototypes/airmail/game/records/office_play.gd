extends Node3D

const L = preload("res://records/office_layout.gd")
const Mission = preload("res://records/office_mission.gd")
const Access = preload("res://records/office_access.gd")
const World = preload("res://records/office_set.gd")
const People = preload("res://records/office_people.gd")
const Interface = preload("res://records/office_ui.gd")
var save_slot = "user://civic-velvet-quay-v1.json" if "--quay-encounter" in OS.get_cmdline_user_args() else "user://civic-handover-v1.json"
var nav = L.new()
var mission = Mission.new()
var observations = preload("res://records/field_observations.gd").new()
var world = World.new()
var people = People.new()
var runner = preload("res://records/office_runner.gd").new()
var ui = Interface.new()
var fire=preload("res://records/combat/cell_fire.gd").new()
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
var docket
var markers = preload("res://records/ui/street_markers.gd").new()
var sound = preload("res://records/audio/harbour_audio.gd").new()
var closing = false

func _ready():
    running_test = "--office-test" in OS.get_cmdline_user_args()
    var street_benchmark = "--street-benchmark" in OS.get_cmdline_user_args()
    var benchmark = "--quay-benchmark" in OS.get_cmdline_user_args() or street_benchmark
    reviewing = reviewing or benchmark or "--office-review" in OS.get_cmdline_user_args()
    world.layout = nav
    add_child(world)
    add_child(people)
    people.traffic = world.traffic
    people.setup(nav)
    add_child(street_reflections)
    street_reflections.setup(self,world.street_surfaces)
    runner.setup(world,people,mission)
    add_child(runner)
    people.machine = runner
    fire.setup(self)
    observations.game = self
    profiles.setup(people)
    get_window().focus_exited.connect(orbit.reset)
    add_child(camera)
    camera.current = true
    camera.near = L.HARBOUR.data.lens.near
    camera.far = L.HARBOUR.data.lens.far
    camera.fov = L.HARBOUR.data.lens.fov
    ring = make_ring(.46,Color("#ffd176"))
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
    markers.setup(self)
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
    var web_arrival = OS.has_feature("web") and "--prepare-graphics" in OS.get_cmdline_user_args()
    if not web_arrival: fire.effects.bursts.warm(self)
    if OS.has_feature("web") and not web_arrival: RenderingServer.frame_post_draw.connect(preload("res://records/harbour_graphics.gd").notify_ready, CONNECT_ONE_SHOT)
    add_child(ui)
    ui.setup(self)
    add_child(sound)
    sound.setup(self)
    if not running_test and not reviewing:
        get_tree().auto_accept_quit = false
        get_window().close_requested.connect(leave_office)
    if running_test:
        trial = preload("res://records/office_test.gd").new()
        trial.call_deferred("run",self)
    elif street_benchmark:
        preload("res://records/occupancy_benchmark.gd").run.call_deferred(self)
    elif benchmark:
        preload("res://records/combat/quay_benchmark.gd").run.call_deferred(self)
    elif web_arrival:
        preload("res://records/harbour_graphics.gd").prepare(self)

func silence():
    sound.silence()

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
    if i>=0 and not fire.alive(str(i)): return
    ui.drone.to_squad()
    orbit.reset()
    cancel_talk()
    all_selected = i < 0
    if i >= 0: active = i
    follow = true
    ui.redraw()

func cancel_talk():
    pending = ""
    if ui.root.is_inside_tree(): ui.close_talk()
func location(id):
    if id == "car": return L.ANCHORS.car
    if id in L.Services.SITES: return L.Services.counter(id)
    if id in nav.controls: return nav.controls[id]
    if id in L.Rooms.DOORS: return L.Rooms.DOORS[id]
    return people.point(people.nodes[id])

func move_to(p,level=0,lift=-1):
    cancel_talk()
    if (level==0 and (not nav.clear(p) or not world.traffic.space.pedestrian_step(p,p))) or (level>0 and not nav.levels.contains(p,level)): return false
    var success = false
    for i in 4:
        if i == active or all_selected:
            var id=str(i)
            if not fire.alive(id): continue
            if world.rail.tickets.has(id):
                if world.rail.tickets[id].on>=0: continue
                world.rail.tickets.erase(id)
            var target = p+Vector2((i%2-.5)*1.18,(floori(i/2.)-.5)*1.05) if all_selected else p
            if people.walk(id,target,level,lift,p if all_selected else null) or (all_selected and people.walk(id,p,level,lift,p)):
                observations.cancel(i)
                fire.cut_order(id)
                success=true
    if success:
        destination.position = people.place(p,level)+Vector3.UP*.04
        destination.show()
        save_game()
    return success

func approach(id):
    if fire.wiped(): return
    if not fire.alive(id):
        feedback(fire.targets.name_for(self,id)+" is down.")
        return
    if id in fire.targets.POSTS and not fire.crew.hostile(id): return
    if fire.fighters[str(active)].armed: fire.stow(str(active))
    if id in L.Rooms.DOORS:
        var inside = people.on_ground(str(active)) and nav.rooms.at_room(location(str(active))) == id
        var threshold = L.Rooms.OUTSIDE[id] if inside else L.Rooms.INSIDE[id]
        if move_to(threshold): follow = true
        return
    if id=="cabinet" or id in L.Services.SITES:
        cancel_talk()
        var pad=world.streets.approach_pad(id,active,location(id),nav)
        if people.walk(str(active),pad):
            observations.cancel(active)
            pending=id
            follow=true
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
            observations.cancel(active)
            pending = id
            follow = true
            return
    feedback("The way is blocked. Try the other entrance.")

func attempt_talk():
    if pending == "" or ui.journal.visible or ui.orders.visible: return
    if pending=="records_index": vertical.RecordsPick.consult(self); return
    if not fire.alive(pending): cancel_talk(); return
    var at = people.point(people.nodes[str(active)])
    if not people.on_ground(str(active)) and people.layers[str(active)]!=people.layers.get(pending,0): return
    if absf(people.nodes[str(active)].position.y-people.place(location(pending),people.layers.get(pending,0)).y)>1.85: return
    var room_id = nav.rooms.at_room(location(pending))
    var reach=1.8
    if pending=="cabinet": reach=.42 if active==2 else 1.2
    elif pending in L.Services.SITES: reach=.42
    if at.distance_to(location(pending)) <= reach and (room_id == "" or nav.rooms.at_room(at) == room_id):
        var id = pending
        pending = ""
        people.paths[str(active)] = PackedVector2Array()
        people.aims.erase(str(active))
        people.animate(str(active),"idle")
        if id=="cabinet" and active!=2: people.nodes[str(active)].rotation.y=world.streets.cabinet.service.body.rotation.y+PI
        if id in L.CAST and id not in mission.met:
            mission.discover(id)
            sound.cue("card_new")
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
    if id=="cabinet":
        world.streets.cabinet.service.command(verb)
        ui.talk(id)
    elif mission.act(id,verb,active):
        if verb=="sign_receipt": fire.trail+=1
        ui.close_talk()
        people.motion.interaction(people,active,verb)
        for who in last_goals.keys():
            if mission.targets.has(who): continue
            people.paths[who] = PackedVector2Array()
            people.aims.erase(who)
            people.animate(who,"idle")
            last_goals.erase(who)
        sync_goals()
        ui.redraw()
        save_game()

func sync_access(saved = Access.EMPTY):
    world.streets.cabinet.sync(mission)
    Access.sync(self, saved)

func sync_goals():
    sync_access()
    for id in mission.targets:
        if not fire.alive(id): continue
        var target = mission.targets[id]
        if last_goals.get(id) != target or not people.aims.has(id):
            if people.walk(id,target): last_goals[id] = target
    if mission.phase == "escort" and fire.alive("councillor"):
        people.follow_escort(str(int(mission.escort)))

func advance(dt):
    var before_phase = mission.phase
    var before_leg = mission.leg
    var before_note = mission.note
    var before_shift = mission.shift_passed
    mission.advance(dt)
    runner.advance(dt,people,camera,mission.service_patrol)
    mission.crossing.advance(self,dt)
    world.traffic.advance(dt,mission.clock,people,camera.position,mission.crossing.active_passage())
    if mission.phase == "escort" and people.nodes.councillor.is_visible_in_tree():
        var previous_records = mission.recorded_at.size()
        world.streets.observe(self,people.nodes.councillor.global_position)
        if mission.recorded_at.size() > previous_records:
            sound.cue("camera_click",world.streets.lamps[mission.recorded_at.back()].global_position)
            sound.cue("notice_3")
    sync_goals()
    for id in people.move_actors(dt,self):
        if mission.targets.has(id):
            if id=="guard" and mission.route=="front" and mission.phase=="relay":
                if mission.leg==0: sound.cue("cafe_bell")
            mission.arrived(id)
            last_goals.erase(id)
    people.advance_walkers(dt,mission.clock)
    world.records_hall.animate(self,dt)
    world.rail.advance(mission.clock)
    world.rail.update_passengers(self)
    fire.advance(dt)
    attempt_talk()
    observations.advance(dt)
    world.streets.cabinet.service.advance(self,dt)
    sound.advance(dt)
    if before_phase != mission.phase or before_leg != mission.leg or before_note != mission.note or before_shift != mission.shift_passed:
        if before_shift != mission.shift_passed: sound.cue("handover_chime")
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
        world.official_car.position.z = move_toward(world.official_car.position.z,nav.levels.walk.fixtures.DATA.data.motorStopZ,dt*2.3)
    if mission.route == "dispatch" and mission.phase == "relay" and mission.leg <= 1:
        var carrier = people.nodes.clerk if mission.leg == 0 else people.nodes.porter
        docket.visible = true
        docket.global_transform = carrier.global_transform * Transform3D(Basis(),Vector3(.30,.98,.14))
    elif mission.phase in ["meet","escort"]:
        docket.visible = true
        docket.global_transform = people.nodes.councillor.global_transform * Transform3D(Basis(),Vector3(.30,.98,.14))
    else: docket.hide()
    if mission.phase == "safe": people.nodes.councillor.hide()
    destination.visible = people.aims.has(str(active)) and speaker == ""
    if destination.visible: destination.position = people.place(people.aims[str(active)],int(people.goal_layers.get(str(active),0)))+Vector3.UP*.04
    camera_at(dt)
    markers.update(dt)
    ui.hud.tick()
    if not running_test and not ui.drone.piloting: hover_contact()
    var minute = mission.civil_minute()
    if minute != last_display_minute:
        last_display_minute = minute
        world.set_station_clock(minute)
        ui.redraw()
    elapsed_save += dt
    if elapsed_save >= 5.:
        elapsed_save = 0
        save_game()

func feedback(words):
    if ui.hud.is_inside_tree(): ui.hud.message(words)

func camera_at(dt):
    if not ui.drone.expanded: orbit.update(self,dt)
    if ui.drone.flying: ui.drone.advance(minf(dt,.1))
    profiles.update(self)

func contact_marker(id):
    if id == "councillor" and mission.route == "front" and mission.phase == "meet" and not world.records_hall.inside:
        return L.ANCHORS.public
    return location(id)

func pick(pos,include_cell):
    return world.streets.pick(self,pos,include_cell)

func hover_contact():
    world.streets.hover_contact(self)

func click_street(pos):
    if fire.wiped(): return
    var id=pick(pos,true)
    var target=fire.targets.at_pointer(self,pos,id)
    if (target in fire.targets.POSTS and fire.available(target)) or fire.targets.camera_id(target):
        if fire.selected().any(func(who): return fire.fighters[who].armed): fire.issue(target)
        else: ui.orders.open_target(target,pos)
        return
    if id.is_valid_int(): ui.select_field(int(id))
    elif id!="": ui.orders.commit(id,ui.orders.primary(id)[0])
    elif ui.rail_map.hits_case(self,camera.project_ray_origin(pos),camera.project_ray_normal(pos)):
        ui.rail_map.show()
    elif not vertical.click(self,pos): feedback("Choose a pavement, gallery or lift sign.")

# Finish a drag even when the pointer moves over the journal or a HUD button.
func _input(e):
    if e is InputEventMouseButton and not e.pressed and orbit.button==e.button_index:
        orbit.release(self,e)

func _unhandled_input(e):
    if ui.drone.handle_key(e): get_viewport().set_input_as_handled()
    else: orbit.unhandled(self,e)

func snapshot():
    var positions = {}
    var aims = {}
    for id in people.nodes:
        var at = location(id)
        positions[id] = [at.x,at.y]
    for id in people.aims:
        var at = people.aims[id]
        aims[id] = [at.x,at.y]
    var formation={}
    for id in people.formation:
        if people.aims.has(id): formation[id]=[people.formation[id].x,people.formation[id].y]
    return {"residents":people.lives.save(people),"version":1,"layout":15,"formation":formation,"observations":observations.state(),"combat":fire.state(),"rail":world.rail.save(),"transit":vertical.save(people),"story":mission.state(),"actors":positions,"aims":aims,"active":active,"all":all_selected,
        "camera":[yaw,dist,focus.x,focus.y,follow,pitch,orbit.survey_bias,camera_height]}

func apply_snapshot(data):
    if typeof(data) != TYPE_DICTIONARY or data.get("version") != 1 or not data.has_all(["story","actors","aims","camera","active","all"]): return false
    ui.drone.recall()
    cancel_talk()
    people.motion.clear()
    nav.rooms.entry.reset()
    world.streets.cabinet.service.reset()
    data = Access.migrate(L.Records.migrate_save(data))
    mission.restore(data.story)
    last_goals.clear()
    sync_access(data)
    var previous = int(data.get("layout",1))
    var old_layout = previous < 3
    if old_layout:
        for id in mission.targets:
            mission.targets[id] = nav.migrate_point(mission.targets[id],previous)
    if previous<14:
        for id in mission.targets:
            mission.targets[id]=nav.restore_fixture_goal(mission.targets[id])
    var transit = data.get("transit",{})
    if typeof(transit) != TYPE_DICTIONARY: transit = {}
    if previous<7: transit=vertical.migrate_quay(transit,nav.levels.HEIGHT)
    people.formation.clear()
    vertical.restore_state(people,transit)
    var claimed=[]
    for id in data.actors:
        if not people.nodes.has(id): continue
        var at = Vector2(data.actors[id][0],data.actors[id][1])
        if vertical.restore_ride(people,transit,id,at,previous<8): continue
        if old_layout: at = nav.migrate_point(at,previous)
        elif previous<8: at=nav.restore_walk_point(at,int(people.layers[id]))
        if previous<10 and people.layers[id]==0: at=L.Services.restore_foot(nav,at)
        if previous<12 and people.layers[id]==0: at=nav.restore_crossing(at,previous)
        if people.layers[id]==0 and fire.crew.present(id):
            if previous<13 and id=="waitress" and at.distance_to(Vector2(-75.65,-16.))<.12: at=L.ANCHORS.waitress
            at=people.safe_spawn(at,claimed)
            claimed.append(at)
        people.nodes[id].position = people.place(at,int(people.layers[id]))
    for id in data.aims:
        if not people.nodes.has(id) or people.trips.has(id): continue
        var aim = Vector2(data.aims[id][0],data.aims[id][1])
        var floor_level=int(transit.get("goals",{}).get(id,0))
        if old_layout: aim=nav.migrate_point(aim,previous)
        elif previous<8: aim=nav.restore_walk_point(aim,floor_level)
        if previous<10 and floor_level==0: aim=L.Services.restore_foot(nav,aim)
        if previous<12 and floor_level==0: aim=nav.restore_crossing(aim,previous)
        if floor_level==0: aim=nav.restore_fixture_goal(aim)
        var centre=data.get("formation",{}).get(id)
        people.walk(id,aim,floor_level,-1,L.point(centre) if centre is Array and centre.size()==2 else null)
    world.rail.restore(self,data.get("rail",{}))
    active = clampi(int(data.active),0,3)
    all_selected = data.all
    orbit.restore_view(self,data.camera)
    fire.restore(data.get("combat",{}))
    people.lives.restore(people,data.get("residents",{}),mission.clock)
    observations.restore(data.get("observations",{}))
    sound.reset_observation()
    return true

func save_game():
    if running_test or reviewing or fire.crew.street_demo: return
    var f = FileAccess.open(save_slot+".tmp",FileAccess.WRITE)
    if f == null: return
    f.store_string(JSON.stringify(snapshot()))
    f.close()
    DirAccess.rename_absolute(save_slot+".tmp",save_slot)

func restore_game():
    if fire.crew.street_demo:
        fire.crew.quay_start()
        return
    if FileAccess.file_exists(save_slot) and apply_snapshot(JSON.parse_string(FileAccess.get_file_as_string(save_slot))): return
    if "--quay-encounter" in OS.get_cmdline_user_args(): fire.crew.quay_start()
func new_shift():
    silence()
    if not fire.crew.street_demo and FileAccess.file_exists(save_slot): DirAccess.remove_absolute(save_slot)
    get_tree().reload_current_scene()
