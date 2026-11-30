extends Node
# One small camera serves districts with glossy street surfaces. Honed Crown stone
# and the upper decks take their reflections from the baked district captures.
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
var live_districts: Array[Rect2] = []

func setup(office, finishes):
    game = office
    materials = finishes
    if DisplayServer.get_name()=="headless" or "--atlas-only" in OS.get_cmdline_user_args(): return
    for district in game.nav.HARBOUR.data.regions:
        if district.id == "crown": continue
        var r = district.bounds
        live_districts.append(Rect2(r[0],r[1],r[2],r[3]))
    target = SubViewport.new()
    mirror = Camera3D.new()
    proxy = preload("res://records/harbour_mirrors.scn").instantiate()
    proxy.hide()
    game.world.add_child(proxy)
    for n in game.world.harbour.find_children("*","MeshInstance3D",true,false):
        var section = String(n.get_parent().name)
        var kind = String(n.name).get_slice("_",0)
        if section in ["sidewalk","carriageway"] or kind in ["pavers","distant","glass","water"]: continue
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

func near_live_district(eye: Camera3D, view_size: Vector2, depth: float) -> bool:
    # Enclose the mirrored frustum down to its far corners, including wide or portrait lenses.
    var aspect = maxf(view_size.x/view_size.y,view_size.y/view_size.x)
    var slope = tan(deg_to_rad(eye.fov*.5))
    var reach = depth*sqrt(1.+slope*slope*(1.+aspect*aspect))
    var p = Vector2(eye.global_position.x,eye.global_position.z)
    for bounds in live_districts:
        if bounds.grow(reach).has_point(p): return true
    return false

func _process(delta):
    if not mirror: return
    age += delta
    var eye = game.get_viewport().get_camera_3d()
    if eye: eye.set_cull_mask_value(LAYER,false)
    var use = enabled and eye and eye.projection==Camera3D.PROJECTION_PERSPECTIVE and eye.global_position.y<23. and eye.global_position.y>.4 and eye.global_basis.z.y<.91
    var viewport_size = game.get_viewport().get_visible_rect().size.max(Vector2.ONE)
    var depth = clampf(eye.global_position.y*2.25+34.,38.,76.) if use else 0.
    if use: use = near_live_district(eye,viewport_size,depth)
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
