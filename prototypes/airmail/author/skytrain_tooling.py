"""Bake reusable railway tooling. blender -b -P skytrain_tooling.py -- /path/to/skytrain_tooling.png"""

import math
import struct
import sys
import zlib
from pathlib import Path

import bpy
import numpy as np

out = Path(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
scene.world = bpy.data.worlds.new("Diffuse cavity")
scene.world.color = (0.8, 0.8, 0.8)
size = 256
cuts = 224


def relief(cell, x, y):
    """Physical height of one tooling coupon in metres. All repeating edges meet."""
    tau = math.tau
    if cell == 0:  # Rolled bright steel, drawn parallel to the direction of travel.
        return (
            0.00072 * np.sin(tau * (37 * y + 0.18 * np.sin(tau * x)))
            + 0.00052 * np.sin(tau * (67 * y + 0.25 * np.sin(2 * tau * x)))
            + 0.0004 * np.sin(5 * tau * y)
        )
    if cell == 1:  # Kiln enamel, shallow waviness visible in a grazing highlight.
        return 0.0007 * np.sin(tau * (5 * x + 3 * y)) * np.cos(
            tau * (2 * x - 7 * y)
        ) + 0.00024 * np.sin(tau * (26 * x + 15 * y)) * np.cos(tau * (18 * x - 9 * y))
    if cell == 2:  # Pressed amber optic. Concentric Fresnel rings and a fluted centre.
        dx, dy = 2 * x - 1, 2 * y - 1
        r = np.hypot(dx, dy)
        phase = (r * 7.5) % 1
        slope = np.minimum(phase / 0.76, (1 - phase) / 0.24)
        return (
            np.maximum(0, 1 - r * r) * 0.027
            + 0.010 * slope
            + 0.0016 * np.cos(22 * tau * x) * np.cos(17 * tau * y)
        )
    # Dimpled upholstery, also used on the inset inspection lamp diffuser.
    xx, yy = (x * 12 + 0.5 * (np.floor(y * 12) % 2)) % 1 - 0.5, (y * 12) % 1 - 0.5
    return -0.009 * np.exp(-(xx * xx + yy * yy) / 0.025) + 0.0006 * np.sin(
        tau * 36 * x
    ) * np.sin(tau * 24 * y)


def mesh_object(name, vertices, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    return obj


lo_points, lo_faces, hi_points, hi_faces = [], [], [], []
for cell in range(4):
    left = cell * 1.4
    off = len(lo_points)
    lo_points.extend([(left, 0, 0), (left + 1, 0, 0), (left + 1, 1, 0), (left, 1, 0)])
    lo_faces.append(tuple(off + i for i in range(4)))
    y, x = np.mgrid[0 : cuts + 1, 0 : cuts + 1] / cuts
    z = 0.013 + relief(cell, x, y)
    start = len(hi_points)
    hi_points.extend(np.stack((x + left, y, z), axis=-1).reshape(-1, 3).tolist())
    stride = cuts + 1
    for j in range(cuts):
        for i in range(cuts):
            a = start + j * stride + i
            hi_faces.append((a, a + 1, a + stride + 1, a + stride))
low = mesh_object("Mapped coupons", lo_points, lo_faces)
uv = low.data.uv_layers.new(name="Tooling")
for i, polygon in enumerate(low.data.polygons):
    for index, (x, y) in zip(polygon.loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uv.data[index].uv = (
            (i + (3 + (size - 6) * x) / size) / 4,
            (3 + (size - 6) * y) / size,
        )
high = mesh_object("Four machined dies", hi_points, hi_faces)
high.data.polygons.foreach_set("use_smooth", np.ones(len(hi_faces), dtype=bool))
material = bpy.data.materials.new("Transfer")
material.use_nodes = True
low.data.materials.append(material)
target = material.node_tree.nodes.new("ShaderNodeTexImage")
material.node_tree.nodes.active = target
high.select_set(True)
low.select_set(True)
bpy.context.view_layer.objects.active = low
passes = {}
for mode in ("NORMAL", "AO"):
    img = bpy.data.images.new(
        mode, width=4 * size, height=size, alpha=False, float_buffer=True
    )
    img.colorspace_settings.name = "Non-Color"
    target.image = img
    bpy.ops.object.bake(
        type=mode,
        use_selected_to_active=True,
        cage_extrusion=0.09,
        max_ray_distance=0.13,
        margin=3,
        normal_space="TANGENT",
    )
    buf = np.empty(4 * size * size * 4, dtype="f")
    img.pixels.foreach_get(buf)
    passes[mode] = buf.reshape(size, 4 * size, 4)
normal, cavity = passes["NORMAL"], passes["AO"][:, :, 0]
assert np.std(normal[:, 2 * size : 3 * size, 0]) > 0.045 and np.mean(cavity) > 0.75
packed = np.empty_like(normal)
packed[:, :, :2] = normal[:, :, :2]
packed[:, :, 2] = cavity
for i, base in enumerate((0.21, 0.29, 0.16, 0.58)):
    start = i * size
    packed[:, start : start + size, 3] = base + 0.14 * np.abs(
        normal[:, start : start + size, 0] - 0.5
    )
data = np.rint(np.clip(packed[::-1], 0, 1) * 255).astype("uint8")


def chunk(tag, raw):
    return (
        struct.pack(">I", len(raw))
        + tag
        + raw
        + struct.pack(">I", zlib.crc32(tag + raw) & 0xFFFFFFFF)
    )


out.write_bytes(
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", struct.pack(">IIBBBBB", 4 * size, size, 8, 6, 0, 0, 0))
    + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + row.tobytes() for row in data), 9))
    + chunk(b"IEND", b"")
)
print("Baked tooling", out, int(len(hi_faces) * 2), "source triangles")
