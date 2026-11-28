"""Bake the court's fixed geometry into a metre-spaced sky and first-bounce volume."""

import struct
import sys
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_arcade import bake


def run(source, destination):
    parts, finishes = [], []
    with source.open("rb") as stream:
        while header := stream.read(16):
            count, r, g, b = struct.unpack("<Ifff", header)
            corners = np.frombuffer(stream.read(count*12), dtype="<f4").reshape(-1,3)
            parts.append(corners)
            finishes.append(np.tile((r,g,b),(count//3,1)))
    vertices = np.vstack(parts)
    triangles = np.arange(len(vertices)).reshape(-1,3)[:,::-1].tolist()
    tree = BVHTree.FromPolygons(vertices.tolist(), triangles, all_triangles=True)
    grid = bake(tree,np.vstack(finishes),first=(-24.,.22,-29.),size=(50,12,31))
    destination.write_bytes(grid.tobytes())
    print("Court sky visibility percentiles", np.percentile(grid[...,3],[10,50,90]))


if __name__ == "__main__":
    run(*map(Path,sys.argv[sys.argv.index("--")+1:]))
