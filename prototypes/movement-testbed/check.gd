extends SceneTree
## Headless Godot import and playback check. Pass the bake directory after --.

func _initialize() -> void:
    call_deferred("check")

func stop_with(message: String) -> void:
    printerr(message)
    quit(1)

func check() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 1:
        stop_with("Pass the absolute bake directory after --.")
        return
    var data = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("study.json")))
    if not data is Dictionary:
        stop_with("Missing study.json")
        return
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    var path := args[0].path_join("scout-vaults.glb")
    if FileAccess.get_sha256(path) != data.modelSHA256 or document.append_from_file(path, state) != OK:
        stop_with("Godot could not import the measured Scout GLB.")
        return
    var model := document.generate_scene(state)
    if not model:
        stop_with("The GLB produced no scene.")
        return
    root.add_child(model)
    var players := model.find_children("*","AnimationPlayer",true,false)
    var rigs := model.find_children("*","Skeleton3D",true,false)
    if players.size() != 1 or rigs.size() != 1:
        stop_with("Expected one animation player and one Scout skeleton.")
        return
    var player := players[0] as AnimationPlayer
    var skeleton := rigs[0] as Skeleton3D
    for take in data.takes.values():
        if not player.has_animation(take.action):
            stop_with("Missing clip %s in %s" % [take.action,player.get_animation_list()])
            return
        player.play(take.action)
        var anim := player.get_animation(take.action)
        if absf(anim.length-take.duration) > .002:
            stop_with("Clip duration changed during import.")
            return
        var error_m := 0.
        for sample in take.jointChecks:
            player.seek(sample.time, true)
            player.advance(0.)
            for joint in sample.joints:
                var index := skeleton.find_bone(joint)
                if index < 0:
                    stop_with("Missing joint %s" % joint)
                    return
                var point := skeleton.global_transform * skeleton.get_bone_global_pose(index).origin
                var xyz = sample.joints[joint]
                var expected := Vector3(xyz[0],xyz[1],xyz[2])
                error_m = maxf(error_m,point.distance_to(expected))
        if error_m > .005:
            stop_with("%s joints disagree with the bake by %.4f m." % [take.action,error_m])
            return
        print("%s: %.3f s, %d bones, max sampled joint error %.5f m" %
            [take.action,anim.length,skeleton.get_bone_count(),error_m])
    quit(0)
