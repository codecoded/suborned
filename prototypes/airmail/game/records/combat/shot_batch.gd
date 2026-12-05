extends MultiMeshInstance3D

enum Tile {PISTOL, CARBINE, RIVAL, CORE, TRACER, RIVAL_TRACER, DUST, SMOKE, CLOTH, STONE, SPARK, GLASS, ARC, FIBRE}
const CAPACITY = 160

class Particle:
    var tile: int
    var born: float
    var life: float
    var origin: Vector3
    var velocity: Vector3
    var gravity: float
    var axis: Vector3
    var initial: Vector2
    var final_size: Vector2
    var opacity: float
    var roll: float
    var spin: float

var particles: Array[Particle] = []
var count := 0
var time := 0.

func _init():
    name = "Street shot effects"
    var ink := ShaderMaterial.new()
    ink.shader = preload("res://records/combat/shot_sprite.gdshader")
    ink.set_shader_parameter("sheet",preload("res://records/combat/shot_atlas.png"))
    var card := QuadMesh.new()
    card.material = ink
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data = true
    multimesh.mesh = card
    multimesh.instance_count = CAPACITY
    multimesh.visible_instance_count = 0
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for i in CAPACITY: particles.append(Particle.new())
    hide()

func emit(tile: int, at: Vector3, velocity: Vector3, gravity: float, axis: Vector3,
        size: Vector2, end_size: Vector2, life: float, delay: float,
        opacity := 1., roll := 0., spin := 0.):
    if count >= CAPACITY: return
    var p := particles[count]
    count += 1
    p.tile = tile
    p.born = time + delay
    p.life = life
    p.origin = at
    p.velocity = velocity
    p.gravity = gravity
    p.axis = axis
    p.initial = size
    p.final_size = end_size
    p.opacity = opacity
    p.roll = roll
    p.spin = spin

func clear():
    count = 0
    time = 0.
    multimesh.visible_instance_count = 0
    hide()

func advance(dt: float):
    time += dt
    var i := 0
    while i < count:
        var p := particles[i]
        if time >= p.born+p.life:
            count -= 1
            particles[i] = particles[count]
            particles[count] = p
        else:
            i += 1

func paint():
    if count == 0:
        if visible:
            multimesh.visible_instance_count = 0
            hide()
        return
    var visible_cards := 0
    var bounds := AABB()
    # Lay vapour down before the luminous details sharing the same draw.
    for layer in 2:
        for i in count:
            var p := particles[i]
            var soft := p.tile >= Tile.DUST and p.tile <= Tile.CLOTH
            if soft != (layer == 0): continue
            var age := time-p.born
            if age < 0.: continue
            var u := clampf(age/p.life,0.,1.)
            var at := p.origin + p.velocity*age + Vector3.DOWN*(.5*p.gravity*age*age)
            var size := p.initial.lerp(p.final_size,u)
            var fade := 1.-smoothstep(.26 if soft else .48,1.,u)
            if soft: fade *= smoothstep(0.,.15,u)
            var aligned := p.axis != Vector3.ZERO
            var axis := p.axis if aligned else Vector3.RIGHT
            var up := Vector3.UP
            if aligned:
                up = (Vector3.BACK if absf(axis.y)>.95 else Vector3.UP).slide(axis).normalized()
            var pose := Basis(axis*size.x, up*size.y, axis.cross(up))
            multimesh.set_instance_transform(visible_cards,Transform3D(pose,at))
            multimesh.set_instance_custom_data(visible_cards,Color((p.tile+.5)/16.,p.opacity*fade,
                float(aligned),fposmod(p.roll+p.spin*age,TAU)/TAU))
            bounds = AABB(at,Vector3.ZERO) if visible_cards==0 else bounds.expand(at)
            visible_cards += 1
    # The shader rotates cards toward the camera, outside their unrotated bounds.
    multimesh.custom_aabb = bounds.grow(2.)
    multimesh.visible_instance_count = visible_cards
    visible = visible_cards > 0


func warm_material(camera: Camera3D):
    # A transparent card in the opening frustum exercises this exact GL pipeline
    # on the loader's existing first draw, before a player's first fire order.
    var at := camera.global_position-camera.global_basis.z*2.
    emit(Tile.CORE,at,Vector3.ZERO,0.,Vector3.ZERO,Vector2.ONE*.05,Vector2.ONE*.05,.05,0.,0.)
    paint()
