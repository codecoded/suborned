extends RefCounted

const SHEET = preload("res://records/wall_scuffs.png")
enum Transfer { CASE, SATCHEL, SLEEVE, BUMPER }

# These positions are on the finished mesh faces, above each entrance's own landing.
# Use the existing opaque draw, so the contact shares the wall's depth, culling and LOD.
static func place(city, cafe, plan):
    for mass in plan.masses:
        if mass.id not in ["records_annex","dispatch"]: continue
        var glaze=preload("res://records/passage_wall.tres").duplicate()
        var r=mass.rect
        glaze.set_shader_parameter("parcel",Vector4(r[0],r[1],r[2],r[3]))
        glaze.set_shader_parameter("receiving",mass.id=="dispatch")
        for mesh in city.get_node(NodePath(mass.id)).get_children():
            if String(mesh.name).begins_with("solid_"): mesh.material_override=glaze
    stain(city.get_node("records/solid_-1_-1"), Vector3(-4.32,1.79,-3.475),
        Vector3.BACK, .46, Transfer.SATCHEL, .25)
    stain(city.get_node("records/solid_0_-1"), Vector3(5.05,1.94,-3.505),
        Vector3.BACK, .66, Transfer.SLEEVE, .15)
    stain(city.get_node("clock_hall/solid_-1_-1"), Vector3(-37.996,.94,-28.72),
        Vector3.LEFT, .57, Transfer.CASE, .23)
    stain(city.get_node("dispatch/solid_-1_-1"), Vector3(-16.12,.48,-25.30),
        Vector3.BACK, .60, Transfer.BUMPER, .23)
    stain(cafe.get_node("CornerCafe"), Vector3(-74.315,.135,-12.95),
        Vector3.RIGHT, .46, Transfer.CASE, .23)

static func stain(receiver: MeshInstance3D, centre: Vector3, outward: Vector3,
        width: float, transfer: Transfer, strength: float):
    var finish: ShaderMaterial = receiver.material_override.duplicate()
    finish.set_shader_parameter("scuff_sheet", SHEET)
    finish.set_shader_parameter("scuff_centre", Vector4(centre.x,centre.y,centre.z,strength))
    finish.set_shader_parameter("scuff_face", Vector4(outward.x,outward.z,1./width,transfer))
    receiver.material_override = finish
