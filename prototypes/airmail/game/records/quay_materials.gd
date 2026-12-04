extends RefCounted

static func install(section: Node3D, layout) -> void:
    var solid = preload("res://records/quay_facing.tres").duplicate()
    for mass in layout.HARBOUR.data.masses:
        if mass.id == "quay_house":
            solid.set_shader_parameter("plot_centre",layout.rect(mass.rect).get_center())
            break
    var shell = solid.duplicate()
    shell.set_shader_parameter("shell",true)
    var window = ShaderMaterial.new()
    window.shader=preload("res://records/quay_glass.gdshader")
    for piece in section.get_children():
        if String(piece.name).begins_with("tower_"):
            shell.set_shader_parameter("storeys",piece.mesh.surface_get_material(0).albedo_texture)
            piece.material_override=shell
        elif String(piece.name).begins_with("glass_"):
            piece.material_override=window
        else:
            piece.material_override=solid
