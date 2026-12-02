extends SceneTree
# Six ungraded faces at three exposures, including the hot opal lenses.
const DIRECTIONS = [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
const UPS = [Vector3.UP,Vector3.UP,Vector3.FORWARD,Vector3.BACK,Vector3.UP,Vector3.UP]
var game
var camera = Camera3D.new()

func water_positions(recipe):
    var positions = []
    var grid = int(recipe.waterGrid)
    for basin in recipe.waterBasins:
        var a = basin.area
        for z in grid:
            for x in grid:
                var at = [lerpf(a[0],a[2],float(x)/(grid-1)),basin.height,lerpf(a[1],a[3],float(z)/(grid-1))]
                positions.append({"name":"%s-%d-%d"%[basin.name,x,z],"at":at})
    return positions

func _initialize():
    call_deferred("capture")

func capture():
    var args = OS.get_cmdline_user_args()
    var output = args[-1]
    var water_only = "--water" in args
    game = load("res://records/office.tscn").instantiate()
    game.reviewing = true
    root.add_child(game)
    game.silence()
    game.set_process(false)
    game.street_reflections.enabled = false
    game.street_reflections.set_process(false)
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
        if material and material.shader.resource_path == "res://records/atom_fountain.gdshader":
            material.set_shader_parameter("bake_static",true)
            material.set_shader_parameter("reflection_weight",0.)
        if material and material.shader.resource_path == "res://records/fountain_jets.gdshader":
            n.hide()
        if material in game.world.street_surfaces:
            # Prevent previously baked floor light from feeding a later bake.
            material.set_shader_parameter("indirect_weight",0.)
            material.set_shader_parameter("reflection_weight",0.)
            if material.shader.resource_path == "res://records/harbour_water.gdshader":
                material.set_shader_parameter("freeze_waves", true)
                if water_only: n.hide()
    var env = game.find_children("*","WorldEnvironment",true,false)[0].environment
    if water_only:
        if not game.street_reflections.mirror:
            push_error("Add --live-water to capture the reference camera's static geometry")
            quit(1)
            return
        # The reference camera supplies only nearby street silhouettes over the
        # district reflection. Preserve that coverage in the fourth atlas channel.
        game.street_reflections.proxy.show()
        # A static close-field capture sees both sides of the open booking room.
        for lod in game.world.harbour.get_node("tickets").get_children():
            lod.set_layer_mask_value(game.street_reflections.LAYER,true)
        camera.cull_mask = game.street_reflections.mirror.cull_mask
        camera.far = 60.
        env = game.street_reflections.mirror.environment.duplicate()
        camera.environment = env
        root.transparent_bg = true
    env.adjustment_enabled = false
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    root.add_child(camera)
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.content_scale_size = Vector2i(384,384)
    root.size = Vector2i(384,384)
    camera.current = true
    camera.fov = 90.
    camera.near = .05
    if not water_only: camera.far = 1100.
    var recipe = load("res://records/harbour_floor_light.json").data
    var probes = water_positions(recipe) if water_only else recipe.probes+recipe.skylines
    if "--tickets" in args:
        var hall=game.world.harbour.get_node("tickets")
        var origin=hall.position
        hall.hide()
        probes=[{"name":"tickets","at":[origin.x,origin.y+3.95,origin.z+1.90]}]
    if "--skytrain" in args:
        probes=[{"name":"skytrain","at":[-39.,25.45,30.]}]
    if "--lyric" in args:
        # See the real railway and garden in the glass. Exclude the reflective building from its own capture.
        game.world.harbour.get_node("lyric").hide()
        game.world.harbour.get_node("lyric_studios").hide()
        probes=[{"name":"lyric","at":[30.15,9.30,-35.15]}]
    var exposures = [.32] if water_only else [1.,.25,.03125]
    for probe in probes:
        camera.position = Vector3(probe.at[0],probe.at[1],probe.at[2])
        var directory = output.path_join(probe.name)
        DirAccess.make_dir_recursive_absolute(directory)
        for stop in exposures.size():
            env.tonemap_exposure = exposures[stop]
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
