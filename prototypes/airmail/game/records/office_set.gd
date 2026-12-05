extends Node3D

const Build = preload("res://court_builder.gd")
const CITY = preload("res://records/harbour_city.scn")
const FLOOR_LIGHT = preload("res://records/harbour_floor_light.json")
var harbour
var street_surfaces = []
var rail = preload("res://records/harbour_rail.gd").new()
var finishes = {}
var occluders = []
var heritage = preload("res://records/office_heritage.gd").new()
var layout
var interiors = preload("res://records/office_interiors.gd").new()
var streets = preload("res://records/office_streets.gd").new()
var traffic = preload("res://roadkit/traffic.gd").new()
var infrastructure = preload("res://roadkit/infrastructure.gd").new()
var car
var official_car
var motor_gate
var reading_room
var reading_wicket
var admission_sign: Label3D
var directory_finish: ShaderMaterial

func paint(key, colour, metal = 0., rough = .72):
    var m = StandardMaterial3D.new()
    m.albedo_color = Color(colour)
    m.metallic = metal
    m.roughness = rough
    finishes[key] = m
    return m

func surfaced(key, colour, finish):
    var material = preload("res://records/architectural_wall.tres").duplicate()
    material.set_shader_parameter("fitting_finish",finish)
    material.set_shader_parameter("fitting_pigment",Color(colour))
    finishes[key] = material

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
    return l

func _ready():
    surfaced("stone","#f0d9ae",1)
    surfaced("ivory","#f7e9cc",6)
    surfaced("teal","#427d78",0)
    paint("glass","#447677",.35,.23)
    paint("foliage","#635e42",0.,.94)
    paint("asphalt","#656a66",0.,.95)
    surfaced("dark","#284644",0)
    surfaced("metal","#bbc5bc",4)
    surfaced("brass","#c8a366",5)
    surfaced("rose","#be654d",0)
    var lamp = paint("lamp","#ffe0a1")
    lamp.emission_enabled = true
    lamp.emission = Color("#ffc47b")
    lamp.emission_energy_multiplier = .52
    interiors.finishes(self)
    lighting()
    harbour=CITY.instantiate()
    add_child(harbour)
    preload("res://records/harbour_skyline.gd").install(self)
    preload("res://records/lido_garden.gd").place(self)
    preload("res://records/lido_garden.gd").bathers(self)
    cafe_soffit_lights()
    var stone=ShaderMaterial.new()
    stone.shader=preload("res://records/harbour_paving.gdshader")
    stone.set_shader_parameter("gallery_contact",preload("res://records/gallery_contact.png"))
    stone.set_shader_parameter("courses",preload("res://records/civic_paving.jpg"))
    stone.set_shader_parameter("finish",preload("res://records/terrace_finish.png"))
    stone.set_shader_parameter("modules",preload("res://records/harbour_courses.jpg"))
    stone.set_shader_parameter("module_finish",preload("res://records/harbour_course_finish.png"))
    stone.set_shader_parameter("aggregate",preload("res://assets/finish_pavement.png"))
    stone.set_shader_parameter("quarry",preload("res://records/cut_stone.png"))
    stone.set_shader_parameter("inlays",preload("res://records/district_inlays.png"))
    set_floor_light(stone)
    var bounds=layout.HARBOUR.data.paving.bounds
    stone.set_shader_parameter("city_bounds",Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
    for court in layout.HARBOUR.data.paving.publicCourts:
        var b=layout.HARBOUR.data.paving.publicCourts[court]
        stone.set_shader_parameter(court+"_court",Vector4(b[0],b[1],b[2],b[3]))
    var stair=layout.HARBOUR.data.terraces[0].flights[0].area
    stone.set_shader_parameter("records_stair",Vector4(stair[0],stair[1],stair[2],stair[3]))
    stone.set_shader_parameter("fountain_centre",layout.point(layout.PLAN.data.fountain))
    var glass=ShaderMaterial.new()
    glass.shader=preload("res://records/harbour_windows.gdshader")
    glass.set_shader_parameter("room_atlas",preload("res://records/sealed_rooms.png"))
    glass.set_shader_parameter("reflection",preload("res://assets/arcade_reflection.jpg"))
    var clock_glass = glass.duplicate()
    clock_glass.set_shader_parameter("room_atlas",preload("res://records/crown_shop_rooms.png"))
    var clock = FLOOR_LIGHT.data.clockGallery
    var arc = layout.HARBOUR.data.paving.clockArc
    clock_glass.set_shader_parameter("shop_emission",Vector3(clock.glass[0],clock.glass[1],clock.glass[2]))
    clock_glass.set_shader_parameter("shop_floor", clock.floor)
    clock_glass.set_shader_parameter("crown_arcade", true)
    clock_glass.set_shader_parameter("arcade_centre",Vector2(arc[0],arc[1]))
    var lantern = preload("res://records/public_lights.tres")
    lantern.set_shader_parameter("sign_colour",Color(FLOOR_LIGHT.data.opalLanterns.color))
    lantern.set_shader_parameter("sign_energy",FLOOR_LIGHT.data.opalLanterns.energy)
    var entrance_opal=lantern.duplicate()
    var ground_lens = StandardMaterial3D.new()
    ground_lens.emission_enabled = true
    ground_lens.albedo_color = Color("#f1cf9d")
    ground_lens.emission = Color("#ffcd83")
    ground_lens.emission_energy_multiplier = .95
    var shop_windows = {}
    for section in FLOOR_LIGHT.data.shopWindows:
        var shop = glass.duplicate()
        var c = FLOOR_LIGHT.data.shopWindows[section]
        shop.set_shader_parameter("shop_emission",Vector3(c[0],c[1],c[2]))
        shop_windows[section]=shop
    var road=preload("res://roadkit/finishes.gd").new().asphalt
    set_floor_light(road)
    road.set_shader_parameter("harbour_lighting",true)
    var survey = layout.HARBOUR.data.surveyBounds
    road.set_shader_parameter("wear_bounds",Vector4(survey[0],survey[1],survey[2]-survey[0],survey[3]-survey[1]))
    road.set_shader_parameter("use_map",preload("res://records/harbour_lane_wear.png"))
    var water=ShaderMaterial.new()
    water.shader=preload("res://records/harbour_water.gdshader")
    set_floor_light(water)
    var basin_areas=PackedVector4Array()
    for basin in FLOOR_LIGHT.data.waterBasins:
        var a=basin.area
        basin_areas.append(Vector4(a[0],a[1],a[2],a[3]))
    water.set_shader_parameter("basin_areas",basin_areas)
    water.set_shader_parameter("basin_grid",int(FLOOR_LIGHT.data.waterGrid))
    water.set_shader_parameter("basin_radiance",preload("res://records/water_radiance.png"))
    water.set_shader_parameter("lido_caustics",preload("res://records/lido_caustics.png"))
    water.set_shader_parameter("fountain_mosaic",preload("res://records/fountain_mosaic.png"))
    street_surfaces = [stone,water]
    var inlet = ShaderMaterial.new()
    inlet.shader = preload("res://records/harbour_inlet.gdshader")
    var lift_glass = ShaderMaterial.new()
    lift_glass.shader = preload("res://records/lift_glass.gdshader")
    lift_glass.set_shader_parameter("neighbourhood",preload("res://assets/arcade_reflection.jpg"))
    var walls=preload("res://records/architectural_wall.tres")
    var portal=walls.duplicate()
    var entrances=preload("res://records/entrance_fittings.gd")
    portal.set_shader_parameter("porch_origin",entrances.mount("records",entrances.LAYOUT.data.records,layout.HARBOUR.data).origin)
    portal.set_shader_parameter("porch_irradiance",preload("res://records/records_porch_light.png"))
    var towers=walls.duplicate()
    towers.set_shader_parameter("tower_bays",true)
    towers.set_shader_parameter("office_rooms",preload("res://records/facade_bays.jpg"))
    # Named rooms each have one street address. Ordinary lots share the base glass.
    var workrooms={}
    for lot in layout.HARBOUR.data.towers:
        if lot.has("workroom"):
            workrooms[String(lot.name).replace(" ","_")]=lot.workroom
    var tower_materials={}
    for n in harbour.find_children("*","MeshInstance3D",true,false):
        var section=String(n.get_parent().name)
        if section=="quay_house": continue
        if section=="sidewalk" or String(n.name).begins_with("pavers_"):
            n.material_override=stone
        elif String(n.name).begins_with("floorwork_"):
            n.material_override=preload("res://records/harbour_floor_details.tres")
            n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        elif String(n.name).begins_with("railway_"): n.material_override=preload("res://records/skytrain_finish.tres")
        elif String(n.name).begins_with("hardware_"): n.material_override=preload("res://records/transit_trim.tres")
        elif String(n.name).begins_with("walnut_"):
            n.material_override=preload("res://records/cafe_walnut.tres")
            n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        elif String(n.name).begins_with("liftglass_"): n.material_override=lift_glass
        elif String(n.name).begins_with("water_"): n.material_override=inlet if section=="harbour_inlet" else water
        elif String(n.name).begins_with("arcade_"): n.material_override=clock_glass
        elif String(n.name).begins_with("opal_"):
            n.material_override = ground_lens if section=="cafe_edge" else lantern
            if section=="records": n.material_override=entrance_opal
            if section=="cafe_edge": n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        elif n.get_parent().name=="carriageway": n.material_override=road
        elif String(n.name).begins_with("window_"): n.material_override=shop_windows.get(section,glass)
        elif String(n.name).begins_with("tower_"):
            if towers.get_shader_parameter("storeys")==null:
                towers.set_shader_parameter("storeys",n.mesh.surface_get_material(0).albedo_texture)
            if workrooms.has(section) and not tower_materials.has(section):
                var dedicated=towers.duplicate()
                var room=workrooms[section]
                dedicated.set_shader_parameter("workroom_origin",Vector4(room.centre[0],room.centre[1],room.centre[2],room.tile))
                dedicated.set_shader_parameter("workroom_key",Vector2(room.suite,room.floor))
                tower_materials[section]=dedicated
            n.material_override=tower_materials.get(section,towers)
        elif String(n.name).begins_with("solid_") or String(n.name).begins_with("viaduct_") or String(n.name).begins_with("alloy_"):
            n.material_override=portal if section=="records" else walls
    preload("res://records/quay_materials.gd").install(harbour.get_node("quay_house"),layout)
    preload("res://records/civic_fountain.gd").place(self)
    place_ticket_office()
    preload("res://records/public_craft.gd").install(self)
    preload("res://records/harbour_gardens.gd").install(self)
    for mass in layout.HARBOUR.data.masses:
        if mass.id in ["tickets","records_control"]: continue # These register their actual fixtures.
        var section=harbour.get_node_or_null(NodePath(mass.id))
        if mass.id in ["lyric_booth","lyric_blade","lyric_lantern","lyric_crown"]: section=harbour.get_node("lyric")
        if section==null: section=harbour
        var r=mass.rect
        if mass.id=="lyric":
            preload("res://records/lyric_cinema.gd").install(section,harbour.get_node("lyric_studios"),layout.rect(r).get_center())
        # Contact silhouettes can be seen directly through the café windows.
        # Its solid upper floors and west service wall still obscure a person.
        if mass.id=="cafe":
            occluders.append([section,[AABB(Vector3(r[0],3.58,r[1]),Vector3(r[2],mass.h-3.58,r[3])),
                AABB(Vector3(r[0],0,r[1]),Vector3(.22,3.58,r[3]))]])
        elif mass.id=="lyric":
            # Sight through the street foyer extends to its back wall; the upper screen and offices are solid.
            occluders.append([section,[AABB(Vector3(r[0],5.5,r[1]),Vector3(r[2],mass.h-5.5,r[3])),
                AABB(Vector3(r[0]+5.25,0,r[1]),Vector3(r[2]-5.25,5.5,9.6))]])
        else:
            var base=float(mass.get("base",0.))
            occluders.append([section,[AABB(Vector3(r[0],base,r[1]),Vector3(r[2],mass.h-base,r[3]))]])
    var covers=[]
    for i in layout.HARBOUR.data.decks.size():
        for r in layout.HARBOUR.data.decks[i]:
            covers.append(AABB(Vector3(r[0],layout.levels.HEIGHT[i+1]-.62,r[1]),Vector3(r[2],.64,r[3])))
    occluders.append([harbour,covers])
    infrastructure.build(self)
    rail.setup(self)
    reading_hall()
    layout.rooms.setup(self)
    preload("res://records/wall_scuffs.gd").place(harbour,layout.rooms.cafe_shell,layout.HARBOUR.data)
    directory_finish=preload("res://records/entrance_fittings.gd").install(harbour,layout.HARBOUR.data)
    streets.cabinet.receivers.assign([entrance_opal,directory_finish])
    # Collect the finished receivers after both the scuff and sconce passes duplicate their materials.
    for batch in harbour.get_node("records").get_children():
        if batch is MeshInstance3D and batch.material_override is ShaderMaterial and batch.material_override.shader==walls.shader and batch.material_override not in streets.cabinet.receivers:
            streets.cabinet.receivers.append(batch.material_override)
    interiors.records(self,reading_room)
    interiors.dispatch(self,layout.rooms.dispatch_room)
    streets.equipment(self,layout,layout.PLAN.data)
    street()

func place_ticket_office():
    var hall = layout.HARBOUR.data.ticketHall
    var r = layout.rect(hall.rect)
    var kiosk = preload("res://records/meridian_tickets.glb").instantiate()
    kiosk.name = "tickets"
    harbour.add_child(kiosk)
    var centre = r.get_center()
    kiosk.position = Vector3(centre.x,0,centre.y)
    var near = kiosk.get_node("BookingNear") as MeshInstance3D
    var far = kiosk.get_node("BookingFar") as MeshInstance3D
    near.material_override = preload("res://records/meridian_tickets.tres")
    far.material_override = near.material_override
    near.custom_aabb = near.get_aabb().merge(far.get_aabb())
    far.custom_aabb = near.custom_aabb
    near.visibility_range_end = 33.
    far.visibility_range_begin = near.visibility_range_end
    var shapes = [AABB(Vector3(r.position.x,2.98,r.position.y),Vector3(r.size.x,.69,r.size.y)),
        AABB(Vector3(centre.x-2.8,3.67,centre.y-1.02),Vector3(6.44,.72,1.60))]
    for f in hall.fixtures.values():
        shapes.append(AABB(Vector3(r.position.x+f[0],0,r.position.y+f[1]),Vector3(f[2],f[4],f[3])))
    for offset in hall.posts:
        var at = r.position + layout.point(offset)
        shapes.append(AABB(Vector3(at.x-.16,0,at.y-.16),Vector3(.32,2.98,.32)))
    occluders.append([kiosk,shapes])

func cafe_soffit_lights():
    var recipe = FLOOR_LIGHT.data.cafeLamps
    var door = layout.HARBOUR.data.cafe
    var model = preload("res://records/canopy_light.glb").instantiate()
    var lamps = MultiMesh.new()
    lamps.transform_format = MultiMesh.TRANSFORM_3D
    lamps.mesh = model.find_child("PressedGlass",true,false).mesh
    model.free()
    lamps.instance_count = recipe.offsetsFromDoor.size()
    for i in lamps.instance_count:
        var o = recipe.offsetsFromDoor[i]
        lamps.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*float(recipe.radius)),Vector3(door.doorX+o[0],recipe.height+.049,door.doorZ+o[1])))
    var fixture = MultiMeshInstance3D.new()
    fixture.name = "Awning downlights"
    fixture.multimesh = lamps
    fixture.material_override = preload("res://records/public_lights.tres")
    fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    harbour.get_node("cafe").add_child(fixture)

func set_floor_light(stone: ShaderMaterial):
    var bounds = PackedVector4Array()
    for district in layout.HARBOUR.data.regions:
        var r = district.bounds
        bounds.append(Vector4(r[0],r[1],r[2],r[3]))
    stone.set_shader_parameter("light_regions",bounds)
    for field in [["min","probe_minimum"],["max","probe_maximum"],["at","probe_origins"]]:
        var points = PackedVector3Array()
        for probe in FLOOR_LIGHT.data.probes:
            var xyz = probe[field[0]]
            points.append(Vector3(xyz[0],xyz[1],xyz[2]))
        stone.set_shader_parameter(field[1],points)
    stone.set_shader_parameter("floor_indirect",preload("res://records/floor_irradiance.png"))
    stone.set_shader_parameter("floor_radiance",preload("res://records/floor_radiance.png"))

func lighting():
    get_viewport().msaa_3d = Viewport.MSAA_4X
    RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
    var env = Environment.new()
    var sky = Sky.new()
    var sky_mat = ShaderMaterial.new()
    sky_mat.shader = preload("res://records/office_sky.gdshader")
    sky_mat.set_shader_parameter("reflections",preload("res://assets/arcade_reflection.jpg"))
    sky_mat.set_shader_parameter("daylight",preload("res://records/harbour_atmosphere.png"))
    sky_mat.set_shader_parameter("orbits",preload("res://records/harbour_orbits.png"))
    sky.sky_material = sky_mat
    env.sky = sky
    env.background_mode = Environment.BG_SKY
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_DEPTH
    env.fog_depth_begin = 100.
    env.fog_depth_end = 1160.
    env.fog_density = 1.
    env.fog_depth_curve = .90
    env.fog_light_color = Color("#dce2e6")
    env.fog_sky_affect = .0
    env.background_energy_multiplier = .97
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(FLOOR_LIGHT.data.sky.color)
    env.ambient_light_energy = FLOOR_LIGHT.data.sky.energy
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
    # Preserve headroom on polished stone before the display grade lifts its midtones.
    env.tonemap_exposure = .85
    env.adjustment_enabled = true
    env.adjustment_color_correction = preload("res://records/harbour_daylight.png")
    env.tonemap_white = 1.72
    var world = WorldEnvironment.new()
    world.environment = env
    add_child(world)
    var sun = DirectionalLight3D.new()
    var daylight = FLOOR_LIGHT.data.sun
    sun.rotation_degrees = Vector3(-daylight.elevation,daylight.heading,0)
    sun.light_color = Color(daylight.color)
    sun.light_energy = daylight.energy
    # Match the Harbour daylight reference when lights blend in linear space.
    if RenderingServer.get_current_rendering_method() == &"mobile":
        var grade = FLOOR_LIGHT.data.linearDaylight
        sun.light_color = Color(grade.sunColor)
        sun.light_energy = grade.sunEnergy
        env.ambient_light_energy = grade.skyEnergy
        env.adjustment_contrast = grade.contrast
        env.adjustment_saturation = grade.saturation
    sun.shadow_enabled = true
    # Keep fine shadow texels on the walkways seen across the street at squad zoom.
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_max_distance = 92.
    sun.directional_shadow_split_1 = .15
    sun.directional_shadow_split_2 = .34
    sun.directional_shadow_split_3 = .57
    sun.shadow_bias = .12
    sun.shadow_normal_bias = 1.45
    add_child(sun)

func set_public_admission(open: bool):
    admission_sign.text="READING ROOM OPEN" if open else "BY APPOINTMENT"
    directory_finish.set_shader_parameter("reading_open",open)

func reading_hall():
    var frontage = group("Records entrance lettering")
    var nameplate = letter(frontage,"C I V I C    R E C O R D S",Vector3(0,4.89,-.105),.29,"#2c3348")
    nameplate.visibility_range_end = 62.
    # The right sidelight is visible from the landing and the public vestibule.
    admission_sign = letter(frontage,"BY APPOINTMENT",Vector3(1.93,2.57,-6.30),.128,"#ffe1a8")
    admission_sign.visibility_range_end = 30.
    reading_room = group("Public reading room")
    reading_room.position.y = .75
    reading_room.hide()
    var b = Build.new(reading_room,finishes)
    b.box(Vector3(0,.04,-8.16),Vector3(8.15,.08,7.05),"records_terrazzo")
    b.box(Vector3(0,.05,-4.0),Vector3(3.0,.10,2.15),"records_terrazzo")
    # The exposed landing meets the original portal's six 125 mm risers.
    for i in 6:
        var rise = (6-i)*.125
        b.box(Vector3(0,rise*.5-.75,-2.+i*.36),Vector3(4.60,rise,.36),"records_terrazzo")
    # A brass index runs from the doors to the enquiry desk across the terrazzo.
    for x in [-2.82,-1.18,1.18,2.82]:
        b.box(Vector3(x,.088,-7.92),Vector3(.032,.012,5.85),"brass")
    for z in [-10.25,-8.6,-6.25,-5.6]:
        b.box(Vector3(0,.088,z),Vector3(7.7,.012,.033),"brass")
    b.box(Vector3(0,1.47,-11.78),Vector3(8.15,2.94,.2),"archive_ink")
    for side in [-1,1]:
        var x = 3.95 * side
        b.box(Vector3(x,.46,-8.4),Vector3(.18,.92,6.8),"stone")
        b.box(Vector3(x,.94,-8.4),Vector3(.23,.055,6.8),"brass")
    heritage.shopfit(reading_room,"Records",Vector3(0,0,-11.70))
    rounded(b,Vector3(0,.57,-10.99),4.95,1.06,.9,.23,"stone")
    rounded(b,Vector3(0,1.12,-10.95),5.11,.11,1.06,.24,"brass")
    b.box(Vector3(-.71,1.208,-10.65),Vector3(.35,.04,.27),"ivory",.16)
    b.box(Vector3(-.69,1.24,-10.7),Vector3(.31,.025,.24),"rose",.11)
    b.finish()
    reading_wicket = Node3D.new()
    reading_room.add_child(reading_wicket)
    var wicket = Build.new(reading_wicket,finishes)
    for x in [-1.3,1.3]:
        cylinder(wicket,Vector3(x,.52,-6.13),Vector3(.14,1.04,.14),"brass")
    wicket.beam(Vector3(-1.3,.78,-6.13),Vector3(1.3,.78,-6.13),.049,"brass")
    wicket.box(Vector3(0,.80,-6.13),Vector3(1.05,.40,.075),"archive_ink")
    wicket.finish()
    letter(reading_wicket,"BY APPOINTMENT",Vector3(0,.80,-6.08),.096,"#ffde9d")
    letter(reading_room,"R E A D I N G    R O O M",Vector3(0,2.34,-11.65),.17,"#ffde9d")

func street():
    var plan = layout.PLAN.data
    var drifts = preload("res://records/kerb_remnants.glb").instantiate()
    add_child(drifts)
    for batch in drifts.find_children("*","MeshInstance3D",true,false):
        batch.material_override = preload("res://records/kerb_remnants.tres")
        batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        batch.visibility_range_end = 42.
        batch.visibility_range_end_margin = 3.
    var square = plan.plots.square
    var cover = preload("res://records/tram_inlet.tres")
    var edge = Vector3(square[0]+square[2]*.22+cover.size.x*.5, .004, square[1]+square[3]-.37)
    var inlet = model(self, cover, edge)
    inlet.name = "Rocket Lane kerb drain"
    inlet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for mass in layout.HARBOUR.data.masses:
        if mass.id=="dispatch":
            var r=mass.rect
            var channel=model(self,cover,Vector3(r[0]+r[2]+.38,.004,r[1]+.30),Vector3(4.80/cover.size.x,1.,.24/cover.size.y),PI*.5)
            channel.name="Dispatch yard drain"
            channel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    car = heritage.place(self,"GetawaySedan",layout.place(plan.getaway,-.15),PI*.5)
    official_car = heritage.place(self,"OfficialSedan",layout.place(plan.official),0.)
    motor_gate = group("Motor pool barrier")
    var gate = Build.new(motor_gate,finishes)
    gate.beam(Vector3(0,.7,0),Vector3(7.65,.7,0),.077,"metal")
    gate.beam(Vector3(0,.88,0),Vector3(7.65,.88,0),.036,"rose")
    gate.finish()
    motor_gate.position = Vector3(8.08,0,-5.7)
    traffic.setup(self,traffic.LANES.data,layout.HARBOUR.data.crossings)
    traffic.Signals.install(self,traffic.crossings)
    # West kerb, opposite the matinee. Both wheels stay on the road and the Apron crossing stays open.
    traffic.parked_sedan(self,Vector3(17.35,-.145,-35.65),0.,2)

func street_time(t):
    infrastructure.update()

func set_station_clock(minutes: int):
    var hour = TAU*(minutes%720)/720.
    var minute = TAU*(minutes%60)/60.
    var finish = preload("res://records/meridian_tickets.tres")
    var hands=Vector4(sin(hour),cos(hour),sin(minute),cos(minute))
    finish.set_shader_parameter("clock_hands",hands)
    if rail.board_finish: rail.board_finish.set_shader_parameter("clock_hands",hands)
