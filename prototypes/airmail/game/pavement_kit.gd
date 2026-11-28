extends RefCounted

const LIBRARY = preload("res://assets/court_castings.glb")
const SHADER = preload("res://cast_paving.gdshader")

# Surveyed fixtures sit on the original 151 mm pavement datum. Each room-sized
# batch has a common material and its own bounds for culling from the avenue.
const WEST = [
    ["Swallow", -12.12, -17.03, -90.], ["PneumaticCover", -15.98, -15.44, 13.],
    ["PneumaticCover", -13.38, -18.94, -9.], ["Channel", -8.42, -21.33, 0.],
    ["Channel", -6.93, -21.33, 0.], ["Channel", -5.44, -21.33, 0.],
    ["DoorSaddle", -11.9, -22.09, 0.], ["DoorSaddle", -6.0, -22.09, 0.],
    ["DoorSaddle", -10.2, -11.18, 180.], ["VaultLights", -5.57, -16.04, 90.],
    ["VaultLights", -5.57, -17.48, 90.], ["VaultLights", -5.57, -18.92, 90.]
]
const EAST = [
    ["DoorSaddle", .08, -22.10, 0.], ["DoorSaddle", 6., -22.10, 0.],
    ["DoorSaddle", 12., -22.10, 0.], ["DoorSaddle", 2., -11.17, 180.],
    ["PneumaticCover", 5.07, -19.96, 0.], ["PneumaticCover", 13.18, -13.62, 20.],
    ["VaultLights", 1., -19.28, 0.], ["VaultLights", 2.45, -19.28, 0.],
    ["Channel", 9.49, -20.18, 0.], ["Channel", 10.99, -20.18, 0.],
    ["Channel", 12.49, -20.18, 0.], ["Channel", 13.83, -17.1, 90.]
]
const AVENUE = [
    ["VaultLights", -.76, .57, 0.], ["VaultLights", .68, .57, 0.],
    ["DoorSaddle", 6., .22, 0.], ["PneumaticCover", -11.5, 4.38, 18.],
    ["Channel", -6.60, 6.44, 0.], ["Channel", -5.11, 6.44, 0.],
    ["Channel", 12.1, 6.44, 0.], ["Channel", 13.6, 6.44, 0.]
]

# The band follows the counter frontage, turns at the west pier of the booking
# bay and meets the existing tram curb course. The fan opens towards the counter.
const LANDING = [
    ["RibbonStraight",1.2,2.18,90.], ["RibbonReturn",3.6,2.18,0.], ["DoorFan",6.,2.18,0.],
    ["FieldStone",8.4,2.18,0.], ["FieldStone",10.8,2.18,0.], ["FieldStone",1.2,4.58,0.],
    ["RibbonStraight",3.6,4.58,0.], ["FieldStone",6.,4.58,0.], ["FieldStone",8.4,4.58,0.],
    ["FieldStone",10.8,4.58,0.]
]


static func install(yard):
    var library = LIBRARY.instantiate()
    var meshes = {}
    for node in library.find_children("*", "MeshInstance3D", true, false):
        meshes[String(node.name)] = node.mesh
    library.free()
    var mat = ShaderMaterial.new()
    mat.shader = SHADER
    mat.set_shader_parameter("paving_master",preload("res://assets/court_paving.jpg"))
    mat.set_shader_parameter("paving_master_finish",preload("res://assets/court_paving_finish.png"))
    mat.set_shader_parameter("casting_colour",preload("res://assets/paving_cast.jpg"))
    mat.set_shader_parameter("casting_normal",preload("res://assets/paving_cast_n.png"))
    mat.set_shader_parameter("casting_finish",preload("res://assets/paving_cast_orm.png"))
    mat.set_shader_parameter("paving_light",preload("res://assets/court_paving_light.png"))
    mat.set_shader_parameter("arcade_field",preload("res://assets/arcade-field.res"))
    mat.set_shader_parameter("court_field",preload("res://assets/court-field.res"))
    mat.set_shader_parameter("has_court",true)
    batch(yard, meshes, mat, WEST, "Post apron", Vector2(-11.,-17.))
    batch(yard, meshes, mat, EAST, "Goods court", Vector2(8.,-17.))
    batch(yard, meshes, mat, AVENUE, "Tram pavement", Vector2(1.,4.))
    var courses = mat.duplicate()
    courses.set_shader_parameter("stone_courses",true)
    courses.set_shader_parameter("casting_colour",preload("res://assets/paving_course.jpg"))
    courses.set_shader_parameter("casting_normal",preload("res://assets/paving_course_n.png"))
    courses.set_shader_parameter("casting_finish",preload("res://assets/paving_course_orm.png"))
    batch(yard, meshes, courses, LANDING, "Booking office landing", Vector2(6.,3.))


static func batch(yard, library, material, placements, title, centre):
    var host = yard.group(title, Vector3(centre.x,.155,centre.y))
    var meshes = []
    for lod in 2:
        var builder = SurfaceTool.new()
        builder.begin(Mesh.PRIMITIVE_TRIANGLES)
        for rec in placements:
            var pose = Transform3D(Basis(Vector3.UP, deg_to_rad(rec[3])), Vector3(rec[1]-centre.x,0,rec[2]-centre.y))
            builder.append_from(library[rec[0] + "_L" + str(lod)],0,pose)
        builder.set_material(material)
        meshes.append(builder.commit())
    for lod in 3:
        var part = MeshInstance3D.new()
        part.name = "Casting_LOD" + str(lod)
        part.mesh = meshes[mini(lod,1)]
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        host.add_child(part)
        yard.detail.add(part,lod,Vector4(0.,16.,42.,120.),1)
