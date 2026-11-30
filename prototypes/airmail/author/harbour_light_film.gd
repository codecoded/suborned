extends SceneTree
# Matched comparisons of the street in motion, baking alone and the shipped shading.
# --office-review <directory> [--stills | --bench] [--bake-only | --engine-once | --engine-live]

const SHOTS = [
    ["radiogram", Vector3(-60.,.55,-215.),20.,22.,26.],
    ["arcade", Vector3(-70.4,.80,-14.5),12.5,78.,23.],
    ["lido", Vector3(27.4,.60,124.),24.,28.,30.],
    ["crown", Vector3(-274.,.65,-156.),21.,-153.,24.],
    ["zephyr", Vector3(-257.,.8,204.),15.,-145.,22.05],
    ["tracks", Vector3(-37.8,-.12,9.45),18.,-50.,34.],
    ["platform", Vector3(26.,36.,162.),19.,25.,36.],
    ["gallery", Vector3(-52.5,9.46,-24.),11.,106.,33.],
    ["records", Vector3(-.2,.65,-.15),12.,-32.,42.],
    ["market", Vector3(-78.2,1.2,24.3),15.,-160.,46.],
    ["terrace", Vector3(-69.8,.46,-9.6),10.5,100.,18.],
    ["fountain", Vector3(-62.6,.36,-12.8),20.,62.,38.],
]
var game
var camera = Camera3D.new()
var frame = 0
var out = ""
var stills = false
var bench = false
var times = []
var draws = []
var primitives = []
var last = 0

func _initialize():
    var args = OS.get_cmdline_user_args()
    if "--portrait" in args:
        root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
        root.content_scale_size = Vector2i(720,900)
        root.size = root.content_scale_size
    out = args[args.find("--office-review")+1]
    stills = "--stills" in args
    bench = "--bench" in args
    game = load("res://records/office.tscn").instantiate()
    root.add_child(game)
    root.add_child(camera)
    camera.fov = 48.
    camera.near = .08
    camera.far = 1050.
    last = Time.get_ticks_usec()

func _process(_dt):
    if not game.is_node_ready(): return false
    if frame == 0:
        game.silence()
        game.ui.root.hide()
        var args = OS.get_cmdline_user_args()
        var use_engine = "--engine-once" in args or "--engine-live" in args
        if "street_reflections" in game:
            game.street_reflections.enabled = not (use_engine or "--bake-only" in args or "--atlas-only" in args)
            if bench: game.street_reflections.process_mode = Node.PROCESS_MODE_ALWAYS
        if "--bake-only" in args or use_engine:
            for n in game.world.harbour.find_children("*","MeshInstance3D",true,false):
                var material = n.material_override as ShaderMaterial
                if material and material.shader.resource_path in ["res://records/harbour_paving.gdshader","res://roadkit/asphalt.gdshader","res://records/harbour_water.gdshader"]:
                    material.set_shader_parameter("reflection_weight",0.)
                    if use_engine: n.set_layer_mask_value(20,true)
        if use_engine: studio_probe("--engine-live" in args)
        # Isolate rendering cost at an identical pose and visibility. The public browser
        # benchmark separately exercises the moving crowd, traffic and mission interface.
        if bench: game.process_mode = Node.PROCESS_MODE_DISABLED
    var now = Time.get_ticks_usec()
    var hold = 6 if stills else 90
    var index = 1 if bench else frame/hold
    if index >= SHOTS.size():
        game.leave_office()
        return false
    var t = 0. if (stills or bench) else sin((float(frame % hold)/(hold-1)-.5)*PI)
    var shot = SHOTS[index]
    var angle = deg_to_rad(shot[3]+t*11.)
    var pitch = deg_to_rad(shot[4])
    var target:Vector3 = shot[1]
    camera.position = target + Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))*shot[2]
    camera.look_at(target)
    camera.current = true
    if bench:
        if frame>=120:
            times.append(now-last)
            draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
            primitives.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
        if times.size() == 360:
            times.sort()
            draws.sort()
            primitives.sort()
            var data = {"medianUs":times[179],"p95Us":times[341],"frames":times.size(),
                "drawsMedian":draws[179],"primitivesMedian":primitives[179],"gpu":RenderingServer.get_video_adapter_name(),
                "meanFps":1e6*times.size()/times.reduce(func(a,b): return a+b,0.),"resolution":[root.size.x,root.size.y]}
            FileAccess.open(out+"/frames.json",FileAccess.WRITE).store_line(JSON.stringify(data))
            game.leave_office()
    elif frame%hold == hold/2:
        picture(shot[0])
    last = now
    frame += 1
    return false

func picture(name):
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(out+"/"+name+".png")

func studio_probe(live):
    var data = load("res://records/harbour_floor_light.json").data.probes[0]
    var lo = Vector3(data.min[0],data.min[1],data.min[2])
    var hi = Vector3(data.max[0],data.max[1],data.max[2])
    var eye = Vector3(data.at[0],data.at[1],data.at[2])
    var probe = ReflectionProbe.new()
    probe.size = hi-lo
    probe.position = (lo+hi)*.5
    probe.origin_offset = eye-probe.position
    probe.box_projection = true
    probe.max_distance = 96.
    probe.enable_shadows = false
    probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
    probe.reflection_mask = 1<<19
    probe.update_mode = ReflectionProbe.UPDATE_ALWAYS if live else ReflectionProbe.UPDATE_ONCE
    game.world.add_child(probe)
