extends SceneTree
# Render the running Handover with --fixed-fps 30 --write-movie <film.avi>.
# For location scouting pass -- --office-review --stills=<existing directory>.
const FPS = 30
# Title, seconds, railway time, eye start/end, aim start/end, vertical field of view.
# The coach shot uses the moving middle car's coordinates.
const SHOTS = [
    ["Crown Avenue",5.1,23.,Vector3(-99,42,-172),Vector3(-129,56,-166),Vector3(-520,127,-169),Vector3(-520,135,-158),57.],
    ["Fountain Square",4.2,14.,Vector3(-50.7,10.4,-1.1),Vector3(-59.2,5.3,-5.0),Vector3(-67,2.8,-15.8),Vector3(-74,3,-15.6),54.],
    ["The west curve",4.6,46.2,Vector3(-13,4.7,23.8),Vector3(-10,3.95,21.1),Vector3(0,1.3,4.5),Vector3(0,1.4,4.9),43.],
    ["Lyric Cinema",3.9,28.,Vector3(7.3,7.6,-21.1),Vector3(13.8,7.3,-23.5),Vector3(37,9.8,-38.6),Vector3(35.6,9.3,-38),54.],
    ["The Crown gate",5.4,20.,Vector3(-365,54,-172),Vector3(-388,70,-185),Vector3(-537,116,-176),Vector3(-537,129,-176),65.],
    ["Sphere Station",4.5,21.,Vector3(-207,60,247),Vector3(-244,73,209),Vector3(-403,107,27),Vector3(-421,117,0),56.],
    ["Ocean liner berth",5.3,24.,Vector3(-57,19,-514),Vector3(-78,24,-543),Vector3(-215,40,-463),Vector3(-259,51,-420),56.],
    ["Sunset Lido",4.4,21.,Vector3(42,12,147),Vector3(32.4,7.8,141.5),Vector3(25,3.7,111),Vector3(23,4.8,108),53.],
    ["Zephyr Hall",4.,11.,Vector3(-235,23,249),Vector3(-245,17.5,244),Vector3(-259,15,205),Vector3(-260,15,201),51.],
    ["The outer harbour",6.6,33.,Vector3(-7,147,-115),Vector3(-70,100,-147),Vector3(-516,179,-143),Vector3(-517,165,-172),58.],
]
var game
var shot_index := 0
var tick := 0
var stills_dir := ""
var ready := false

func _initialize():
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--stills="):
            stills_dir = arg.trim_prefix("--stills=")
        elif arg.begins_with("--places="):
            if not write_chapters(arg.trim_prefix("--places=")):
                quit(1)
                return
    seed(407)
    game = load("res://records/office.tscn").instantiate()
    game.reviewing = true
    root.add_child(game)

func timestamp(frame: int) -> String:
    var ms := roundi(frame*1000./FPS)
    return "%02d:%02d:%02d.%03d" % [ms/3600000, ms/60000%60, ms/1000%60, ms%1000]

func write_chapters(path: String) -> bool:
    var file := FileAccess.open(path,FileAccess.WRITE)
    if file == null:
        push_error("Could not write " + path)
        return false
    file.store_line("WEBVTT")
    var frame := 0
    for shot in SHOTS:
        var end := frame + roundi(float(shot[1])*FPS)
        file.store_line("")
        file.store_line(timestamp(frame) + " --> " + timestamp(end))
        file.store_line(shot[0])
        frame = end
    return true

func prepare():
    game.set_process(false)
    game.silence()
    game.ui.root.hide()
    for marker in [game.ring, game.destination, game.hover, game.docket] + game.contact_tags.values():
        marker.hide()
    for agent in game.profiles.bodies:
        for mesh in agent:
            mesh.material_overlay = null
    game.nav.rooms.draw_for("")
    game.world.reading_room.hide()
    game.camera.near = .16
    ready = true

func _process(_dt):
    if not game.is_node_ready(): return false
    if not ready: prepare()
    if shot_index >= SHOTS.size():
        quit()
        return false
    var shot = SHOTS[shot_index]
    var frames := roundi(float(shot[1])*FPS)
    var scout := not stills_dir.is_empty()
    # Hold each scout pose long enough for the visibility/LOD and shadow passes.
    var t := floori(tick/5.)*.5 if scout else tick/float(frames-1)
    var ease := t*t*(3.-2.*t)
    # A little motion through the edits avoids the camera stopping at every cut.
    var u := lerpf(t,ease,.55)
    var eye:Vector3 = shot[3].lerp(shot[4],u)
    var target:Vector3 = shot[5].lerp(shot[6],u)
    var time := float(shot[2]) + t*float(shot[1])
    var rail = game.world.rail
    if shot[0] == "The west curve":
        rail.advance(time)
        var train = rail.trains[0]
        var lead:Vector3 = rail.pose(train.line,train.distance+3.8)
        var rear:Vector3 = rail.pose(train.line,train.distance-3.8)
        var car := Transform3D(Basis(Vector3.UP,atan2(lead.x-rear.x,lead.z-rear.z)),train.cars[1].position)
        eye = car*eye
        target = car*target
    if root.size.x < root.size.y:
        # Keep the train nose and its trailing carriage inside the vertical frame.
        var retreat := .29 if shot[0] == "The west curve" else .14
        # The skyline shots use clear gaps in the actual city. Retreating puts
        # the portrait eye into the elevated railway, arch leg or a facade.
        if shot[0] in ["Crown Avenue","The Crown gate","The outer harbour"]: retreat = 0.
        eye += (eye-target)*retreat
    game.camera.fov = shot[7]
    game.camera.look_at_from_position(eye,target,Vector3.UP)
    game.mission.clock = time - 1./FPS
    game.advance(1./FPS)
    game.people.update_crowd(1./FPS,game.mission.clock)
    game.world.street_time(game.mission.clock)
    if scout and tick%5==3:
        save_still("%02d-%d" % [shot_index,tick/5])
    tick += 1
    if tick == (15 if scout else frames):
        shot_index += 1
        tick = 0
    return false

func save_still(id: String):
    await RenderingServer.frame_post_draw
    if root.get_texture().get_image().save_jpg(stills_dir.path_join(id+".jpg"),.93) != OK:
        push_error("Could not capture " + id)
        quit(1)
