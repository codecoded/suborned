"""Check every outdoor walk-grid sample and the width of every public stair against the rendered floor kit.

uv run --python 3.12 --script harbour_floor_audit.py <export directory>
"""
# /// script
# requires-python = ">=3.10"
# dependencies = ["embreex==4.4.0.post1", "numpy"]
# ///
from collections import Counter
import json
import math
from pathlib import Path
import struct
import sys

from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene
import numpy as np


def supporting_faces(path):
    chunks = []
    with path.open("rb") as stream:
        def count():
            return struct.unpack("<I", stream.read(4))[0]

        def buffer():
            return stream.read(count())

        for _ in range(count()):
            kind, section, *_ = buffer().decode().split("__")
            positions = np.frombuffer(buffer(), "<f4").reshape(-1, 3)
            buffer()  # Normals
            buffer()  # Colours
            uv = np.frombuffer(buffer(), "<f4").reshape(-1, 2)
            faces = np.frombuffer(buffer(), "<i4").reshape(-1, 3)
            if not np.isfinite(positions).all():
                raise ValueError(f"Invalid geometry in {kind}/{section}")
            if section in ("sidewalk", "carriageway") or kind == "pavers":
                chunks.append(positions[faces])
            elif kind == "floorwork" and section != "city_ground":
                # Cut kerb stones and the aircraft cabin floor support travel. Studs, planting,
                # trim and the distant ground beneath the map cannot pass this test.
                chunks.append(positions[faces[np.isin(uv[faces[:, 0], 0], (2, 7))]])
    faces = np.concatenate(chunks)
    # Godot uses clockwise front faces. An underside or a vertical fascia
    # below the query point must never stand in for a missing tread.
    normal = np.cross(faces[:,2]-faces[:,0], faces[:,1]-faces[:,0])
    vertices = faces[normal[:,1] > .6*np.linalg.norm(normal,axis=1)].reshape(-1, 3)
    scene = EmbreeScene()
    mesh = TriangleMesh(scene, vertices, np.arange(len(vertices), dtype="i").reshape(-1, 3))
    return scene, mesh


def walk_grid(plan, area, level, grid):
    x, z = area["bounds"][:2]
    step = grid["step"]
    points = [(x+ix*step, plan["heights"][level], z+iz*step)
              for iz, row in enumerate(grid["rows"])
              for lower, upper in zip(row[::2], row[1::2]) for ix in range(lower, upper)]
    points = np.array(points, dtype="f").reshape(-1, 3)
    if level == 0:
        for top in plan["streetTops"]:
            x, z, width, depth = top["rect"]
            inside = ((points[:,0] >= x) & (points[:,0] <= x+width) &
                      (points[:,2] >= z) & (points[:,2] <= z+depth))
            points[inside,1] = np.maximum(points[inside,1], top["h"])
    return points


def stair_samples(plan, stair):
    a, b = stair["a"], stair["b"]
    start = np.array([a["x"], plan["heights"][a["level"]], a["z"]])
    run = np.array([b["x"], plan["heights"][b["level"]], b["z"]]) - start
    count = math.ceil(run[1]/.185)
    side = np.array([-run[2], 0., run[0]]) / math.hypot(run[0], run[2])
    return np.array([start+run*((i+.5)/count)+side*offset
                     for i in range(count) for offset in (0, stair["width"]*.36, -stair["width"]*.36)], dtype="f")


def check(scene, points, drop, title):
    if not len(points):
        return
    # Move off exact triangle edges by a tenth of a millimetre. The start is
    # above the highest tread within a grid cell, below the next storey.
    origins = points + np.array([.00013, .15, .00013], dtype="f")
    down = np.zeros_like(origins)
    down[:,1] = -1
    hit = scene.run(origins, down, output=1)
    failed = (hit["primID"] < 0) | (hit["tfar"] > .15+drop)
    if np.any(failed):
        raise ValueError(f"{title}: {failed.sum()} unsupported samples; first at {points[failed][0].tolist()}")


def main(directory):
    plan = json.loads((directory/"harbour_plan.json").read_text())
    scene, geometry = supporting_faces(directory/"city.meshes")
    counts = Counter()
    for area in plan["regions"]:
        for level, grid in enumerate(area["floors"]):
            points = walk_grid(plan, area, level, grid)
            check(scene, points, .26 if level == 0 else .13, f"{area['id']} {level}")
            counts[area["id"]] += len(points)
    treads = 0
    for stair in plan["stairs"]:
        points = stair_samples(plan, stair)
        check(scene, points, .12, stair["name"])
        treads += len(points)//3
    print(json.dumps({"walkSamples": sum(counts.values()), "regions": dict(counts), "levels": plan["heights"],
                      "flights": len(plan["stairs"]), "treads": treads, "treadSamples": 3*treads}))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
