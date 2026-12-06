extends RefCounted

const KIT = preload("res://roadkit/crossings/crossings.scn")
const BODY = preload("res://roadkit/crossings/crossing.gdshader")
const OPTICS = preload("res://roadkit/crossings/optics.gdshader")
const FACE = preload("res://roadkit/crossings/signal_atlas_v1.png")
const RING = preload("res://roadkit/crossings/signal_ring_v2.png")
const NICKEL = preload("res://roadkit/crossings/cross_bezel_v1.png")
const HARBOUR = preload("res://assets/arcade_reflection.jpg")
enum { WALK, CLEARING, STOP, ARRIVING }
const WALK_END = 6.8
const CLEAR_END = 10.8
const ARRIVE_AT = 14.
const PERIOD = 17.
const WALK_ASPECT = Vector4(WALK,-1.,1.,1.)
const STOP_ASPECT = Vector4(STOP,-1.,1.,1.)

static func cycle(clock:float, phase:int) -> Vector4:
    var t = fposmod(clock+phase*7.2,PERIOD)
    if t<WALK_END: return WALK_ASPECT
    var left:float
    var count:float
    var state:int
    if t<CLEAR_END:
        state = CLEARING
        left = CLEAR_END-t
        count = ceilf(24.*left/(CLEAR_END-WALK_END)-.00001)
    elif t<ARRIVE_AT: return STOP_ASPECT
    else:
        state = ARRIVING
        left = PERIOD-t
        count = floorf(24.*(t-ARRIVE_AT)/(PERIOD-ARRIVE_AT))
    var rim = .16 if left<=3. and fposmod(clock*2.,1.)>=.5 else 1.
    return Vector4(state,ceilf(left-.00001),count/24.,rim)

static func install(host, crossings):
    var library = KIT.instantiate()
    for c in crossings:
        var centre = Node3D.new()
        centre.name = "Crossing %s %s" % [c.at.x,c.at.y]
        host.add_child(centre)
        centre.position = Vector3(c.at.x,0.,c.at.y)
        centre.rotation.y = atan2(c.axis.x,c.axis.y)
        var body = ShaderMaterial.new()
        body.shader = BODY
        body.set_shader_parameter("pictograms", FACE)
        body.set_shader_parameter("clock_map", RING)
        body.set_shader_parameter("bezel", NICKEL)
        body.set_shader_parameter("harbour", HARBOUR)
        var optics = ShaderMaterial.new()
        optics.shader = OPTICS
        c.materials = [body,optics]
        var key = "Crossing%d" % c.slot
        for tier in ["","_L1"]:
            var group = library.get_node(key+tier)
            for template in group.get_children():
                var mesh = MeshInstance3D.new()
                mesh.name = String(template.name)+tier
                mesh.mesh = template.mesh
                if template.name == &"Shadow":
                    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
                    mesh.visibility_range_end = 85.
                    centre.add_child(mesh)
                    continue
                var fx = template.name == &"Optics"
                mesh.material_override = optics if fx else body
                mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                # Identical switching origin for the solid and the projection. Glyphs and LED spacing survive both tiers.
                mesh.custom_aabb = AABB(Vector3(-c.width-1.25,-.20,-c.half-3.),Vector3(c.width*2.+2.5,3.35,c.half*2.+6.))
                mesh.visibility_range_begin = 37. if tier else 0.
                mesh.visibility_range_end = 0. if tier else 37.
                centre.add_child(mesh)
    library.free()

static func set_aspect(c, value:Vector4):
    if c.aspect == value: return
    c.aspect = value
    for material in c.materials: material.set_shader_parameter("aspect",value)
