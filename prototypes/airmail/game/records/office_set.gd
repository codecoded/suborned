extends Node3D

const Build = preload("res://court_builder.gd")
const KIT = preload("res://assets/meridian.glb")
const SKYLINE = preload("res://assets/sky_district.glb")
const CASTS = preload("res://assets/court_castings.glb")
const PALM = preload("res://assets/palm.glb")
const HORIZON = preload("res://horizon_surface.gdshader")
var library = {}
var finishes = {}
var occluders = []
var heritage = preload("res://records/office_heritage.gd").new()
var layout
var interiors = preload("res://records/office_interiors.gd").new()
var streets = preload("res://records/office_streets.gd").new()
var traffic = []
var car
var official_car
var motor_gate
var office_shell
var reading_room
var reading_wicket

func paint(key, colour, metal = 0., rough = .72):
    var m = StandardMaterial3D.new()
    m.albedo_color = Color(colour)
    m.metallic = metal
    m.roughness = rough
    finishes[key] = m
    return m

func group(title):
    var n = Node3D.new()
    n.name = title
    add_child(n)
    return n

func model(parent, mesh, pos, size = Vector3.ONE, heading = 0., mat = null):
    var n = MeshInstance3D.new()
    n.mesh = mesh
    parent.add_child(n)
    n.transform = Transform3D(Basis(Vector3.UP,heading).scaled_local(size),pos)
    if mat: n.material_override = mat
    return n

func solid(b, mesh, at, size, mat):
    var src = mesh.get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(0)
    var temp = ArrayMesh.new()
    temp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
    b.tool(mat).append_from(temp,0,Transform3D(Basis().scaled(size),at))

func cylinder(b, at, size, mat):
    var m = CylinderMesh.new()
    m.top_radius = .5
    m.bottom_radius = .5
    m.height = 1.
    m.rings = 0
    m.radial_segments = 28
    solid(b,m,at,size,mat)

func rounded(b, at, w, h, depth, radius, mat):
    b.box(at,Vector3(w-radius*2,h,depth),mat)
    b.box(at,Vector3(w,h,depth-radius*2),mat)
    for sx in [-1,1]:
        for sz in [-1,1]:
            cylinder(b,at+Vector3(sx*(w*.5-radius),0,sz*(depth*.5-radius)),Vector3(radius*2,h,radius*2),mat)

func letter(parent, words, at, metre, colour, heading=0.):
    var l = Label3D.new()
    l.text = words
    l.font_size = 68
    l.pixel_size = metre / 68.
    l.modulate = Color(colour)
    l.outline_size = 0
    l.double_sided = false
    parent.add_child(l)
    l.position = at
    l.rotation.y = heading

func _ready():
    for scene in [KIT, SKYLINE, CASTS]:
        var nodes = scene.instantiate()
        for child in nodes.find_children("*","MeshInstance3D",true,false):
            library[String(child.name)] = child.mesh
        nodes.free()
    paint("stone","#f0d9ae",0.,.81)
    paint("ivory","#f7e9cc",0.,.76)
    paint("teal","#427d78",.11,.48)
    paint("glass","#447677",.35,.23)
    paint("foliage","#667951",0.,.94)
    paint("asphalt","#656a66",0.,.95)
    paint("dark","#284644",.22,.64)
    paint("metal","#bbc5bc",.64,.32)
    paint("brass","#c8a366",.45,.43)
    paint("rose","#be654d",.12,.57)
    var lamp = paint("lamp","#ffe0a1")
    lamp.emission_enabled = true
    lamp.emission = Color("#ffc47b")
    lamp.emission_energy_multiplier = .52
    var skyline = ShaderMaterial.new()
    skyline.shader = HORIZON
    finishes.skyline = skyline
    interiors.finishes(self)
    lighting()
    ground()
    office()
    reading_hall()
    layout.rooms.setup(self)
    interiors.records(self,reading_room)
    interiors.dispatch(self,layout.rooms.dispatch_room)
    streets.build(self,layout)
    street()

func lighting():
    var env = Environment.new()
    var sky = Sky.new()
    var sky_mat = ShaderMaterial.new()
    sky_mat.shader = preload("res://records/office_sky.gdshader")
    sky_mat.set_shader_parameter("reflections",preload("res://assets/arcade_reflection.jpg"))
    sky_mat.set_shader_parameter("harbour",preload("res://assets/far_quays.png"))
    sky_mat.set_shader_parameter("daylight",preload("res://assets/sky.hdr"))
    sky.sky_material = sky_mat
    env.sky = sky
    env.background_mode = Environment.BG_SKY
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_DEPTH
    env.fog_depth_begin = 85.
    env.fog_depth_end = 1160.
    env.fog_density = .72
    env.fog_light_color = Color("#b6ced5")
    env.fog_sky_affect = .0
    env.background_energy_multiplier = .97
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#d1e0e2")
    env.ambient_light_energy = .42
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.tonemap_exposure = .82
    env.tonemap_white = 5.5
    var world = WorldEnvironment.new()
    world.environment = env
    add_child(world)
    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-32,-47,0)
    sun.light_color = Color("#fff0d9")
    sun.light_energy = .65
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_max_distance = 46.
    add_child(sun)

func ground():
    var near_mat = paint("paving","#ffffff")
    near_mat.albedo_texture = preload("res://records/civic_paving.jpg")
    near_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    var slab = PlaneMesh.new()
    slab.size = Vector2(136,85)
    var paving = model(self,slab,Vector3(-36,0,-18.5),Vector3.ONE,0,near_mat)
    paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    preload("res://records/office_neighbours.gd").new().build(self)
    var foundry = paint("casting","#ffffff")
    foundry.albedo_texture = preload("res://assets/paving_cast.jpg")
    foundry.roughness_texture = preload("res://assets/paving_cast_orm.png")
    foundry.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
    var shop = group("Drainage at the sill and delivery gutter")
    var b = Build.new(shop,finishes)
    for rec in [["DoorSaddle",-13.65,-29.50,90.],["Channel",12.2,-8.2,90.],
            ["Channel",12.2,-9.68,90.],["PneumaticCover",-12.72,-32.1,0.],
            ["VaultLights",-2.4,-2.8,0.],["VaultLights",2.4,-2.8,0.]]:
        b.tool("casting").append_from(library[rec[0]+"_L1"],0,Transform3D(Basis(Vector3.UP,deg_to_rad(rec[3])),Vector3(rec[1],.018,rec[2])))
    b.finish()

func office():
    office_shell = group("Civic Records Office")
    var centre = Vector3(0,0,-14)
    heritage.place(office_shell,"RecordsTower",centre)
    heritage.place(office_shell,"TowerGarden",centre,0.,Vector3.ONE,false)
    heritage.place(office_shell,"PublicPortal",Vector3(0,0,-3.5))
    heritage.place(office_shell,"MotorPortal",Vector3(11.48,0,-14),PI*.5)
    letter(office_shell,"C I V I C   R E C O R D S",Vector3(0,4.735,-1.69),.265,"#fff0cf")
    # Only the two end towers rise above the roof garden.
    occluders.append([office_shell,[
        AABB(Vector3(-8.5,0,-24.5),Vector3(17,15.5,21)),
        AABB(Vector3(-11.85,0,-17.1),Vector3(6.3,38,6.2)),
        AABB(Vector3(5.55,0,-17.1),Vector3(6.3,38,6.2))]])

func reading_hall():
    reading_room = group("Public reading room")
    reading_room.position.y = .75
    reading_room.hide()
    var b = Build.new(reading_room,finishes)
    b.box(Vector3(0,.04,-8.16),Vector3(8.15,.08,7.05),"dark")
    b.box(Vector3(0,.05,-4.0),Vector3(3.0,.10,2.15),"stone")
    # The exposed landing meets the original portal's six 125 mm risers.
    for i in 6:
        var rise = (6-i)*.125
        b.box(Vector3(0,rise*.5-.75,-2.+i*.36),Vector3(4.60,rise,.36),"stone")
    # A brass index runs from the doors to the enquiry desk across the terrazzo.
    for x in [-2.82,-1.18,1.18,2.82]:
        b.box(Vector3(x,.088,-7.92),Vector3(.032,.012,5.85),"brass")
    for z in [-10.25,-8.6,-6.25,-5.6]:
        b.box(Vector3(0,.088,z),Vector3(7.7,.012,.033),"brass")
    b.box(Vector3(0,1.47,-11.78),Vector3(8.15,2.94,.2),"teal")
    for side in [-1,1]:
        var x = 3.95 * side
        b.box(Vector3(x,.46,-8.4),Vector3(.18,.92,6.8),"stone")
        b.box(Vector3(x,.94,-8.4),Vector3(.23,.055,6.8),"brass")
        # Wall-mounted card catalogue. Each brass pull belongs to a drawer.
        for bay in 2:
            var cx = side*(1.77+bay*1.41)
            b.box(Vector3(cx,1.4,-11.58),Vector3(1.34,2.28,.28),"dark")
            for row in 5:
                var y=.55+row*.36
                b.box(Vector3(cx,y,-11.38),Vector3(1.22,.32,.13),"teal")
                b.box(Vector3(cx,y,-11.29),Vector3(.31,.08,.045),"brass")
            b.box(Vector3(cx,2.55,-11.38),Vector3(1.34,.055,.17),"lamp")
    rounded(b,Vector3(0,.57,-10.99),4.95,1.06,.9,.23,"stone")
    rounded(b,Vector3(0,1.12,-10.95),5.11,.11,1.06,.24,"brass")
    b.box(Vector3(-.71,1.208,-10.65),Vector3(.35,.04,.27),"ivory",.16)
    b.box(Vector3(-.69,1.24,-10.7),Vector3(.31,.025,.24),"rose",.11)
    for x in [-1.86,1.86]:
        cylinder(b,Vector3(x,1.38,-11.03),Vector3(.08,.48,.08),"brass")
        rounded(b,Vector3(x,1.66,-11.03),.66,.14,.29,.11,"lamp")
    b.finish()
    reading_wicket = Node3D.new()
    reading_room.add_child(reading_wicket)
    var wicket = Build.new(reading_wicket,finishes)
    for x in [-1.3,1.3]:
        cylinder(wicket,Vector3(x,.52,-6.13),Vector3(.14,1.04,.14),"brass")
    wicket.beam(Vector3(-1.3,.78,-6.13),Vector3(1.3,.78,-6.13),.049,"brass")
    wicket.box(Vector3(0,.80,-6.13),Vector3(1.05,.40,.075),"teal")
    wicket.finish()
    letter(reading_wicket,"BY APPOINTMENT",Vector3(0,.80,-6.08),.096,"#ffde9d")
    letter(reading_room,"R E A D I N G    R O O M",Vector3(0,2.34,-11.65),.17,"#ffde9d")

func street():
    var plan = layout.PLAN.data
    car = heritage.place(self,"GetawaySedan",layout.place(plan.getaway),PI*.5)
    official_car = heritage.place(self,"OfficialSedan",layout.place(plan.official),0.)
    motor_gate = group("Motor pool barrier")
    var gate = Build.new(motor_gate,finishes)
    gate.beam(Vector3(0,.7,0),Vector3(7.65,.7,0),.077,"metal")
    gate.beam(Vector3(0,.88,0),Vector3(7.65,.88,0),.036,"rose")
    gate.finish()
    motor_gate.position = Vector3(8.08,0,-5.7)
    for i in 5:
        var piece = ["HarbourTram","OfficialSedan","GetawaySedan"][i%3]
        traffic.append(heritage.place(self,piece,Vector3.ZERO,PI*.5,Vector3.ONE,false))

func street_time(t):
    streets.advance(t)
    for i in traffic.size():
        var forward = i%2 == 0
        var x = fposmod(t*(2.6+i*.44)+i*43.,210.)-96.
        traffic[i].position = Vector3(x if forward else 20.-x,.014,10.45 if forward else 14.7)
        traffic[i].rotation.y = PI*.5 if forward else -PI*.5
