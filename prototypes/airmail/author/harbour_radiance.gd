extends SceneTree
# Six ungraded faces at three exposures, including the hot opal lenses.
const DIRECTIONS = [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
const UPS = [Vector3.UP,Vector3.UP,Vector3.FORWARD,Vector3.BACK,Vector3.UP,Vector3.UP]
var game
var camera = Camera3D.new()

func _initialize():
    call_deferred("capture")

func capture():
    var output = OS.get_cmdline_user_args()[-1]
    game = load("res://records/office.tscn").instantiate()
    game.reviewing = true
    root.add_child(game)
    game.silence()
    game.set_process(false)
    if "street_reflections" in game: game.street_reflections.enabled = false
    game.ui.root.hide()
    # Only the authored street can appear in a fixed capture. The cell, rolling stock,
    # labels and lived-in routes remain dynamic in the game.
    for child in game.get_children():
        if child is Node3D and child != game.world: child.hide()
    for child in game.world.get_children():
        if child is Node3D and child != game.world.harbour and not child is Light3D:
            if child != game.nav.rooms.cafe_shell and child.name != "Café terrace furniture": child.hide()
    for child in game.find_children("*","Label3D",true,false): child.hide()
    for n in game.world.harbour.find_children("*","MeshInstance3D",true,false):
        var material = n.material_override as ShaderMaterial
        if material in game.world.street_surfaces:
            # Prevent previously baked floor light from feeding a later bake.
            material.set_shader_parameter("indirect_weight",0.)
            material.set_shader_parameter("reflection_weight",0.)
            if material.shader.resource_path == "res://records/harbour_water.gdshader":
                material.set_shader_parameter("freeze_waves", true)
    var env = game.find_children("*","WorldEnvironment",true,false)[0].environment
    env.adjustment_enabled = false
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    root.add_child(camera)
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.content_scale_size = Vector2i(384,384)
    root.size = Vector2i(384,384)
    camera.current = true
    camera.fov = 90.
    camera.near = .05
    camera.far = 1100.
    var recipe = load("res://records/harbour_floor_light.json").data
    for probe in recipe.probes+recipe.skylines:
        camera.position = Vector3(probe.at[0],probe.at[1],probe.at[2])
        var directory = output.path_join(probe.name)
        DirAccess.make_dir_recursive_absolute(directory)
        for stop in 3:
            env.tonemap_exposure = [1.,.25,.03125][stop]
            for i in 6:
                camera.look_at(camera.position+DIRECTIONS[i],UPS[i])
                for j in 3: await RenderingServer.frame_post_draw
                var shot = root.get_texture().get_image()
                if shot.get_size() != Vector2i(384,384):
                    push_error("Cubemap faces must be square. Received %s" % shot.get_size())
                    quit(1)
                    return
                if shot.save_png(directory.path_join("%s-%s.png"%[stop,i])) != OK:
                    quit(1)
                    return
    game.leave_office()
