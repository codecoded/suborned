extends SceneTree

var city
var frame = 0
var out = ""
var times = []
var draws = []
var tris = []
var last = 0
var filming = false
var previous_story = ""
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

func _process(_dt):
    if not city.is_node_ready(): return false
    frame += 1
    var now = Time.get_ticks_usec()
    if filming:
        match frame:
            46: city.approach("waitress")
            183: city.choose("waitress","front")
            210:
                city.follow = false
                city.focus = Vector2(-3.2,1.1)
                city.dist = 24.5
            480:
                city.dist = 14.
                city.approach("councillor")
            717: shot("reading-room")
            760: city.choose("councillor","escort")
            795:
                city.dist = 22.
                city.approach("car")
            1060: city.choose("car","leave")
            1095: city.ui.toggle_journal()
            1100: shot("journal")
            1118: city.ui.toggle_journal()
            1125: city.silence()
            1140:
                print("OFFICE FILM ",city.mission.phase)
                quit()
    else:
        if frame == 4: shot("opening")
        if frame == 7:
            # The previous release's opening lens, position and look target.
            var at = city.location(str(city.active))
            var centre = Vector3(at.x,2.05,at.y)
            var pitch = deg_to_rad(22.05)
            survey.fov = 52.
            survey.far = 850.
            survey.position = centre+Vector3(sin(city.yaw)*cos(pitch),sin(pitch),cos(city.yaw)*cos(pitch))*24.
            survey.look_at(centre)
            survey.current = true
        if frame == 10: shot("previous-lens")
        if frame == 14:
            city.camera.current = true
            city.follow = false
            city.focus = Vector2(-.8,-6.)
            city.dist = 61.
            city.yaw = -.23
        if frame == 18: shot("office")
        if frame == 19:
            city.focus = Vector2(-8.9,3.8)
            city.dist = 20.5
            city.yaw = -.40
        if frame == 21: shot("cafe")
        if frame == 22:
            city.focus = Vector2(-.5,-2.8)
            survey.position = Vector3(-.5,73.,-6.99)
            survey.look_at(Vector3(-.5,0,-7.),Vector3.FORWARD)
            survey.projection = Camera3D.PROJECTION_ORTHOGONAL
            survey.size = 55.
            survey.current = true
            shot("plan")
        if frame == 24:
            city.camera.current = true
            city.focus = Vector2(-3,-5)
            city.dist = 46.
            city.yaw = deg_to_rad(58.11)
        if frame == 27: shot("corner")
        if frame == 29:
            city.camera.current = true
            city.follow = true
            city.dist = 22.
            city.yaw = deg_to_rad(13.11)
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
