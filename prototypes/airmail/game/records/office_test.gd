extends RefCounted

# Runs in a real scene via -- --office-test. Drives the same approach, dialogue,
# movement, meeting and pickup functions as a player. The three runs have fresh state.
var errors = []
var g
var opening_residents={}
func expect(ok, description):
    if not ok: errors.append(description)

func until(check, label):
    for i in 2000:
        if check.call(): return true
        g.advance(.1)
    errors.append(label)
    return false

func talk(who,verb):
    g.approach(who)
    if not until(func(): return g.speaker == who,"Cannot reach "+who): return false
    if not g.mission.choices(who,g.active).any(func(c): return c[0] == verb):
        errors.append("Missing choice "+who+" "+verb)
        return false
    g.choose(who,verb)
    if who=="cabinet": return until(func(): return g.world.streets.cabinet.service.pending_verb=="","Tech makes contact with "+verb)
    return true

func reset():
    g.people.motion.clear()
    g.nav.rooms.entry.reset()
    g.mission = g.Mission.new()
    g.observations.restore({})
    g.sound.reset_observation()
    g.last_goals.clear()
    g.vertical.restore_state(g.people,{})
    g.nav.open_motor_gate(false)
    g.cancel_talk()
    g.active = 1
    g.all_selected = false
    g.fire.restore({})
    g.people.pavement.requests.clear()
    g.people.lives.restore(g.people,opening_residents,g.mission.clock)
    for key in g.people.nodes:
        var at = g.L.START[int(key)] if key.is_valid_int() else g.L.ANCHORS.get(key,g.fire.targets.POSTS.get(key))
        g.people.nodes[key].position = g.people.place(at)
        g.people.paths[key] = PackedVector2Array()
        g.people.aims.erase(key)
    g.sync_access()

func visit_room(id):
    g.approach(id)
    until(func(): return not g.people.aims.has("1"),"Approach to "+id)
    expect(g.nav.rooms.at_room(g.location("1")) == id,"Enter "+id)
    var actual = g.location("1")
    var saved = JSON.parse_string(JSON.stringify(g.snapshot()))
    reset()
    expect(g.apply_snapshot(saved) and g.location("1").distance_to(actual)<.03,"Restore inside "+id)
    g.approach(id)
    until(func(): return not g.people.aims.has("1"),"Exit from "+id)
    expect(g.nav.rooms.at_room(g.location("1")) == "","Leave "+id)

func doors_and_panels():
    for id in g.L.Rooms.DOORS:
        visit_room(id)
    g.select(-1,false)
    g.approach("dispatch_door")
    until(func(): return g.people.aims.is_empty(),"Cell's walk to dispatch")
    for i in 4: expect(g.nav.rooms.at_room(g.location(str(i)))=="dispatch_door","Cell member in dispatch "+str(i))
    g.approach("dispatch_door")
    until(func(): return g.people.aims.is_empty(),"Cell leaving dispatch")
    for i in 4: expect(g.nav.rooms.at_room(g.location(str(i)))=="","Cell member left dispatch "+str(i))
    g.select(1,false)
    var cabinet=g.world.streets.cabinet
    var casting=g.world.harbour.get_node("Records control cabinet")
    var close=casting.get_node("ControlNear")
    var play=casting.get_node("ControlPlay")
    var middle=cabinet.bounds.get_center()
    expect(close.custom_aabb==play.custom_aabb and close.visibility_range_end==play.visibility_range_begin and close.mesh.get_surface_count()==1 and play.mesh.get_surface_count()==1,"One opaque cabinet tier at either distance")
    expect(g.nav.clear(g.location("cabinet")) and not g.nav.clear(Vector2(middle.x,middle.z)),"Walkable operator pad and solid relay bank")
    var camera_before=g.camera.transform
    g.camera.look_at_from_position(Vector3(-21.55,2.0,-10.35),middle,Vector3.UP)
    expect(g.pick(g.camera.unproject_position(middle),false)=="cabinet","Select the physical cabinet from Orbit Walk")
    g.camera.transform=camera_before
    expect(not g.mission.act("cabinet","lamps_off",1) and not g.mission.act("bay_panel","lamps_off",2),"Only the Tech at Records can switch its entrance lamps")
    g.approach("cabinet")
    if not until(func(): return g.speaker=="cabinet","Control cabinet access"): return
    var service=cabinet.service
    expect(service.progress==0. and not service.racks[0].visible,"The cabinet stays latched for another agent")
    g.choose("cabinet","tech")
    expect(g.active==2,"Tech call")
    until(func(): return g.speaker=="cabinet","Tech at cabinet")
    g.choose("cabinet","hold")
    expect(not g.mission.held.get("cabinet",false),"Request waits for the Tech's hand")
    until(func(): return g.mission.held.get("cabinet",false),"Camera selector makes contact")
    expect(service.angle < -2.2 and service.racks[0].visible and service.operator.active,"Door, rack and rig open together")
    expect(g.nav.clear(g.location("2")) and service.flashing>0.,"Operating stance stays on pavement and camera replies")
    expect(g.mission.held.get("cabinet",false),"Hold entrance picture")
    g.world.streets.observe(g,g.people.place(g.L.ANCHORS.public))
    expect("cabinet" not in g.mission.recorded_at,"Held picture")
    expect(talk("cabinet","lamps_off") and not g.mission.entrance_lamps_on and g.mission.held.cabinet,"Independent entrance relays")
    expect(cabinet.receivers.size()>=4 and cabinet.receivers.all(func(s): return s.get_shader_parameter("lamp_power")==0.),"Canopy, wall lanterns and baked spill extinguish")
    var older=g.mission.state()
    older.erase("entrance_lamps_on")
    var previous=g.Mission.new()
    previous.restore(older)
    expect(previous.entrance_lamps_on,"Older saves start with entrance lamps on")
    expect(talk("cabinet","work_order") and g.mission.service_patrol,"Patrol's dispatch order")
    var saved = JSON.parse_string(JSON.stringify(g.snapshot()))
    reset()
    expect(g.apply_snapshot(saved) and g.mission.held.get("cabinet",false) and g.mission.service_patrol and not g.mission.entrance_lamps_on,"Restore camera, lamps and patrol")
    expect(talk("cabinet","restore") and not g.mission.held.cabinet,"Restore picture")
    g.world.streets.observe(g,g.people.place(g.L.ANCHORS.public))
    expect("cabinet" in g.mission.recorded_at,"Public door observation")
    expect(talk("cabinet","lamps_on") and g.mission.entrance_lamps_on and cabinet.receivers.all(func(s): return s.get_shader_parameter("lamp_power")==1.),"Relight Records without interrupting the feed")
    g.choose("cabinet","lamps_off")
    g.ui.close_talk()
    until(func(): return service.progress==0.,"Door returns to latch")
    expect(g.mission.entrance_lamps_on and not service.racks[0].visible and not service.operator.active,"Leaving interrupts an unthrown switch and releases the rig")
    for panel in ["bay_panel","square_panel"]:
        expect(talk(panel,"hold") and talk(panel,"restore"),"Work "+panel)
    expect(not g.nav.clear(Vector2(-26.5,-14)) and g.nav.clear(Vector2(-26.5,-10)),"Cross Orbit Walk at the studs")
    expect(g.L.ANCHORS.public.distance_to(g.L.Rooms.CAFE_DOOR)>70.,"Separate civic plots")
    print("OFFICE ROOM AND CIRCUIT CHECKS ",errors)

func fountain():
    var original = g.world.harbour.get_node_or_null("Atom Fountain")
    expect(original!=null,"Civic Records must place the original atom fountain")
    if not original: return
    var play = original.get_node_or_null("BodyPlay") as MeshInstance3D
    var close = original.get_node_or_null("BodyNear") as MeshInstance3D
    var jets = original.get_node_or_null("Streams") as MeshInstance3D
    expect(play!=null and close!=null and jets!=null,"Atom fountain body tiers and jets")
    if not play or not close or not jets: return
    expect(is_equal_approx(play.visibility_range_begin,close.visibility_range_end) and play.visibility_range_begin>0.,
        "The authored body tiers must meet at one distance")
    expect(play.mesh.get_surface_count()==1 and jets.mesh.get_surface_count()==1,"Merged shell and jet draws")
    var tags = {}
    for uv in play.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]: tags[roundi(uv.x)]=true
    expect(tags.has(10) and tags.has(18) and tags.has(26),"All three gold orbits retain their motion tags")
    expect(absf(play.get_aabb().size.x-6.6)<.02 and not g.nav.clear(Vector2(original.position.x,original.position.z)),
        "Original 6.6 metre basin occupies the blocked fountain footprint")

func press_key(code, pressed):
    var event = InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func camera_controls():
    var original_distance = g.dist
    g.dist = 30.
    var wheel = InputEventMouseButton.new()
    wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
    wheel.pressed = true
    wheel.factor = .03 # One CSS pixel on the Web export.
    for i in 60: g._unhandled_input(wheel)
    var after_scroll = g.dist
    expect(after_scroll > 31.4 and after_scroll < 31.7, "Fine trackpad scroll travels about five percent")
    wheel.pressed = false
    g._unhandled_input(wheel)
    expect(g.dist == after_scroll, "Wheel release adds no zoom")
    var swipe = InputEventPanGesture.new()
    swipe.delta = Vector2(0., -1.8)
    g._unhandled_input(swipe)
    expect(is_equal_approx(g.dist, 30.), "One native swipe reverses sixty small wheel events")
    swipe.delta = Vector2(4., 0.)
    g._unhandled_input(swipe)
    expect(is_equal_approx(g.dist, 30.), "Horizontal scroll leaves framing alone")
    wheel.pressed = true
    wheel.factor = 0.
    g._unhandled_input(wheel)
    expect(g.dist > 30., "A wheel without precision data still zooms")
    wheel.button_index = MOUSE_BUTTON_WHEEL_UP
    g._unhandled_input(wheel)
    var pinch = InputEventMagnifyGesture.new()
    pinch.factor = 1.21
    g._unhandled_input(pinch)
    expect(is_equal_approx(g.dist, 30. / 1.1), "Pinch uses half of the logarithmic finger travel")
    g.ui.journal.show()
    g._unhandled_input(pinch)
    g.ui.journal.hide()
    expect(is_equal_approx(g.dist, 30. / 1.1), "Reading the journal holds the camera")
    for limit in [11., 85.]:
        swipe.delta.y = -10000. if limit < 30. else 10000.
        g._unhandled_input(swipe)
        expect(is_equal_approx(g.dist, limit), "Zoom limit "+str(limit))
    g.dist = original_distance
    for pair in [[KEY_W, Vector2.UP], [KEY_A, Vector2.LEFT], [KEY_S, Vector2.DOWN], [KEY_D, Vector2.RIGHT]]:
        press_key(pair[0], true)
        expect(g.orbit.keyboard_pan() == pair[1], "Pan with "+OS.get_keycode_string(pair[0]))
        press_key(pair[0], false)
    press_key(KEY_W, true)
    press_key(KEY_UP, true)
    press_key(KEY_D, true)
    expect(g.orbit.keyboard_pan().is_equal_approx(Vector2(1., -1.).normalized()), "Mixed pan bindings share one diagonal speed")
    for key in [KEY_D, KEY_UP, KEY_W]: press_key(key, false)
    expect(g.orbit.keyboard_pan() == Vector2.ZERO, "Releasing pan keys stops travel")

func entrance_fittings():
    var kit=preload("res://records/entrance_fittings.gd")
    for id in kit.LAYOUT.data:
        var site=kit.LAYOUT.data[id]
        var frontage=g.world.harbour.get_node(NodePath(id))
        var near=frontage.get_node(NodePath(site.part+"Near"))
        var far=frontage.get_node(NodePath(site.part+"Far"))
        expect(near.mesh.get_surface_count()==1 and far.mesh.get_surface_count()==1,"One hardware surface per level at "+id)
        expect(far.mesh.surface_get_array_index_len(0)<near.mesh.surface_get_array_index_len(0),"Simpler distant hardware at "+id)
        expect(near.custom_aabb==far.custom_aabb and near.visibility_range_end==far.visibility_range_begin,"Matching hardware switch at "+id)
        expect(near.material_override==far.material_override,"Identical finish and sign state across levels at "+id)
    var records=g.world.harbour.get_node("records/RecordsNear")
    expect(records.material_override==g.world.directory_finish and not g.world.directory_finish.get_shader_parameter("reading_open"),"Public directory starts by appointment")
    g.nav.rooms.draw_for("records_door")
    expect(records.is_visible_in_tree(),"Changing the room preserves the exterior until a camera looks through that wall")
    g.nav.rooms.draw_for("")

func wardrobe():
    for item in g.world.find_children("*","MeshInstance3D",true,false):
        if item.mesh and item.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
            for i in item.mesh.get_surface_count():
                expect(item.get_active_material(i)!=null,"Painted surface on "+str(item.get_path()))
    for group in g.find_children("*","MultiMeshInstance3D",true,false):
        if group.multimesh and group.multimesh.mesh and not group.material_override:
            for i in group.multimesh.mesh.get_surface_count():
                expect(group.multimesh.mesh.surface_get_material(i)!=null,"Painted instances on "+str(group.get_path()))
    for key in g.people.nodes:
        var mesh=g.people.nodes[key].find_children("*","MeshInstance3D",true,false).filter(func(n): return not str(n.name).begins_with("CellWeapon"))[0]
        var m=mesh.get_active_material(0) as StandardMaterial3D
        expect(m!=null and m.albedo_texture!=null,"Bound wardrobe colour for "+key)
        if key not in ["guard","quay_lookout","quay_captain"]:
            expect(m.normal_enabled and m.normal_texture!=null,"Imported wardrobe normal for "+key)
        if key.is_valid_int() or key=="waitress":
            expect(m.roughness_texture!=null and m.metallic_texture!=null and m.ao_enabled,"Packed wardrobe finish for "+key)
        if key=="2":
            expect(mesh.mesh.get_surface_count()==1 and mesh.mesh.surface_get_array_index_len(0)/3<=5000,"Tech suit and visor share their gameplay budget")

func run(city):
    g = city
    opening_residents=g.people.lives.save(g.people)
    preload("res://records/resident_lives_test.gd").new().run(self)
    reset()
    preload("res://records/handover_relationships_test.gd").new().run(self)
    preload("res://records/handover_openings_test.gd").new().run(self)
    reset()
    preload("res://records/records_interior_test.gd").new().run(self)
    entrance_fittings()
    wardrobe()
    preload("res://records/operative_motion_test.gd").new().run(self)
    preload("res://records/occupancy_test.gd").new().run(self)
    preload("res://records/combat/encounter_test.gd").new().run(self)
    reset()
    fountain()
    camera_controls()
    var legacy = g.snapshot()
    legacy.erase("layout")
    legacy.transit = null
    legacy.actors.porter = [9.6,-12.2]
    legacy.actors.clerk = [-10.1,-8.7]
    legacy.actors["1"] = [8.9,-14.4]
    expect(g.apply_snapshot(legacy) and g.location("porter").is_equal_approx(g.L.ANCHORS.porter),"Previous motor-pool save")
    expect(g.location("clerk").is_equal_approx(g.L.ANCHORS.clerk) and g.nav.clear(g.location("1")),"Previous dispatch and squad positions")
    expect(not g.nav.route(g.L.START[0],Vector2(-6,-28)).is_empty(),"Rear service walk")
    expect(g.L.floor_height(g.L.ANCHORS.guard) > .5,"Guard stands on the entrance landing")
    var forecourt = g.snapshot()
    forecourt.layout = 2
    forecourt.actors.waitress = [-10.6,4.3]
    forecourt.actors.clerk = [-14.65,-9.]
    expect(g.apply_snapshot(forecourt) and g.location("waitress")==g.L.ANCHORS.waitress and g.location("clerk")==g.L.ANCHORS.clerk,"Previous café and dispatch residents")
    reset()
    preload("res://records/street_services_test.gd").new().run(self)
    reset()
    preload("res://roadkit/route_test.gd").new().run(self)
    reset()
    preload("res://records/harbour_test.gd").new().run(self)
    reset()
    doors_and_panels()
    for lane in ["front","relay","direct"]:
        reset()
        if lane == "relay":
            for i in 1100: g.advance(.1)
            expect(g.mission.shift_passed and g.mission.phase == "open","Missed shift should stay playable")
            expect(talk("waitress","tray") and talk("clerk","return"),"Dispatch errand")
        var contact = {"front":"waitress","relay":"clerk","direct":"driver"}[lane]
        if not talk(contact,lane): break
        until(func(): return g.mission.leg >= 1 or g.mission.phase=="meet","No handoff")
        if lane in ["front","relay"]:
            var recipient = "guard" if lane=="front" else "porter"
            var ticket = g.ui.hud.objective
            expect(ticket.sender==g.L.CAST.find(contact) and ticket.contact==g.L.CAST.find(recipient),"Mission ticket credits the actual handoff on "+lane)
        var saved = JSON.parse_string(JSON.stringify(g.snapshot()))
        var before = g.mission.phase
        reset()
        expect(g.apply_snapshot(saved) and g.mission.phase == before,"Mid-route restore")
        if not until(func(): return g.mission.phase=="meet","No meeting on "+lane): break
        if lane == "relay":
            expect(g.mission.heard_from.get("driver")=="porter" and "driver" not in g.mission.known,"Indirect attribution")
        if lane == "front":
            expect(g.mission.heard_from.get("guard")=="waitress" and g.nav.reading_open,"Inez's call and entry")
            expect(g.world.admission_sign.text=="READING ROOM OPEN" and g.world.directory_finish.get_shader_parameter("reading_open"),"Both public admission boards follow the guard")
            expect(g.L.READING_ROOM.has_point(g.location("councillor")),"Indoor appointment")
        if not talk("councillor","escort"): break
        g.approach("car")
        until(func(): return g.speaker=="car","Car inaccessible")
        until(func(): return g.location("councillor").distance_to(g.L.ANCHORS.car)<2.55,"Escort did not arrive")
        if g.mission.velvet.blocked():
            g.choose("car","sign_receipt")
            expect(g.mission.velvet.ending=="receipt","The wheelman honours the signed release")
            g.approach("car")
            until(func(): return g.speaker=="car","Car inaccessible after release")
        g.choose("car","leave")
        expect(g.mission.phase=="safe","Missing live extraction via "+lane)
        expect(talk("waitress","tray") and talk("clerk","return"),"Post-handover exploration and income")
        if lane == "direct":
            expect(talk("clerk","correct") and g.mission.docket_corrected,"Courtesy correction after direct pickup")
        if lane == "relay":
            expect(g.nav.clear(Vector2(12,-5.65)),"The motor court shortcut did not open")
        print("OFFICE ",lane," ",g.mission.phase," at ",int(g.mission.clock),"s · known to ",g.mission.known)
    var clear = g.move_to(Vector2(-6,5))
    expect(clear and g.move_to(Vector2(0,-8)) and not g.move_to(Vector2(6,-12)),"Street, reading room and blocked wing")
    var heard = g.sound.counts
    for id in ["fire_pistol","fire_carbine","fire_rival","hit_metal","hit_body","camera_click","notice_3",
            "foot_concrete_1","foot_concrete_2","cut_in","cut_out","card_new","cafe_bell","cafe_door","handover_chime"]:
        expect(heard.get(id,0)>0,"Live scene produces the Unity sound "+id)
    var snapshot = g.snapshot()
    var chimes = heard.get("handover_chime",0)
    g.apply_snapshot(snapshot)
    g.advance(.1)
    expect(heard.get("handover_chime",0)==chimes,"Loading a completed shift does not repeat its bell")
    g.sound.dialogue(true)
    var cuts = heard.get("cut_in",0)
    g.sound.dialogue(true)
    expect(heard.get("cut_in",0)==cuts,"Refreshing an open conversation does not replay its first sound")
    g.sound.dialogue(false)
    print("OFFICE SOUND ",heard)
    preload("res://records/ui/street_orders_test.gd").new().run(self)
    preload("res://records/combat/velvet_set_test.gd").new().run(self)
    print("OFFICE TEST ", "PASS" if errors.is_empty() else str(errors))
    g.get_tree().quit(0 if errors.is_empty() else 1)
