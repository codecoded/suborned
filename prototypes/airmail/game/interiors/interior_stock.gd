extends RefCounted

const SURFACE = preload("res://interiors/interior_surface.gdshader")
const GLASS = preload("res://interiors/reeded_glass.gdshader")
const COLOUR = preload("res://interiors/interior_albedo.webp")
const RESPONSE = preload("res://interiors/interior_response.png")
const WALL_COLOUR = preload("res://interiors/wallcovering_colour.webp")
const WALL_RESPONSE = preload("res://interiors/wallcovering_response.png")
# Cell index, physical repeat (metres), metallic response. The colour and
# surface response are common to every building; a room may supply its own bake.
const STOCK = {
    "limestone": [0, .94, 0.], "terrazzo": [1, .64, 0.],
    "enamel": [2, .58, 0.], "plaster": [3, 1.21, 0.],
    "walnut": [4, .67, 0.], "leather": [5, .33, 0.],
    "brass": [6, .37, .88], "reeded_glass": [7, .44, 0.],
    "eggshell": [8, .53, 0.], "block_print": [9, .92, 0.],
}

static func material(id: String, shader: Shader = SURFACE, parameters: Dictionary = {}) -> ShaderMaterial:
    var spec: Array = STOCK[id]
    var mat := ShaderMaterial.new()
    mat.resource_name = "Interior " + id
    mat.shader = GLASS if id == "reeded_glass" else shader
    var wall_covering:bool = int(spec[0]) >= 8
    var colour = WALL_COLOUR if wall_covering else COLOUR
    var slot = int(spec[0]) - (8 if wall_covering else 0)
    var columns = 2 if wall_covering else 4
    var texture_size = Vector2(colour.get_size())
    var cell = Vector2(slot % columns, floori(float(slot) / columns))
    var start = (cell * 512. + Vector2(16,16)) / texture_size
    var extent = Vector2(480,480) / texture_size
    mat.set_shader_parameter("stock_rect", Vector4(start.x,start.y,extent.x,extent.y))
    mat.set_shader_parameter("stock_colour", colour)
    mat.set_shader_parameter("stock_response", WALL_RESPONSE if wall_covering else RESPONSE)
    mat.set_shader_parameter("stock_index", spec[0])
    mat.set_shader_parameter("repeat_metres", spec[1])
    if id != "reeded_glass":
        mat.set_shader_parameter("metal", spec[2])
        for key in parameters:
            mat.set_shader_parameter(key, parameters[key])
    return mat
