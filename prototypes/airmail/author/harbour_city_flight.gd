extends SceneTree
# Capture the shipped Records scene. Pass --fixed-fps 60 --write-movie <film.avi>
# before -- and --office-review <directory> after it. Add --boards for contact sheets.
# A capture project can set its own Movie Maker resolution and mount the released
# game assets with --city-pack <pck> after --. A portrait viewport uses the
# second lens and eyeline for each shot.

const FPS = 60
const BOARD_SAMPLES = 9
const SHOTS = [
    {
        "name": "fountain-court", "seconds": 5.0, "lens": Vector2(44, 48),
        "portrait_lens": Vector2(71, 68), "portrait_aim": Vector3(0, 0.35, 0),
        "eye": [Vector3(-53.05, 1.46, -18.8), Vector3(-51.6, 1.38, -17.5), Vector3(-50.3, 2.19, -14.0), Vector3(-50.65, 2.62, -11.0)],
        "aim": [Vector3(-59.4, 2.36, -12.35), Vector3(-59.3, 2.05, -15.2)],
    },
    {
        "name": "meridian-promenade", "seconds": 5.0, "lens": Vector2(48, 45),
        "portrait_lens": Vector2(68, 63), "portrait_aim": Vector3(0, 1.0, 0),
        "eye": [Vector3(-51.2, 2.6, 3.4), Vector3(-53.15, 2.43, 2.95), Vector3(-56.65, 1.85, 1.42), Vector3(-59.0, 1.69, -0.5)],
        "aim": [Vector3(-71.0, 2.2, -13.2), Vector3(-69.0, 1.93, -14.35)],
    },
    {
        # Offsets in the actual middle carriage's local space, forward is +Z.
        "name": "civic-line", "seconds": 6.25, "lens": Vector2(46, 49), "track_train": true,
        "portrait_lens": Vector2(67, 72), "portrait_aim": Vector3(0, 1.5, 6),
        "eye": [Vector3(-18, 5.1, 22), Vector3(-20, 5.7, 19), Vector3(-21, 7.4, 16), Vector3(-20, 8.8, 14)],
        "aim": [Vector3(0, 1.4, -2), Vector3(1, 1.3, -3.5)],
    },
    {
        "name": "sunset-lido", "seconds": 5.0, "lens": Vector2(46, 47),
        "portrait_lens": Vector2(68, 67), "portrait_aim": Vector3(0, 2.1, 0),
        "eye": [Vector3(7.5, 1.55, 105.6), Vector3(7.8, 1.71, 102.0), Vector3(10.6, 2.57, 98.6), Vector3(14.65, 3.65, 98.7)],
        "aim": [Vector3(30.0, 1.90, 117.7), Vector3(29.6, 1.58, 119.4)],
    },
    {
        "name": "zephyr-hall", "seconds": 5.0, "lens": Vector2(52, 46),
        "portrait_lens": Vector2(74, 66), "portrait_aim": Vector3(0, 1.6, -6.4),
        "eye": [Vector3(-272, 12.7, 183), Vector3(-272.4, 13, 179.8), Vector3(-274.6, 13.8, 174.7), Vector3(-275, 14.1, 171.5)],
        "aim": [Vector3(-257, 12.8, 199.4), Vector3(-258, 13, 199.5)],
    },
    {
        "name": "radiogram-house", "seconds": 3.75, "lens": Vector2(45, 47),
        "portrait_lens": Vector2(69, 70), "portrait_aim": Vector3(0, 2.6, 0),
        "eye": [Vector3(-74.8, 30.0, -202), Vector3(-68, 31.3, -201), Vector3(-53, 33.75, -200.7), Vector3(-44, 35.65, -203.3)],
        "aim": [Vector3(-54.75, 38.3, -240), Vector3(-57.1, 41.0, -244)],
    },
    {
        "name": "harbour-ascent", "seconds": 10.0, "lens": Vector2(48, 43),
        "portrait_lens": Vector2(68, 65), "portrait_aim": Vector3(0, 12, 0),
        "eye": [Vector3(-58.5, 18.5, 5.8), Vector3(-58, 44, 8.8), Vector3(7.5, 97, 27), Vector3(44, 116, 24)],
        "aim": [Vector3(-28, 39.5, -72), Vector3(-24, 60, -80), Vector3(-75, 100, -132), Vector3(-90, 124, -114)],
    },
    {
        "name": "harbour-skyline", "seconds": 7.5, "lens": Vector2(44, 48),
        "portrait_lens": Vector2(66, 71), "portrait_aim": Vector3(0, 24, 0),
        "eye": [Vector3(124, 105, -36), Vector3(129, 106, -9), Vector3(125, 100, 34), Vector3(118, 99, 56)],
        "aim": [Vector3(-78, 80, -91), Vector3(-84, 78, -55)],
    },
]

var game
var eye: Camera3D
var train: Dictionary
var output: String
var boards: bool
var portrait: bool
var started := false
var shot_index := 0
var sample_index := 0
var elapsed := 0.0
var shot_start := 0.0

func _initialize():
    var args := OS.get_cmdline_user_args()
    var review := args.find("--office-review")
    if review < 0 or review + 1 >= args.size():
        push_error("The city flight needs --office-review <directory>.")
        quit(1)
        return
    output = args[review + 1]
    boards = "--boards" in args
    var pack := args.find("--city-pack")
    if pack >= 0 and (pack + 1 >= args.size() or not ProjectSettings.load_resource_pack(args[pack + 1])):
        push_error("Could not mount the city game pack.")
        quit(1)
        return
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    game = load("res://records/office.tscn").instantiate()
    root.add_child(game)

func prepare():
    game.silence()
    game.set_process(false)
    game.ui.root.hide()
    for marker in [game.ring, game.destination, game.hover, game.docket] + game.contact_tags.values():
        marker.hide()
    for agent in game.profiles.bodies:
        for mesh in agent:
            mesh.material_overlay = null
    eye = game.camera
    var frame_size := root.size
    if not Engine.get_write_movie_path().is_empty():
        # The OS can shorten the preview window to fit the desktop. Movie Maker
        # still renders the full project viewport, including a tall phone frame.
        frame_size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
                ProjectSettings.get_setting("display/window/size/viewport_height"))
    portrait = frame_size.y > frame_size.x
    eye.near = 0.15
    eye.far = 2100.0
    root.msaa_3d = Viewport.MSAA_4X
    # The aerial camera can see several blocks of sun shadows in one frame.
    RenderingServer.directional_shadow_atlas_set_size(8192, true)
    var sun: DirectionalLight3D = game.world.find_children("*", "DirectionalLight3D", true, false)[0]
    sun.directional_shadow_max_distance = 315.0
    sun.directional_shadow_split_1 = 0.055
    sun.directional_shadow_split_2 = 0.19
    sun.directional_shadow_split_3 = 0.48
    for service in game.world.rail.trains:
        if service.line.id == "civic":
            train = service
            break
    started = true

func sample_curve(points: Array, phase: float) -> Vector3:
    var first: Vector3 = points[0]
    if points.size() == 2:
        return first.lerp(points[1], phase)
    return first.bezier_interpolate(points[1], points[2], points[3], phase)

func place_camera(shot: Dictionary, phase: float, time: float):
    var at := sample_curve(shot.eye, phase)
    var aim := sample_curve(shot.aim, phase)
    var lens: Vector2 = shot.lens
    if portrait:
        lens = shot.portrait_lens
        aim += shot.portrait_aim
    game.world.rail.advance(time + 1.45)
    if shot.get("track_train", false):
        # Average the surveyed track tangent over a carriage to avoid turns at
        # individual rail vertices shaking the camera as it rounds the viaduct.
        var rail = game.world.rail
        var front: Vector3 = rail.pose(train.line, train.distance + 4.5)
        var back: Vector3 = rail.pose(train.line, train.distance - 4.5)
        var heading := atan2(front.x - back.x, front.z - back.z)
        var carriage := Transform3D(Basis(Vector3.UP, heading), train.cars[1].position)
        at = carriage * at
        aim = carriage * aim
    eye.look_at_from_position(at, aim, Vector3.UP)
    eye.fov = lerpf(lens.x, lens.y, phase)

func _process(_dt):
    if not game.is_node_ready(): return false
    if not started: prepare()
    if shot_index == SHOTS.size():
        quit()
        return false
    var shot: Dictionary = SHOTS[shot_index]
    var frames := roundi(shot.seconds * FPS)
    var samples := BOARD_SAMPLES if boards else frames
    var phase := float(sample_index) / (samples - 1)
    var time := shot_start + phase * (frames - 1) / FPS
    while elapsed + 0.5 / FPS < time:
        game.advance(1.0 / FPS)
        game.people.update_crowd(1.0 / FPS, game.mission.clock)
        game.world.street_time(game.mission.clock)
        elapsed += 1.0 / FPS
    place_camera(shot, phase, time)
    if boards: capture("%02d-%s-%02d" % [shot_index + 1, shot.name, sample_index])
    sample_index += 1
    if sample_index == samples:
        shot_start += float(frames) / FPS
        sample_index = 0
        shot_index += 1
    return false

func capture(label: String):
    await RenderingServer.frame_post_draw
    var error := root.get_texture().get_image().save_jpg(output.path_join(label + ".jpg"), 0.94)
    if error != OK:
        push_error("Could not write " + label + ": " + error_string(error))
        quit(1)
