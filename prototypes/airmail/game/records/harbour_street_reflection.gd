extends Node
# Optional reference camera for comparing the baked water with moving street reflections.
const LAYER = 18
const LAYER_MASK = 1 << (LAYER-1)
var target: SubViewport
var mirror: Camera3D
var proxy: Node3D
var materials: Array
var game
var age = 1.
var active = false
var enabled = true
var last_eye = Transform3D.IDENTITY
var water_bounds: Array[AABB] = []

func setup(office, finishes):
    game = office
    materials = finishes
    var args = OS.get_cmdline_user_args()
    if DisplayServer.get_name()=="headless" or "--live-water" not in args or "--atlas-only" in args:
        set_process(false)
        return
    target = SubViewport.new()
    mirror = Camera3D.new()
    proxy = load("res://records/harbour_mirrors.scn").instantiate()
    proxy.hide()
    game.world.add_child(proxy)
    for n in game.world.harbour.find_children("*","MeshInstance3D",true,false):
        var section = String(n.get_parent().name)
        var kind = String(n.name).get_slice("_",0)
        if kind=="water":
            var extent: AABB = n.global_transform * n.get_aabb()
            water_bounds.append(extent.grow(2.25)) # Includes the wet mosaic and the fountain spray.
            continue
        if section in ["sidewalk","carriageway"] or kind in ["pavers","floorwork","walnut","distant","glass","liftglass"]: continue
        if section!="city" or kind in ["viaduct","arcade","opal"]:
            n.set_layer_mask_value(LAYER,true)
    for child in game.world.harbour.get_node("cafe").get_children():
        if child is MultiMeshInstance3D: child.set_layer_mask_value(LAYER,true)
    for n in game.people.find_children("*","GeometryInstance3D",true,false):
        if n is MeshInstance3D or n is MultiMeshInstance3D: n.set_layer_mask_value(LAYER,true)
    target.size = Vector2i(384,216)
    target.transparent_bg = true
    target.render_target_update_mode = SubViewport.UPDATE_DISABLED
    target.world_3d = game.get_world_3d()
    add_child(target)
    target.add_child(mirror)
    mirror.cull_mask = LAYER_MASK
    mirror.current = true
    var env = game.world.find_children("*","WorldEnvironment",true,false)[0].environment.duplicate()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0,0,0,0)
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    env.tonemap_exposure = .32
    env.adjustment_enabled = false
    mirror.environment = env
    for m in materials: m.set_shader_parameter("street_image",target.get_texture())
    process_priority = 100

func water_in_view(eye: Camera3D, depth: float) -> bool:
    var mirror_eye = eye.global_position
    var forward = -eye.global_basis.z
    mirror_eye.y *= -1.
    forward.y *= -1.
    var planes: Array[Plane] = []
    for bounds in water_bounds:
        var centre = bounds.get_center()
        var half_size = bounds.size*.5
        var z = forward.dot(centre-mirror_eye)
        var radius = forward.abs().dot(half_size)
        if z+radius<0. or z-radius>depth: continue
        # Only a receiver visible to the player's lens can use a mirror update.
        if planes.is_empty(): planes = eye.get_frustum()
        var visible = true
        for plane in planes:
            if plane.distance_to(centre)>plane.normal.abs().dot(half_size):
                visible = false
                break
        if visible: return true
    return false

func _process(delta):
    if not mirror: return
    age += delta
    var eye = game.get_viewport().get_camera_3d()
    if eye: eye.set_cull_mask_value(LAYER,false)
    var use = enabled and eye and eye.projection==Camera3D.PROJECTION_PERSPECTIVE and eye.global_position.y<23. and eye.global_position.y>.4 and eye.global_basis.z.y<.91
    var depth = clampf(eye.global_position.y*2.25+34.,38.,76.) if use else 0.
    if use: use = water_in_view(eye,depth)
    if use != active:
        active = use
        for m in materials: m.set_shader_parameter("street_enabled",active)
        proxy.visible = active
        if not active: target.render_target_update_mode = SubViewport.UPDATE_DISABLED
        age = 1.
    if not active: return
    var moving = last_eye.origin.distance_squared_to(eye.global_position)>.0004 or last_eye.basis.z.dot(eye.global_basis.z)<.999996
    var interval = 1./24. if moving else 1./12.
    if age < interval: return
    age = fmod(age,interval)
    last_eye = eye.global_transform
    var viewport_size = game.get_viewport().get_visible_rect().size.max(Vector2.ONE)
    var height = clampi(roundi(384.*viewport_size.y/maxf(viewport_size.x,1.)),128,512)
    target.size = Vector2i(384,height)
    mirror.fov = eye.fov
    mirror.keep_aspect = eye.keep_aspect
    mirror.near = .12
    mirror.far = depth
    var at = eye.global_position
    at.y = -at.y
    var forward = -eye.global_basis.z
    var up = eye.global_basis.y
    forward.y = -forward.y
    up.y = -up.y
    mirror.look_at_from_position(at,at+forward,up)
    var projector = mirror.get_camera_projection()*Projection(mirror.global_transform.affine_inverse())
    for m in materials:
        m.set_shader_parameter("street_projector",projector)
        m.set_shader_parameter("street_depth",depth)
    target.render_target_update_mode = SubViewport.UPDATE_ONCE
