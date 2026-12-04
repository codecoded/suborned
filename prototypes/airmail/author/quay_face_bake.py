"""Bake the outward surfaces of the Quay Exchange's actual fittings from the open Blender master.

blender -b "Quay Exchange exterior.blend" -P quay_face_bake.py -- /tmp/quay-faces
Then run quay_transfers.py on the output. Each camera stops at the back of one fitting.
"""
from pathlib import Path
import sys

import bpy
from mathutils import Vector


# Station to the observer's right, elevation and front coordinate in master metres.
# The three passes retain print, shading normals, finish and recess depth independently.
FACES = {
    "control": ("W", (-3.065, 1.185, 17.47, 19.70), .341, .46, 672, 352),
    "patchboard": ("W", (1.18, 3.80, 1.05, 2.45), -.32, .65, 242, 130),
    "directory": ("E", (-.973, .524, .965, 2.047), 2.58, .73, 204, 148),
    "intake": ("E", (-2.663, -1.16, 11.05, 13.98), 2.58, .84, 104, 202),
    "low_intake": ("E", (-2.655, -1.325, .648, 2.20), 2.58, .84, 123, 144),
    "dial": ("S", (-.528, 1.452, 11.925, 13.325), 3.56, .69, 208, 148),
    "hatch": ("N", (-1.455, -.405, .577, 2.14), -4.78, .71, 98, 146),
    "signal": ("W", (.51, .85, 4.18, 5.78), -2.32, .34, 44, 206),
}
AXES = {
    "W": ((1, 0, 0), (0, -1, 0)), "E": ((-1, 0, 0), (0, 1, 0)),
    "S": ((0, 1, 0), (1, 0, 0)), "N": ((0, -1, 0), (-1, 0, 0)),
}
OMIT = {"glass", "instrument glazing", "studio", "Exchange | woven standards, two printed states",
        "Quay Exchange | satin ironspot terracotta", "Harbour resident workers_d5"}
TASK_LIGHTS = {"control": {"Control board picture light", "Control desk reflected daylight"},
               "patchboard": {"Operator desk"}}


def original(socket, tree):
    if socket.is_linked:
        return socket.links[0].from_socket
    if socket.type == "RGBA":
        value = tree.nodes.new("ShaderNodeRGB")
        value.outputs[0].default_value = socket.default_value
    else:
        value = tree.nodes.new("ShaderNodeValue")
        value.outputs[0].default_value = socket.default_value
    return value.outputs[0]


def surface_pass(mode, right):
    for mat in bpy.data.materials:
        tree = mat.node_tree
        if not tree:
            continue
        out = next((n for n in tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        bs = next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not out or not bs:
            continue
        if mat.name in OMIT:
            tr = tree.nodes.new("ShaderNodeBsdfTransparent")
            tree.links.new(tr.outputs[0], out.inputs["Surface"])
            continue
        if mode == "colour":
            colour = original(bs.inputs["Base Color"], tree)
        else:
            rgb = tree.nodes.new("ShaderNodeCombineColor")
            colour = rgb.outputs[0]
            if mode == "normal":
                n = tree.nodes.new("ShaderNodeNewGeometry").outputs["Normal"]
                if bs.inputs["Normal"].is_linked:
                    n = bs.inputs["Normal"].links[0].from_socket
                for channel, axis in enumerate((right, (0, 0, 1))):
                    dot = tree.nodes.new("ShaderNodeVectorMath")
                    dot.operation = "DOT_PRODUCT"
                    dot.inputs[1].default_value = axis
                    tree.links.new(n, dot.inputs[0])
                    encode = tree.nodes.new("ShaderNodeMath")
                    encode.operation = "MULTIPLY_ADD"
                    encode.inputs[1].default_value = .5
                    encode.inputs[2].default_value = .5
                    tree.links.new(dot.outputs["Value"], encode.inputs[0])
                    tree.links.new(encode.outputs[0], rgb.inputs[channel])
                tree.links.new(original(bs.inputs["Roughness"], tree), rgb.inputs[2])
            else:
                tree.links.new(tree.nodes.new("ShaderNodeCameraData").outputs["View Z Depth"], rgb.inputs[0])
                tree.links.new(original(bs.inputs["Metallic"], tree), rgb.inputs[1])
                rgb.inputs[2].default_value = {"opal": 1., "amber pilot": .88, "return lamp": .57, "ruby": .20, "amber": .38,
                                               "meter card": .20, "Exchange | vitreous enamel instrument printing": .16}.get(mat.name, 0.)
        emit = tree.nodes.new("ShaderNodeEmission")
        tree.links.new(colour, emit.inputs["Color"])
        tree.links.new(emit.outputs[0], out.inputs["Surface"])


def desk_irradiance(scene, folder, key):
    # Measure the installed desk lamps on a diffuse receiver. The city
    # supplies the sun and sky in play, so leave those out of the local light bake.
    state = {}
    for material in bpy.data.materials:
        tree = material.node_tree
        if not tree:
            continue
        out = next((n for n in tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        if not out or not out.inputs["Surface"].is_linked:
            continue
        original_surface = out.inputs["Surface"].links[0].from_socket
        receiver = tree.nodes.new("ShaderNodeBsdfTransparent" if material.name in OMIT else "ShaderNodeBsdfDiffuse")
        # One eighth white retains the centre of the lamp pool in the 8-bit data bake.
        grey = 1 if material.name in OMIT else .125
        receiver.inputs["Color"].default_value = (grey, grey, grey, 1)
        tree.links.new(receiver.outputs[0], out.inputs["Surface"])
        state[material] = (original_surface, out, receiver)
    lights = {o for o in scene.objects if o.type == "LIGHT" and o.data.name in TASK_LIGHTS[key]}
    if len(lights) != len(TASK_LIGHTS[key]):
        raise ValueError(f"Missing a source task light for {key}")
    world = scene.world
    scene.world = None
    for lamp in lights:
        lamp.hide_render = False
    scene.view_settings.view_transform = "Raw"
    scene.render.filepath = str(folder / f"{key}_irradiance.png")
    bpy.ops.render.render(write_still=True)
    for lamp in lights:
        lamp.hide_render = True
    scene.world = world
    for material, (surface, out, receiver) in state.items():
        material.node_tree.nodes.remove(receiver)
        material.node_tree.links.new(surface, out.inputs["Surface"])


def bake(folder):
    folder.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    # These stock images are the packed, colour-managed source of the Blender material graphs.
    for name in ("enamel", "nickel", "signs"):
        image = bpy.data.images[name + ".png"]
        (folder / (name + ".png")).write_bytes(image.packed_file.data)
    cam = scene.camera
    cam.parent = None
    cam.data.type = "ORTHO"
    cam.data.clip_start = .002
    scene.render.film_transparent = True
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    scene.eevee.taa_render_samples = 12
    for obj in scene.objects:
        if obj.type == "LIGHT" or obj.name.startswith("Line supervisor"):
            obj.hide_render = True
    baseline = {m: set(m.node_tree.nodes) for m in bpy.data.materials if m.node_tree}
    for key, (side, bounds, at, far, width, height) in FACES.items():
        right, outward = (Vector(v) for v in AXES[side])
        lo, hi, base, head = bounds
        cam.location = right * ((hi + lo) / 2) + Vector((0, 0, (base + head) / 2))
        if abs(outward.x) > .5:
            cam.location.x = at
        else:
            cam.location.y = at
        cam.rotation_euler = (-outward).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = max(hi - lo, head - base)
        cam.data.clip_end = far
        scene.render.resolution_x, scene.render.resolution_y = width * 2, height * 2
        if key in TASK_LIGHTS:
            desk_irradiance(scene, folder, key)
        for mode in ("colour", "normal", "properties"):
            for mat, initial in baseline.items():
                for node in set(mat.node_tree.nodes) - initial:
                    mat.node_tree.nodes.remove(node)
            surface_pass(mode, right)
            scene.view_settings.view_transform = "Standard" if mode == "colour" else "Raw"
            scene.render.filepath = str(folder / f"{key}_{mode}.png")
            bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    bake(Path(sys.argv[sys.argv.index("--") + 1]).resolve())
