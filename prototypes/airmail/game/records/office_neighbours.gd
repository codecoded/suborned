extends RefCounted

# The tram road is continuous. These are the occupied plots on either side
# and the streets you see through the gaps from the playable forecourt.
const BLOCKS = [
    [Vector2(-49,8),3,"RibbonBay_L2","Rotunda_L2",1.25,0.],
    [Vector2(48,8),3,"DispatchBay_L2","Rotunda_L2",1.13,0.],
    [Vector2(-46,-14),3,"DispatchBay_L2","ClockTower_L2",1.02,PI],
    [Vector2(47,-15),3,"RibbonBay_L2","Spire_L2",1.18,PI],
    [Vector2(-34,26),3,"BookingVault_L2","Rotunda_L2",.86,PI],
    [Vector2(34,27),3,"SortingVault_L2","Rotunda_L2",.90,PI],
    [Vector2(-66,-48),5,"RibbonBay_L2","Spire_L2",1.55,0.],
    [Vector2(69,-47),5,"DispatchBay_L2","ClockTower_L2",1.33,0.],
    [Vector2(-21,-68),4,"SortingVault_L2","Spire_L2",1.16,PI],
    [Vector2(26,-70),5,"RibbonBay_L2","Rotunda_L2",1.38,PI],
    [Vector2(-67,53),5,"DispatchBay_L2","ClockTower_L2",1.24,PI],
    [Vector2(68,54),4,"SortingVault_L2","Spire_L2",1.45,PI],
    [Vector2(-5,58),4,"RibbonBay_L2","Rotunda_L2",1.07,PI]
]

func build(world):
    var district = world.group("Harbour street blocks")
    var plane = PlaneMesh.new()
    plane.size = Vector2(1500.,1500.)
    var street = ShaderMaterial.new()
    street.shader = preload("res://records/district_ground.gdshader")
    street.set_shader_parameter("pavers",preload("res://assets/pavement.jpg"))
    world.model(district,plane,Vector3(0,-.035,0),Vector3.ONE,0.,street).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for address in BLOCKS:
        var frontage = SurfaceTool.new()
        frontage.begin(Mesh.PRIMITIVE_TRIANGLES)
        var at = Vector3(address[0].x,0.,address[0].y)
        var quarter = Basis(Vector3.UP,address[5])
        var bays: int = address[1]
        var face: Mesh = world.library[address[2]]
        frontage.set_material(face.surface_get_material(0))
        for index in bays:
            var offset = (index-(bays-1)*.5)*6.0
            frontage.append_from(face,0,Transform3D(quarter.scaled_local(Vector3(1,address[4],1)),at+quarter*Vector3(offset,0,0)))
        var end: Mesh = world.library[address[3]]
        frontage.append_from(end,0,Transform3D(quarter.scaled_local(Vector3.ONE*address[4]),at+quarter*Vector3(6.*bays*.5+3.,0,-4.)))
        var mesh = world.model(district,frontage.commit(),Vector3.ZERO)
        if absf(at.x)>55. or absf(at.z)>35.: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        world.occluders.append([mesh,[mesh.get_aabb()]])
