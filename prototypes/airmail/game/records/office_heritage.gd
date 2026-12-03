extends RefCounted

const CIVIC = preload("res://records/civic_landmarks.glb")
const PLANTING = preload("res://records/terrace_planting.glb")
const SHOPFIT = preload("res://records/civic_shopfit.glb")
const FIT_FINISH = preload("res://records/meridian_tickets.tres")
const REFLECTION = preload("res://assets/arcade_reflection.jpg")
var meshes = {}
var stone = ShaderMaterial.new()
var records_stone
var glass = ShaderMaterial.new()

func _init():
    for kit in [CIVIC,PLANTING,SHOPFIT]:
        var source = kit.instantiate()
        for part in source.find_children("*","MeshInstance3D",true,false):
            meshes[String(part.name)] = part.mesh
        source.free()
    stone.shader = preload("res://records/civic_finish.gdshader")
    stone.set_shader_parameter("finishes",preload("res://records/civic_finishes.jpg"))
    stone.set_shader_parameter("relief",preload("res://records/civic_relief.jpg"))
    stone.set_shader_parameter("streets",REFLECTION)
    stone.set_shader_parameter("room_atlas",preload("res://records/sealed_rooms.png"))
    records_stone = stone.duplicate()
    records_stone.set_shader_parameter("occupied_office",true)
    glass.shader = preload("res://records/cafe_glass.gdshader")
    glass.set_shader_parameter("streets",REFLECTION)

func place(parent, piece, at, heading = 0., scale3 = Vector3.ONE, casts = true):
    var mesh = MeshInstance3D.new()
    mesh.name = piece
    mesh.mesh = meshes[piece]
    mesh.transform = Transform3D(Basis(Vector3.UP,heading).scaled_local(scale3),at)
    mesh.material_override = glass if piece == "CornerCafeGlass" else stone
    if piece in ["RecordsTower","TowerGarden","PublicPortal","MotorPortal"]: mesh.material_override=records_stone
    if not casts: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mesh)
    return mesh

# The cabinets share one surface and one pair of textures with the street ticket office.
func shopfit(parent, room, at, heading=0.):
    var close = place(parent,room+"Near",at,heading)
    var distant = place(parent,room+"Far",at,heading)
    close.material_override = FIT_FINISH
    distant.material_override = FIT_FINISH
    close.custom_aabb = close.get_aabb().merge(distant.get_aabb())
    distant.custom_aabb = close.custom_aabb
    close.visibility_range_end = 33.
    distant.visibility_range_begin = close.visibility_range_end

# Keep the imported mesh's index LODs and share its GPU buffers across the block.
func row(parent, piece, positions, heading = 0., scale3 = Vector3.ONE):
    var poses=[]
    var basis = Basis(Vector3.UP,heading).scaled_local(scale3)
    for at in positions: poses.append(Transform3D(basis,at))
    instances(parent,piece,poses)

func instances(parent,piece,poses,casts=true):
    var repeats = MultiMesh.new()
    repeats.transform_format = MultiMesh.TRANSFORM_3D
    repeats.mesh = meshes[piece]
    repeats.instance_count = poses.size()
    for i in poses.size(): repeats.set_instance_transform(i,poses[i])
    var item = MultiMeshInstance3D.new()
    item.multimesh = repeats
    item.material_override = stone
    item.name = piece
    if not casts: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)

func room_view(open,aim):
    if open or records_stone.get_shader_parameter("interior_open"):
        records_stone.set_shader_parameter("interior_open",open)
        if open: records_stone.set_shader_parameter("room_aim",aim)
