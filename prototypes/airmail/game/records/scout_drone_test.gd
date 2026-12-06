extends RefCounted

func run(t):
    t.reset()
    var g = t.g
    var d = g.ui.drone
    g.select(1,false)
    t.expect(not d.launch(),"A lone Fixer cannot launch the Scout's drone")
    g.people.update_cast_feet()
    var post = g.people.speakers.POSTS.waitress[0]
    g.people.speakers.restore_listener_partner(g.people,"waitress",{"at":[post.x,post.y],"wait":40.,"stop":1})
    g.people.nodes["2"].position = g.people.place(Vector2(-72.6,-14.6))
    t.expect(g.observations.begin(2,"waitress","listen"),"The Tech takes up an independent listening post")
    g.select(-1,false)
    g.camera_at(0.)
    var old_pose = g.camera.transform
    var old_fov = g.camera.fov
    var feet = g.people.nodes["0"].position
    var key = InputEventKey.new()
    key.keycode=KEY_V
    key.pressed=true
    g._unhandled_input(key)
    t.expect(d.flying and d.piloting and not d.expanded and g.get_viewport().get_camera_3d()==g.camera and g.ui.hud.visible,"V opens the Scout receiver over the live squad view")
    if not d.flying: return
    var lens = d.optics.lens
    t.expect(d.optics.get_camera_3d()==lens and lens!=g.camera and lens.get_world_3d()==g.get_world_3d() and d.feed.picture.texture==d.optics.get_texture(),"The receiver uses a separate live lens in the same city")
    t.expect(lens.position.distance_to(feet)<2.4 and g.observations.jobs.has(2),"The drone launches beside the Scout while the Tech remains on task")
    var before = lens.transform
    d.look(Vector2(.55,.24))
    for i in 12: d.step(Vector3.UP,.05)
    t.expect(lens.position.y>before.origin.y+2. and not lens.basis.is_equal_approx(before.basis) and g.camera.transform.is_equal_approx(old_pose) and g.people.nodes["0"].position==feet,"Flight and free look move the lens independently of the operator")
    var open = preload("res://records/drone_airspace.gd").new()
    var limited = open.slide(g,d.home()+Vector3.UP*3.,d.home()+Vector3.UP*90.,d.home(),d.LINK)
    t.expect(is_equal_approx(limited.distance_to(d.home()),d.LINK),"The link clamps motion to its spherical range")
    var gap = Vector3(-60.,9.43,-24.)
    t.expect(not d.air.clear_span(gap+Vector3.UP*2.,gap-Vector3.UP*2.),"Flight cannot tunnel through the Exchange gallery")
    var view = g.people.place(Vector2(-71.5,-12.3))+Vector3.UP*2.8
    var subject = g.people.nodes.waitress.position+Vector3.UP*1.6
    lens.position=view
    lens.look_at(subject)
    lens.force_update_transform()
    d.velocity=Vector3.ZERO
    d.pulse()
    d.advance(.2)
    t.expect(g.mission.sightings.is_empty(),"A pulse takes time to resolve")
    for i in 7: d.advance(.1)
    t.expect(d.marked=="waitress" and g.mission.sightings.has("waitress") and g.mission.unread.has("waitress"),"The lens files the visible café worker at her live position")
    t.expect(g.mission.scout_evidence.is_empty() and g.mission.met.is_empty(),"A remote sighting grants neither private facts nor an introduction")
    var blocker=AABB((subject+view)*.5-Vector3.ONE*.75,Vector3.ONE*1.5)
    d.air.blocks.append(blocker)
    d.refresh()
    t.expect(not d.mark_visible,"The contact brackets disappear behind cover")
    d.air.blocks.pop_back()
    var saved = g.snapshot()
    t.expect(saved.camera[0]==g.yaw and saved.camera[1]==g.dist,"A mid-flight save keeps the squad camera")
    var waiting = g.observations.jobs[2].left
    g.advance(.3)
    t.expect(g.observations.jobs[2].left<waiting,"The Tech's conversation continues on the ground during flight")
    var aim = lens.transform
    key.keycode=KEY_F
    g._unhandled_input(key)
    t.expect(d.expanded and g.get_viewport().disable_3d and not g.ui.hud.visible and lens.transform.is_equal_approx(aim),"Enlarging the same lens suspends the covered squad render")
    g._unhandled_input(key)
    t.expect(not d.expanded and not g.get_viewport().disable_3d and g.ui.hud.visible,"The inset restores the tactical camera")
    key.keycode=KEY_3
    g._unhandled_input(key)
    t.expect(g.active==2 and d.flying and not d.piloting and g.observations.jobs.has(2),"The Tech can take command while the drone holds its position")
    d.advance(.1)
    t.expect(lens.transform.is_equal_approx(aim),"The parked drone holds its heading and altitude")
    g.ui.toggle_journal()
    t.expect(d.flying and not d.visible and d.optics.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Opening the journal suspends the hidden receiver")
    g.ui.toggle_journal()
    t.expect(d.visible and not d.piloting,"Returning from the journal leaves the receiver in hover")
    d.take_controls()
    g.select(-1,false)
    d.take_controls()
    key.keycode=KEY_ESCAPE
    g._unhandled_input(key)
    t.expect(not d.flying and d.optics.render_target_update_mode==SubViewport.UPDATE_DISABLED and g.ui.hud.visible and g.all_selected and is_equal_approx(g.camera.fov,old_fov),"Recall immediately restores the previous lens, selection and HUD")
    t.expect(d.launch() and g.apply_snapshot(saved) and not d.flying and g.mission.has_file("waitress"),"A mid-flight save resumes in squad view with its discovery")
    t.reset()
