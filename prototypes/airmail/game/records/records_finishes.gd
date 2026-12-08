extends RefCounted

const Stock = preload("res://interiors/interior_stock.gd")
const ROOM = preload("res://records/records_room_surface.gdshader")
const LIGHT = preload("res://records/records_room_light.png")

static func palette(w):
    var materials = w.finishes.duplicate()
    var params = {"archive_light": LIGHT}
    materials.records_sand = Stock.material("limestone", ROOM, params)
    materials.records_sand.set_shader_parameter("joint_metres", Vector2(1.64, .62))
    materials.records_sand.set_shader_parameter("stagger", true)
    materials.records_plaster = Stock.material("plaster", ROOM, params)
    materials.records_blue = Stock.material("enamel", ROOM, params)
    materials.records_blue.set_shader_parameter("stain", Color("#bcc8ff"))
    materials.brass = Stock.material("brass", ROOM, params)
    materials.records_nosing = materials.brass
    materials.walnut = Stock.material("walnut", ROOM, params)
    materials.records_red = Stock.material("leather", ROOM, params)
    materials.records_reeds = Stock.material("reeded_glass")
    materials.records_terrazzo = Stock.material("terrazzo", ROOM, params)
    materials.records_terrazzo.set_shader_parameter("joint_metres", Vector2(1.32, 1.32))
    return materials
