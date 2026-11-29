extends RefCounted

var hardware = ShaderMaterial.new()
var asphalt = ShaderMaterial.new()
var pavement = StandardMaterial3D.new()

func _init():
    hardware.shader = preload("res://roadkit/hardware.gdshader")
    hardware.set_shader_parameter("atlas",preload("res://roadkit/finishes.jpg"))
    hardware.set_shader_parameter("surface",preload("res://roadkit/relief.png"))
    hardware.set_shader_parameter("reflections",preload("res://assets/arcade_reflection.jpg"))
    hardware.set_shader_parameter("shops",preload("res://assets/yard_trades_LanternBase.jpg"))
    hardware.set_shader_parameter("room_atlas",preload("res://records/salon_windows.jpg"))
    hardware.set_shader_parameter("workrooms",preload("res://assets/yard_workrooms.jpg"))
    asphalt.shader = preload("res://roadkit/asphalt.gdshader")
    asphalt.set_shader_parameter("aggregate",preload("res://assets/road.jpg"))
    asphalt.set_shader_parameter("relief",preload("res://assets/road_n.jpg"))
    asphalt.set_shader_parameter("use_map",preload("res://roadkit/lane_wear.png"))
    pavement.albedo_texture = preload("res://assets/pavement.jpg")
    pavement.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func apply(node,local_paving=null):
    for mesh in node.find_children("*","MeshInstance3D",true,false):
        var kind = String(mesh.name).get_slice("_",0)
        match kind:
            "Road": mesh.material_override = asphalt
            "Sidewalk": mesh.material_override = pavement
            "Paving": mesh.material_override = local_paving if local_paving else pavement
            _: mesh.material_override = hardware
        if kind in ["Road","Paving","Sidewalk"]: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
