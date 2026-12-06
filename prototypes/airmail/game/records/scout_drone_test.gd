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
    t.expect(d.flying and g.get_viewport().get_camera_3d()==g.camera and not g.ui.hud.visible,"V takes the cell from the squad view into one live camera")
    if not d.flying: return
    t.expect(g.camera.position.distance_to(feet)<2.4 and g.observations.jobs.has(2),"The drone launches beside the Scout while the Tech remains on task")
    var before = g.camera.transform
    d.look(Vector2(.55,.24))
    for i in 12: d.step(Vector3.UP,.05)
    t.expect(g.camera.position.y>before.origin.y+2. and not g.camera.basis.is_equal_approx(before.basis) and g.people.nodes["0"].position==feet,"Flight and free look move the lens independently of the operator")
    var open = preload("res://records/drone_airspace.gd").new()
    var limited = open.slide(g,d.home()+Vector3.UP*3.,d.home()+Vector3.UP*90.,d.home(),d.LINK)
    t.expect(is_equal_approx(limited.distance_to(d.home()),d.LINK),"The link clamps motion to its spherical range")
    var gap = Vector3(-60.,9.43,-24.)
    t.expect(not d.air.clear_span(gap+Vector3.UP*2.,gap-Vector3.UP*2.),"Flight cannot tunnel through the Exchange gallery")
    var view = g.people.place(Vector2(-71.5,-12.3))+Vector3.UP*2.8
    var subject = g.people.nodes.waitress.position+Vector3.UP*1.6
    g.camera.position=view
    g.camera.look_at(subject)
    g.camera.force_update_transform()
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
    key.keycode=KEY_ESCAPE
    g._unhandled_input(key)
    t.expect(not d.flying and g.ui.hud.visible and g.all_selected and g.camera.transform.is_equal_approx(old_pose) and is_equal_approx(g.camera.fov,old_fov),"Recall immediately restores the previous lens, selection and HUD")
    t.expect(d.launch() and g.apply_snapshot(saved) and not d.flying and g.mission.has_file("waitress"),"A mid-flight save resumes in squad view with its discovery")
    t.reset()
