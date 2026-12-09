extends RefCounted

const Stock = preload("res://interiors/interior_stock.gd")
const ROOM = preload("res://records/records_room_surface.gdshader")
const LIGHT = preload("res://records/records_room_light.png")
const Opal = preload("res://records/records_opal.gdshader")
const Print = preload("res://records/records_print.gd")

static func palette(w):
    var materials = w.finishes.duplicate()
    var params = {"archive_light": LIGHT, "joint_metres": Vector2.ZERO}
    materials.records_sand = Stock.material("limestone", ROOM, params)
    materials.records_sand.set_shader_parameter("joint_metres", Vector2(1.64, .62))
    materials.records_sand.set_shader_parameter("stagger", true)
    materials.records_plaster = Stock.material("plaster", ROOM, params)
    materials.records_wall_paint = Stock.material("eggshell", ROOM, params)
    materials.records_wall_paint.set_shader_parameter("stain", Color("#bcc6b7"))
    materials.records_wall_lower = Stock.material("eggshell", ROOM, params)
    materials.records_wall_lower.set_shader_parameter("stain", Color("#859380"))
    materials.records_ceiling_paint = Stock.material("eggshell", ROOM, params)
    materials.records_ceiling_paint.set_shader_parameter("stain", Color("#fff8e9"))
    materials.records_wall_paper = Stock.material("block_print", ROOM, params)
    materials.records_blue = Stock.material("enamel", ROOM, params)
    materials.records_blue.set_shader_parameter("stain", Color("#a3b4db"))
    materials.brass = Stock.material("brass", ROOM, params)
    materials.records_nosing = materials.brass
    materials.walnut = Stock.material("walnut", ROOM, params)
    materials.records_red = Stock.material("leather", ROOM, params)
    materials.records_reeds = Stock.material("reeded_glass")
    materials.archive_print = Print.material()
    materials.archive_fern = preload("res://records/harbour_botanicals.tres")
    materials.lamp=ShaderMaterial.new()
    materials.lamp.shader=Opal
    materials.ivory=Stock.material("plaster",ROOM,params)
    materials.metal=Stock.material("brass",ROOM,params)
    materials.metal.set_shader_parameter("stain",Color("#accbff"))
    materials.records_terrazzo = Stock.material("terrazzo", ROOM, params)
    materials.records_terrazzo.set_shader_parameter("joint_metres", Vector2(1.32, 1.32))
    return materials
