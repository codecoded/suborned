extends SceneTree

# Photograph the actual cast meshes under one soft registry portrait light.
var actors = []
var current
var frame = 0
var slot = 0
var atlas = Image.create_empty(6*112,128,false,Image.FORMAT_RGBA8)
var output = ""

func _initialize():
    for value in OS.get_cmdline_user_args():
        if value.begins_with("out="): output = value.trim_prefix("out=")
    actors = load("res://records/office_people.gd").VIEWS
    root.size = Vector2i(224,256)
    var env = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("#35514d")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#e1ddd2")
    env.ambient_light_energy = .64
    var world = WorldEnvironment.new()
    world.environment = env
    root.add_child(world)
    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-29,27,0)
    sun.light_energy = .65
    root.add_child(sun)
    var cam = Camera3D.new()
    root.add_child(cam)
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    cam.size = .91
    cam.position = Vector3(.17,1.52,2.8)
    cam.look_at(Vector3(0,1.45,0))
    replace_actor()

func replace_actor():
    if current: current.free()
    current = actors[slot].instantiate()
    root.add_child(current)
    current.rotation.y = -.16

func _process(_dt):
    frame += 1
    if frame%4 != 3: return false
    capture()
    return false

func capture():
    await RenderingServer.frame_post_draw
    var im = root.get_texture().get_image()
    im.resize(112,128,Image.INTERPOLATE_LANCZOS)
    im.convert(Image.FORMAT_RGBA8)
    atlas.blit_rect(im,Rect2i(0,0,112,128),Vector2i(slot*112,0))
    slot += 1
    if slot==6:
        atlas.save_png(output)
        quit()
    else: replace_actor()
