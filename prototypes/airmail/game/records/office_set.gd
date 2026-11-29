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
var horizon
var last_clock = 0.
var traffic = []
var car
var official_car
var motor_gate
var office_shell
var reading_room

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
    lighting()
    ground()
    office()
    reading_hall()
    frontages()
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
    env.fog_depth_begin = 55.
    env.fog_depth_end = 470.
    env.fog_density = .84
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
    slab.size = Vector2(58,51)
    var paving = model(self,slab,Vector3(0,0,-8.5),Vector3.ONE,0,near_mat)
    paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    preload("res://records/office_neighbours.gd").new().build(self)
    var foundry = paint("casting","#ffffff")
    foundry.albedo_texture = preload("res://assets/paving_cast.jpg")
    foundry.roughness_texture = preload("res://assets/paving_cast_orm.png")
    foundry.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
    var shop = group("Drainage at the sill and delivery gutter")
    var b = Build.new(shop,finishes)
    for rec in [["DoorSaddle",-16.55,-9.1,90.],["Channel",12.2,-8.2,90.],
            ["Channel",12.2,-9.68,90.],["PneumaticCover",-15.6,-12.3,0.],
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
    letter(reading_room,"R E A D I N G    R O O M",Vector3(0,2.34,-11.65),.17,"#ffde9d")

func frontages():
    var cafe = group("Corner café")
    var corner = Vector3(-21.35,-.90,3.)
    heritage.place(cafe,"CornerCafe",corner)
    heritage.place(cafe,"CornerCafeGlass",corner,0.,Vector3.ONE,false)
    var terrace = [Vector3(-10.97,0,.50),Vector3(-10.97,0,6.12)]
    heritage.row(cafe,"TulipTable",terrace,PI*.5)
    heritage.row(cafe,"Parasol",terrace)
    heritage.row(cafe,"TulipTable",[Vector3(-21.3,0,5.3),Vector3(-24.1,0,5.6)],-.55)
    heritage.row(cafe,"FlowerTrough",[Vector3(-21.6,0,7.85),Vector3(-24.2,0,7.85)],0.,Vector3(.95,.75,.68))
    occluders.append([cafe,[AABB(Vector3(-30.4,0,-3.04),Vector3(18.5,4.4,10.48))]])
    for side in [-1,1]:
        var house = group("Dispatch" if side < 0 else "Motor pool")
        var x = -20.4 if side < 0 else 22.1
        var angle = PI*.5 if side < 0 else -PI*.5
        for j in 3:
            var piece = "BookingVault_L1" if j == 1 and side < 0 else "RibbonBay_L1"
            model(house,library[piece],Vector3(x,0,-19.0+j*6.2),Vector3(.99,.86,.78),angle)
        var bounds = AABB(Vector3(x-3.25,0,-22.2),Vector3(6.5,10.6,19.))
        occluders.append([house,[bounds]])
        var p = Vector3(x-side*1.30,3.05,-12.8)
        letter(house,"D I S P A T C H" if side<0 else "M O T O R   P O O L",p,.25,"#ffe6ba",angle)
    model(self,library["LetterBox_L1"],Vector3(-16.2,0,-8.15),Vector3.ONE*.91,PI*.5)
    for x in [-5.56,5.57]:
        model(self,library["Bench_L1"],Vector3(x,0,-1.98),Vector3.ONE)
    var perimeter = group("Registry terraces")
    # Original curved corners, balconies and portholes form complete street walls
    # across the service lane, with a break through to the upland civic centre.
    model(perimeter,library["Rotunda_L2"],Vector3(-28,0,-40),Vector3(1.51,1.64,1.51),.16).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    heritage.row(perimeter,"BalconyBay",[Vector3(-19,0,-38),Vector3(-12.3,0,-38),Vector3(18.5,0,-42)],0.,Vector3(1.12,.76,.88))
    heritage.row(perimeter,"PortWindow",[Vector3(-5.65,0,-38),Vector3(25.1,0,-42)],0.,Vector3(1.1,.76,.88))
    heritage.place(perimeter,"CornerTurret",Vector3(34,0,-44),-.28,Vector3.ONE*.89,false)
    occluders.append([perimeter,[AABB(Vector3(-36.5,0,-49),Vector3(35,26,15)),AABB(Vector3(15,0,-56),Vector3(26,60,16))]])
    for i in 3:
        model(perimeter,library["Rotunda_L2"],Vector3(-36.+i*40,0.,-60.),Vector3(1.4,1.36,1.4)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    model(self,library["ParcelTrolley_L1"],Vector3(-16.04,0,-10.5),Vector3.ONE*.83,.32)

func street():
    var public_space = group("The fountain walk")
    heritage.place(public_space,"AtomFountain",Vector3(-1.05,0,1.78),.17,Vector3.ONE*.51)
    heritage.row(public_space,"FlowerTrough",[
        Vector3(-7.50,0,-2.90),Vector3(-4.92,0,-2.90),Vector3(4.92,0,-2.90),Vector3(7.50,0,-2.90),
        Vector3(15.45,0,4.72)],0.,Vector3(1.,.94,.85))
    heritage.row(public_space,"Cypress",[Vector3(-7.79,0,-2.92),Vector3(7.82,0,-2.92),Vector3(16.8,0,-12.8),Vector3(-16.3,0,-20.)],0.,Vector3.ONE*.86)
    heritage.row(public_space,"PlazaLamp",[Vector3(-8.35,0,8.47),Vector3(7.83,0,8.47),Vector3(-16,0,-4.2),Vector3(17.3,0,-19.)])
    for rec in [[-7.1,7.4,.68],[8.9,5.2,.77],[-15.8,-23.6,.7],[16.4,-16.2,.81]]:
        var palm = PALM.instantiate()
        public_space.add_child(palm)
        palm.position = Vector3(rec[0],0,rec[1])
        palm.scale = Vector3.ONE * rec[2]
    horizon = preload("res://harbour_horizon.gd").new()
    add_child(horizon)
    horizon.scale = Vector3(1.65,1.25,1.65)
    horizon.setup()
    var background = group("Outer Harbour")
    var skyline_batch = SurfaceTool.new()
    skyline_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
    for r in [["StepSpire",-130.,-380.,133.],["CivicFins",-220.,-440.,152.],
            ["Needle",92.,-420.,171.],["Starburst",246.,-345.,117.]]:
        var mesh = library[r[0]]
        var bounds: AABB = mesh.get_aabb()
        var factor = r[3]/bounds.size.y
        skyline_batch.append_from(mesh,0,Transform3D(Basis().scaled(Vector3.ONE*factor),Vector3(r[1],-bounds.position.y*factor,r[2])))
    var skyline = model(background,skyline_batch.commit(),Vector3.ZERO,Vector3.ONE,0,finishes.skyline)
    skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    car = heritage.place(public_space,"GetawaySedan",Vector3(-.28,0,11.07),PI*.5)
    official_car = heritage.place(public_space,"OfficialSedan",Vector3(14.55,0,-.7),.05)
    motor_gate = group("Motor pool barrier")
    var gate = Build.new(motor_gate,finishes)
    gate.beam(Vector3(0,.7,0),Vector3(10.2,.7,0),.077,"metal")
    gate.beam(Vector3(0,.88,0),Vector3(10.2,.88,0),.036,"rose")
    gate.finish()
    motor_gate.position = Vector3(8.38,0,-5.7)
    for k in 3:
        var vehicle = heritage.place(background,["HarbourTram","OfficialSedan","GetawaySedan"][k],Vector3.ZERO,PI/2,Vector3.ONE,false)
        traffic.append(vehicle)

func street_time(t):
    horizon.advance(clampf(t-last_clock,0.,.25))
    last_clock = t
    for i in traffic.size():
        var x = fposmod(t*(2.2+i*.62)+i*29.0,102.)-51.
        traffic[i].position = Vector3(x,.012,13.99+i*1.25)
