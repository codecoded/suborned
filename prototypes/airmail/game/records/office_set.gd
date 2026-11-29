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
var awnings = []
var traffic = []
var front_gate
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
    paint("glass","#477176",.30,.31)
    paint("dark","#284644",.22,.64)
    paint("metal","#bbc5bc",.64,.32)
    paint("brass","#c8a366",.45,.43)
    paint("rose","#be654d",.12,.57)
    paint("water","#4d9b95",.32,.22)
    paint("jade","#456c57",0.,.94)
    var lamp = paint("lamp","#ffe0a1")
    lamp.emission_enabled = true
    lamp.emission = Color("#ffc47b")
    lamp.emission_energy_multiplier = .52
    var windows = paint("rooms","#fff1d9")
    windows.albedo_texture = preload("res://assets/yard_workrooms.jpg")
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
    sky.sky_material = sky_mat
    env.sky = sky
    env.background_mode = Environment.BG_SKY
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
    slab.size = Vector2(50,39)
    var paving = model(self,slab,Vector3(0,0,-2.5),Vector3.ONE,0,near_mat)
    paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var base = BoxMesh.new()
    base.size = Vector3(160,.15,105)
    model(self,base,Vector3(0,-.09,-18),Vector3.ONE,0,paint("district","#a69f8d",0.,.94))
    var foundry = paint("casting","#ffffff")
    foundry.albedo_texture = preload("res://assets/paving_cast.jpg")
    foundry.roughness_texture = preload("res://assets/paving_cast_orm.png")
    foundry.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
    var shop = group("Drainage at the sill and delivery gutter")
    var b = Build.new(shop,finishes)
    for rec in [["DoorSaddle",-10.6,-8.6,90.],["Channel",12.2,-8.2,90.],
            ["Channel",12.2,-9.68,90.],["PneumaticCover",-11.2,-11.8,0.],
            ["VaultLights",-2.4,-2.8,0.],["VaultLights",2.4,-2.8,0.]]:
        b.tool("casting").append_from(library[rec[0]+"_L1"],0,Transform3D(Basis(Vector3.UP,deg_to_rad(rec[3])),Vector3(rec[1],.018,rec[2])))
    b.finish()

func office():
    var root = group("Civic Records Office")
    office_shell = root
    var b = Build.new(root,finishes)
    for side in [-1,1]:
        var x = side * 5.35
        for band in [[.38,.76,7.2,10.8,"stone"],[3.9,6.4,6.8,10.2,"glass"],
                [6.52,.28,7.0,10.6,"teal"],[7.12,.9,7.25,10.7,"ivory"],[7.67,.17,7.32,10.8,"brass"]]:
            rounded(b,Vector3(x,band[0],-9.5),band[2],band[1],band[3],1.25,band[4])
        for j in range(5):
            b.box(Vector3(x-2.65+j*1.3,3.85,-4.37),Vector3(.115,5.55,.18),"metal")
        for h in [2.35,4.65]:
            b.box(Vector3(x,h,-4.29),Vector3(5.9,.13,.27),"ivory")
    rounded(b,Vector3(0,5.75,-8.6),7.45,11.5,9.4,.9,"stone")
    rounded(b,Vector3(0,7.1,-6.29),5.0,13.95,5.35,.56,"teal")
    b.box(Vector3(0,6.1,-3.50),Vector3(3.72,10.4,.24),"glass")
    for i in range(-2,3):
        var peak = 15.2-abs(i)*1.05
        rounded(b,Vector3(i*.79,peak*.5,-4.43),.37,peak,2.15,.15,"ivory")
        b.box(Vector3(i*.79,peak-.9,-3.33),Vector3(.106,1.6,.12),"brass")
    for i in [-1,1]:
        cylinder(b,Vector3(i*2.65,1.42,-2.93),Vector3(.29,2.8,.29),"metal")
    rounded(b,Vector3(0,2.93,-3.42),6.65,.32,2.65,.72,"ivory")
    rounded(b,Vector3(0,2.77,-3.37),6.55,.085,2.55,.67,"lamp")
    rounded(b,Vector3(0,.10,-3.62),5.7,.20,1.7,.42,"stone")
    var orb = SphereMesh.new()
    orb.radius = .5
    orb.height = 1.
    orb.radial_segments = 28
    orb.rings = 12
    solid(b,orb,Vector3(0,8.2,-2.85),Vector3(2.48,2.48,2.48),"metal")
    var ring = TorusMesh.new()
    ring.inner_radius = 1.42
    ring.outer_radius = 1.51
    ring.rings = 38
    ring.ring_segments = 6
    var circ = model(root,ring,Vector3(0,8.2,-2.85),Vector3.ONE,0,finishes.brass)
    circ.rotation.z = .51
    var room_atlas = paint("registry_windows","#d1bc97",0.,.64)
    room_atlas.albedo_texture = preload("res://assets/sorting_rooms.png")
    for side in [-1,1]:
        var x = side * 5.35
        for i in 3:
            var x0 = x-2.33+i*1.58
            b.sheet(Vector3(x0,.84,-4.26),Vector3(x0+1.43,.84,-4.26),
                Vector3(x0+1.43,2.66,-4.26),Vector3(x0,2.66,-4.26),"registry_windows",Rect2(.02+i*.135,.06,.14,.38))
        for h in [3.5,5.55]:
            for j in 6:
                var k=x-2.7+j*1.08
                b.box(Vector3(k,h,-4.20),Vector3(.965,.73,.065),"dark")
                b.box(Vector3(k,h+.27,-4.15),Vector3(.959,.08,.11),"brass")
        rounded(b,Vector3(x,7.73,-9.2),5.95,.28,8.2,.9,"stone")
        rounded(b,Vector3(x,7.90,-9.2),5.58,.18,7.8,.8,"jade")
        for j in 4:
            var z = -11.85+j*1.48
            rounded(b,Vector3(x,8.13,z),2.65,.27,1.32,.25,"ivory")
            b.box(Vector3(x,8.30,z),Vector3(2.42,.12,1.03),"glass")
            b.box(Vector3(x,8.38,z),Vector3(.11,.11,1.09),"metal")
    b.finish(["ivory","stone","teal","glass"])
    letter(root,"C I V I C    R E C O R D S",Vector3(0,3.0,-2.065),.275,"#263e3b")
    front_gate = model(root,BoxMesh.new(),Vector3(0,1.32,-3.72),Vector3(1.95,2.58,.18),0,finishes.dark)
    occluders.append([root,Rect2(-8.8,-15,17.6,11.45),15.2])

func reading_hall():
    reading_room = group("Public reading room")
    reading_room.hide()
    var b = Build.new(reading_room,finishes)
    b.box(Vector3(0,.04,-8.16),Vector3(8.15,.08,7.05),"dark")
    b.box(Vector3(0,.05,-4.0),Vector3(3.0,.10,2.15),"stone")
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
    var c = Build.new(cafe,finishes)
    rounded(c,Vector3(-16.6,2.65,3.15),9.5,5.3,8.0,1.35,"glass")
    for h in [.5,3.35,4.75,5.38]:
        rounded(c,Vector3(-16.6,h,3.15),9.85,.28,8.25,1.36,"ivory" if h > 3.5 else "teal")
    for z in [1.,2.6,4.2,5.8]:
        c.box(Vector3(-11.81,1.94,z),Vector3(.14,2.63,.1),"metal")
    for i in 3:
        var z0 = .04+i*2.02
        c.sheet(Vector3(-11.76,.7,z0+1.85),Vector3(-11.76,.7,z0),
            Vector3(-11.76,2.8,z0),Vector3(-11.76,2.8,z0+1.85),"rooms",Rect2(.02+i*.12,.515,.16,.41))
    for i in 4:
        var x0 = -20.0+i*1.95
        c.sheet(Vector3(x0,.72,7.18),Vector3(x0+1.76,.72,7.18),
            Vector3(x0+1.76,2.88,7.18),Vector3(x0,2.88,7.18),"rooms",Rect2(.02+i*.11,.515,.16,.4))
    for z in [1.25,5.92]:
        cylinder(c,Vector3(-10.5,.73,z),Vector3(.99,.09,.99),"ivory")
        cylinder(c,Vector3(-10.5,.37,z),Vector3(.13,.67,.13),"metal")
        for offset in [-.65,.65]:
            cylinder(c,Vector3(-10.5,.39,z+offset),Vector3(.40,.10,.4),"rose")
            cylinder(c,Vector3(-10.5,.21,z+offset),Vector3(.11,.34,.11),"metal")
    for z in [1.25,5.92]:
        cylinder(c,Vector3(-10.5,1.86,z),Vector3(.06,2.3,.06),"metal")
        var shade = CylinderMesh.new()
        shade.top_radius=.12
        shade.bottom_radius=.98
        shade.height=.28
        shade.rings=0
        shade.radial_segments=12
        solid(c,shade,Vector3(-10.5,2.37,z),Vector3.ONE,"rose")
    rounded(c,Vector3(-12.2,2.95,3.25),3.15,.22,6.2,.64,"rose")
    c.finish(["ivory","glass"])
    letter(cafe,"C A F É",Vector3(-11.48,3.84,3.25),.47,"#ffe2ab",PI/2)
    occluders.append([cafe,Rect2(-21.5,-.85,10.25,8.4),5.7])
    for side in [-1,1]:
        var house = group("Dispatch and reading rooms" if side < 0 else "Motor court")
        var x = -15.6 if side < 0 else 19.3
        for j in range(2):
            var piece = "BookingVault_L1" if j == 0 and side < 0 else "RibbonBay_L1"
            model(house,library[piece],Vector3(x,0,-11.0+j*6.2),Vector3(.96,.7,.72),PI/2 if side<0 else -PI/2)
        occluders.append([house,Rect2(x-3,-14.4,6,12.7),7.4])
        var p = Vector3(-11.97,2.5,-8.7) if side < 0 else Vector3(15.42,2.4,-2.4)
        letter(house,"D I S P A T C H" if side < 0 else "M O T O R   P O O L",p,.23,"#ffe6ba",PI/2 if side<0 else -PI/2)
    var perimeter = group("Archive wings and neighbouring streets")
    for i in 9:
        var id = ["RibbonBay_L2","DispatchBay_L2","RibbonBay_L2"][i%3]
        var unit = model(perimeter,library[id],Vector3(-26.+i*6.4,-.15,-22.5),Vector3(1.05,.68+float(i%3)*.10,.9))
        unit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for i in 4:
        var side = -1 if i < 2 else 1
        var unit = model(perimeter,library["Rotunda_L2"],Vector3(side*(27.+9*(i%2)),0.,-2.+i%2*15.),Vector3(1.2,1.12,1.2))
        unit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    model(self,library["ParcelTrolley_L1"],Vector3(-11.23,0,-10.5),Vector3.ONE*.83,.32)

func street():
    var public_space = group("The fountain walk")
    var b = Build.new(public_space,finishes)
    rounded(b,Vector3(-1.05,.20,1.78),3.8,.40,2.12,.76,"stone")
    rounded(b,Vector3(-1.05,.40,1.78),3.55,.05,1.91,.69,"water")
    for i in range(3):
        cylinder(b,Vector3(-1.9+i*.83,.52,1.78),Vector3(.36,.13,.36),"metal")
        b.beam(Vector3(-1.9+i*.83,.55,1.78),Vector3(-1.76+i*.83,1.19+.34*(i%2),1.75),.043,"water")
    for rec in [[-6.9,-3.55], [6.9,-3.55],[-9.45,7.8],[14.9,4.8]]:
        model(public_space,library["FlowerTrough_L1"],Vector3(rec[0],0,rec[1]),Vector3(.7,.72,.7))
    for rec in [[-7.1,7.4,.68],[8.9,5.2,.77],[-9.6,-15.4,.7],[13.4,-13.6,.81]]:
        var palm = PALM.instantiate()
        public_space.add_child(palm)
        palm.position = Vector3(rec[0],0,rec[1])
        palm.scale = Vector3.ONE * rec[2]
    for x in [-8.4,7.8]:
        b.beam(Vector3(x,0,8.5),Vector3(x,3.9,8.5),.071,"metal")
        b.box(Vector3(x,3.1,8.5),Vector3(.52,1.35,.06),"rose")
        cylinder(b,Vector3(x,3.98,8.5),Vector3(.55,.13,.55),"lamp")
    b.finish(["stone"])
    var background = group("Harbour skyline")
    var skyline_batch = SurfaceTool.new()
    skyline_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
    for r in [["StepSpire",-19,-42,1.15,13.],["CivicFins",-4,-56,1.45,14.],["Needle",8,-48,1.7,8.],
            ["Terrace",16,-34,.83,16.],["Lookout",27,-39,1.1,14.],["Planetarium",-36,-29,.84,21.],["StepSpire",44,-16,.91,16.]]:
        var msh = library[r[0]]
        var bounds: AABB = msh.get_aabb()
        var wide = float(r[4])/maxf(bounds.size.x,bounds.size.z)
        var tall = 21.*r[3]/bounds.size.y
        var scale3 = Vector3(wide,tall,wide)
        skyline_batch.append_from(msh,0,Transform3D(Basis().scaled(scale3),Vector3(r[1],-.18-bounds.position.y*tall,r[2])))
    var skyline = model(background,skyline_batch.commit(),Vector3.ZERO,Vector3.ONE,0,finishes.skyline)
    skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var livery = ShaderMaterial.new()
    livery.shader = preload("res://records/office_vehicle.gdshader")
    livery.set_shader_parameter("enamel",Color("#378c83"))
    livery.set_shader_parameter("street_reflection",preload("res://assets/arcade_reflection.jpg"))
    car = model(public_space,library.TealCab,Vector3(-.3,.44,11.05),Vector3.ONE*.71,PI*.5,livery)
    var council = livery.duplicate()
    council.set_shader_parameter("enamel",Color("#c46a50"))
    official_car = model(public_space,library.CoralCab,Vector3(14.55,.38,-.7),Vector3.ONE*.62,.05,council)
    motor_gate = group("Motor pool barrier")
    var gate = Build.new(motor_gate,finishes)
    gate.beam(Vector3(0,.7,0),Vector3(7.1,.7,0),.077,"metal")
    gate.beam(Vector3(0,.88,0),Vector3(7.1,.88,0),.036,"rose")
    gate.finish()
    motor_gate.position = Vector3(8.38,0,-5.7)
    for k in 3:
        var vehicle = model(background,library["RailCoach" if k == 0 else "CoralCab"],Vector3.ZERO,Vector3.ONE*(.61 if k == 0 else .52),PI/2,finishes.skyline)
        traffic.append(vehicle)

func street_time(t):
    for i in traffic.size():
        var x = fposmod(t*(2.2+i*.62)+i*29.0,102.)-51.
        traffic[i].position = Vector3(x,.55,14.0+i*1.25)
