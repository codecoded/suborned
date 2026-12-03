extends RefCounted

static func place(world):
    var fountain = preload("res://records/atom_fountain.glb").instantiate()
    world.harbour.add_child(fountain)
    fountain.name = "Atom Fountain"
    fountain.position = world.layout.place(world.layout.PLAN.data.fountain,0.)
    var shell = ShaderMaterial.new()
    shell.shader = preload("res://records/atom_fountain.gdshader")
    shell.set_shader_parameter("finishes",preload("res://records/fountain_finishes.png"))
    shell.set_shader_parameter("relief",preload("res://records/fountain_relief.png"))
    world.set_floor_light(shell)
    var jets = ShaderMaterial.new()
    jets.shader = preload("res://records/fountain_jets.gdshader")
    var bounds=fountain.get_node("BodyNear").get_aabb().merge(fountain.get_node("BodyPlay").get_aabb())
    for part in fountain.find_children("*","MeshInstance3D",true,false):
        match String(part.name):
            "BodyNear":
                part.custom_aabb = bounds
                part.material_override = shell
                part.visibility_range_end = 10.
            "BodyPlay":
                part.custom_aabb = bounds
                part.material_override = shell
                part.visibility_range_begin = 10.
            "Streams":
                part.material_override = jets
                part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return fountain
