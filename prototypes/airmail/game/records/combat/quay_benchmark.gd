extends RefCounted

# Opt-in release-player test. Use the normal game tick for both platforms,
# with the same view, fixed simulation increments and a full cell for every shot.
const WARM_FRAMES = 150
const FRAMES = 600

static func stage(game):
    var rival: Vector3 = game.people.nodes.quay_lookout.position
    for i in 4:
        var id = str(i)
        game.people.nodes[id].position = rival + Vector3(-4.2 - .8 * (i % 2), 0., -2. + i * 1.25)
        game.people.paths[id] = PackedVector2Array()
    game.people.aims.clear()
    for id in game.fire.fighters: game.fire.health[id] = 1000
    game.select(-1,false)
    var centre = rival + Vector3(-2.2,.97,-.15)
    game.follow = false
    game.focus = Vector2(centre.x,centre.z)
    game.camera_height = centre.y - 1.12
    game.pitch = deg_to_rad(22.05)
    game.yaw = atan2(-.22,-.9755)
    game.dist = 14.5
    game.orbit.survey_bias = 0.
    game.camera.fov = 52.
    game.camera_at(1.)

static func run(game):
    var tree: SceneTree = game.get_tree()
    if DisplayServer.get_name() == "headless":
        push_error("Quay timing requires a rendered window.")
        tree.quit(2)
        return
    game.set_process(false)
    game.set_process_unhandled_input(false)
    stage(game)
    for i in WARM_FRAMES:
        game._process(1./60.)
        await RenderingServer.frame_post_draw
    var started = Time.get_ticks_usec()
    if not game.fire.issue("quay_lookout"):
        push_error("Could not stage the Quay firefight.")
        tree.quit(2)
        return
    var last = started
    var shots_before = game.fire.shots
    var first_shot_ms := 0.
    var intervals := PackedFloat64Array()
    intervals.resize(FRAMES)
    for i in FRAMES:
        game._process(1./60.)
        await RenderingServer.frame_post_draw
        var now = Time.get_ticks_usec()
        intervals[i] = (now-last) * .001
        last = now
        if first_shot_ms == 0. and game.fire.shots > shots_before:
            first_shot_ms = intervals[i]
    intervals.sort()
    var midpoint = FRAMES >> 1
    var result = {
        "revision": ProjectSettings.get_setting("application/config/version"),
        "driver": RenderingServer.get_current_rendering_driver_name(),
        "renderer": RenderingServer.get_current_rendering_method(),
        "gpu": RenderingServer.get_video_adapter_name(),
        "release": not OS.is_debug_build(), "viewport": str(game.get_viewport().get_texture().get_size()),
        "frames": FRAMES, "shots": game.fire.shots - shots_before, "discharges": game.fire.discharges,
        "fps": FRAMES * 1000000. / (last - started), "p50_ms": (intervals[midpoint-1]+intervals[midpoint])*.5,
        "p95_ms": intervals[ceili(.95*FRAMES)-1],
        "p99_ms": intervals[ceili(.99*FRAMES)-1], "max_ms": intervals[-1], "first_shot_ms": first_shot_ms,
    }
    print("HARBOUR QUAY BENCHMARK ",JSON.stringify(result))
    game.silence()
    if OS.has_feature("web"):
        JavaScriptBridge.eval("window.harbourQuayBenchmark="+JSON.stringify(result),true)
        game.feedback("Quay benchmark complete. %.1f fps. Slowest 5%% start at %.1f ms. Reload to return to play." % [result.fps,result.p95_ms])
    else:
        tree.unload_current_scene()
        await tree.create_timer(.16,true,false,true).timeout
        tree.quit(0 if result.shots > 0 else 2)
