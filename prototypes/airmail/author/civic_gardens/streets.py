"""Bake the planting plan into independently culled streets with one surface per street."""
import json
from math import cos, radians, sin

import numpy as np

from roadkit.mesh import Part, write_glb
from stock import RECORDS


def placements(name, block):
    for species, x, y, z, yaw, size in block.get("trees", []):
        yield species, (x, y, z), yaw, (size, size, size)
    for i, (x, y, z, yaw, width) in enumerate(block.get("troughs", [])):
        species = "JasmineTrough" if i % 2 == 0 else "FernTrough"
        yield species, (x, y, z), yaw, (width / 3.87, .79 if name == "CafeWindows" else 1., 1.)
    for x, y, z, size in block.get("baskets", []):
        yield "Basket", (x, y, z), (x * 37.) % 360., (size, size, size)


def bake(parts):
    plan = json.loads((RECORDS / "harbour_gardens.json").read_text())
    nursery = {p.name: (np.asarray(p.vertices), np.asarray(p.indices)) for p in parts}
    streets, origins = [], {}
    for name, block in plan.items():
        stock = list(placements(name, block))
        centre = np.mean([at for _, at, _, _ in stock], axis=0)
        origins[name] = centre.tolist()
        patch = Part(name)
        for kind, at, yaw, scale in stock:
            turn = radians(yaw)
            rotation = np.array([[cos(turn), 0., sin(turn)], [0., 1., 0.], [-sin(turn), 0., cos(turn)]])
            original, indices = nursery[kind]
            verts = original.copy()
            verts[:, :3] = (original[:, :3] * scale) @ rotation.T + at - centre
            normals = (original[:, 3:6] / scale) @ rotation.T
            verts[:, 3:6] = normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1.e-9)
            patch.indices.extend(indices + len(patch.vertices))
            patch.vertices.extend(verts)
        streets.append(patch)
    write_glb(RECORDS / "harbour_garden_stock.glb", streets, origins)
