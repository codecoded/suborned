extends SceneTree

var city
var frame = 0
var out = ""
var times = []
var draws = []
var tris = []
var last = 0
var filming = false
var step = 0
var age = 0.
var survey = Camera3D.new()

func _initialize():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("out="): out = arg.trim_prefix("out=")
        if arg == "film": filming = true
    city = load("res://records/office.tscn").instantiate()
    root.add_child(city)
    root.size = Vector2i(1280,720)
    root.add_child(survey)
    last = Time.get_ticks_usec()

func shot(title):
    if not out.is_empty():
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(out+"/"+title+".png")

func stage(at,angle,distance):
    city.people.nodes["1"].position = city.people.place(at)
    city.focus = at
    city.follow = true
    city.yaw = deg_to_rad(angle)
    city.dist = distance
    city.camera.current = true
    city.camera_at(1.)

func film_step():
    age += 1./30.
    match step:
        0:
            if age < 2.: return
            city.approach("waitress")
        1:
            if city.speaker != "waitress" or age < 4.: return
            city.choose("waitress","front")
        2:
            if age < 2.: return
            city.approach("records_door")
            city.dist = 29.
        3:
            if city.mission.phase != "meet": return
            city.approach("councillor")
        4:
            if city.speaker != "councillor" or age < 2.: return
            shot("appointment")
            city.choose("councillor","escort")
        5:
            if age < 2.: return
            city.approach("car")
        6:
            if city.speaker != "car" or city.location("councillor").distance_to(city.L.ANCHORS.car)>2.55: return
            city.choose("car","leave")
        7:
            if age < 1.5: return
            city.ui.toggle_journal()
            shot("journal")
        8:
            if age < 2.: return
            print("OFFICE FILM ",city.mission.phase)
            city.leave_office()
            step = 99
            return
    age = 0.
    step += 1

func _process(_dt):
    if not city.is_node_ready(): return false
    frame += 1
    var now = Time.get_ticks_usec()
    if filming:
        # Capture the live route. Walks and the guard's return cross two full city plots.
        Engine.time_scale = 3.2 if step in [1,3,4,6] and city.speaker=="" else 1.
        film_step()
        if frame > 3200:
            print("OFFICE FILM stalled at ",step," ",city.mission.phase," / ",city.mission.clock, " leg ",city.mission.leg," ",city.mission.targets," goals ",city.people.aims)
            for id in ["guard","1","councillor"]:
                print(id," ",city.location(id)," path ",city.people.paths[id].slice(0,3)," room ",city.nav.rooms.at_room(city.location(id)))
            for bot in city.runner.bots: print("robot ",bot.at," heading ",bot.path.slice(0,2))
            quit(1)
    else:
        match frame:
            4: shot("opening")
            7: stage(Vector2(0,1.7),-12.,49.)
            10: shot("office")
            12: stage(Vector2(-75.54,-14.47),78.,17.5)
            15: shot("cafe")
            18: stage(Vector2(-14.91,-30.35),53.,20.)
            21: shot("dispatch")
            24:
                stage(Vector2(-.5,-8.1),6.,20.)
                city.mission.route = "front"
                city.mission.heard_from.guard = "waitress"
                city.mission.phase = "meet"
                city.nav.open_reading_room(true)
                city.people.nodes.councillor.position = city.people.place(city.L.ANCHORS.reading)
            27: shot("reading-room")
            29:
                stage(Vector2(-35.7,-14),66.,30.)
            32: shot("crossing")
            35:
                stage(Vector2(-46.5,-3.0),65.,62.)
            38: shot("skyline")
            42:
                stage(city.L.START[1],66.,31.)
                survey.position = Vector3(-36.,142.,-19.99)
                survey.look_at(Vector3(-36.,0.,-20.),Vector3.FORWARD)
                survey.projection = Camera3D.PROJECTION_ORTHOGONAL
                survey.size = 79.
                survey.current = true
            45: shot("plan")
            48:
                stage(city.L.START[1],66.,31.)
                city.mission = city.Mission.new()
                city.people.nodes.councillor.position = city.people.place(city.L.ANCHORS.councillor)
                city.nav.open_reading_room(false)
                city.approach("clerk")
        if frame > 90 and frame <= 450:
            times.append(now-last)
            draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
            tris.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
        if frame == 451:
            times.sort()
            draws.sort()
            tris.sort()
            var result = {"frames":times.size(),"meanFps":1e6*times.size()/times.reduce(func(a,b): return a+b,0.),
                "medianUs":times[179],"p95Us":times[341],"drawsMedian":draws[179],"primitivesMedian":tris[179],
                "resolution":[root.size.x,root.size.y],"gpu":RenderingServer.get_video_adapter_name()}
            print("OFFICE FRAME TIMES ",JSON.stringify(result))
            if out != "": FileAccess.open(out+"/frames.json",FileAccess.WRITE).store_line(JSON.stringify(result))
            city.leave_office()
    last = now
    return false
