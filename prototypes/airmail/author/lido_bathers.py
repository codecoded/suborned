"""Prepare the crowd base v1 for a shared GPU breaststroke and two small bow waves."""

import argparse
from pathlib import Path

import numpy as np
from crowd_bake import Figure, Library


def bake(source, output):
    figure = Figure(source)
    attr = figure.attributes
    pos, normal = attr["POSITION"], attr["NORMAL"]
    index = list(figure.array(figure.primitive["indices"]).ravel())
    names = [figure.nodes[i]["name"].split(":")[-1] for i in figure.joints]
    weights = attr["WEIGHTS_0"].astype(float)
    weights /= weights.sum(axis=1, keepdims=True)
    groups = np.array([name.removeprefix("Left").removeprefix("Right") for name in names])[attr["JOINTS_0"]]
    arms = np.column_stack(
        [
            np.sum(weights * np.isin(groups, bones), axis=1)
            for bones in [("Arm", "ForeArm", "Hand"), ("ForeArm", "Hand")]
        ]
    )
    flags = list(np.zeros_like(arms))
    positions, normals, influence = list(pos), list(normal), list(arms)
    for side in [-1, 1]:
        start = len(positions)
        for i in range(9):
            t = i / 8
            x, z = 0.18 + 0.46 * t, 0.56 - 0.92 * t
            width = 0.012 + 0.034 * np.sin(t * np.pi)
            for edge in [0, 1]:
                positions.append([side * (x + edge * width), 0.029, z])
                normals.append([0, 1, 0])
                influence.append([0, 0])
                flags.append([t, 1])
            if i:
                a = start + (i - 1) * 2
                index.extend(
                    [a, a + 1, a + 2, a + 2, a + 1, a + 3]
                    if side < 0
                    else [a, a + 2, a + 1, a + 2, a + 3, a + 1]
                )
    lib = Library()
    fields = {
        name: lib.attribute(np.array(values), kind, 5126)
        for name, values, kind in [
            ("POSITION", positions, "VEC3"),
            ("NORMAL", normals, "VEC3"),
            ("TEXCOORD_0", influence, "VEC2"),
            ("TEXCOORD_1", flags, "VEC2"),
        ]
    }
    indices = lib.attribute(np.array(index).reshape(-1, 1), "SCALAR", 5123)
    lib.doc["meshes"].append(
        {"name": "LidoBather", "primitives": [{"attributes": fields, "indices": indices}]}
    )
    lib.doc["nodes"].append({"name": "LidoBather", "mesh": 0})
    lib.doc["scenes"][0]["nodes"].append(0)
    lib.save(output)
    print(f"{len(index) // 3} triangles including both wakes, one opaque surface")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="low-poly-people/assets/base_v1/base.glb")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    bake(args.source, args.output)
