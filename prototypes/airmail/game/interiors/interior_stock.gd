extends RefCounted

const SURFACE = preload("res://interiors/interior_surface.gdshader")
const GLASS = preload("res://interiors/reeded_glass.gdshader")
const COLOUR = preload("res://interiors/interior_albedo.webp")
const RESPONSE = preload("res://interiors/interior_response.png")
# Cell index, physical repeat (metres), metallic response. The colour and
# surface response are common to every building; a room may supply its own bake.
const STOCK = {
    "limestone": [0, .94, 0.], "terrazzo": [1, .64, 0.],
    "enamel": [2, .58, 0.], "plaster": [3, 1.21, 0.],
    "walnut": [4, .67, 0.], "leather": [5, .33, 0.],
    "brass": [6, .37, .88], "reeded_glass": [7, .44, 0.],
}

static func material(id: String, shader: Shader = SURFACE, parameters: Dictionary = {}) -> ShaderMaterial:
    var spec: Array = STOCK[id]
    var mat := ShaderMaterial.new()
    mat.resource_name = "Interior " + id
    mat.shader = GLASS if id == "reeded_glass" else shader
    mat.set_shader_parameter("stock_colour", COLOUR)
    mat.set_shader_parameter("stock_response", RESPONSE)
    mat.set_shader_parameter("stock_index", spec[0])
    mat.set_shader_parameter("repeat_metres", spec[1])
    if id != "reeded_glass":
        mat.set_shader_parameter("metal", spec[2])
        for key in parameters:
            mat.set_shader_parameter(key, parameters[key])
    return mat
