"""Extract the public window frames and relay stair from the Quay Exchange Blender master.

Run in Blender with the architectural study open. Pass the output JSON after --.
Coordinates here are the master's metres, along the street, into the plot and up.
"""
import json
import sys
from collections import defaultdict
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


def components(obj):
    mesh = obj.data
    parent = list(range(len(mesh.vertices)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for edge in mesh.edges:
        a, b = edge.vertices
        parent[root(a)] = root(b)
    groups = defaultdict(list)
    for vertex in mesh.vertices:
        groups[root(vertex.index)].append(obj.matrix_world @ vertex.co)
    return groups.values()


def bounds(points):
    return [v for i in range(3) for v in (min(p[i] for p in points), max(p[i] for p in points))]


def millimetres(values):
    return [round(v * 1000) for v in values]


def measured_stair():
    steps, floors, rails = [], [], []
    for stock in ("granite", "interior", "brass", "bronze", "nickel", "cream ceramic"):
        for points in components(bpy.data.objects[stock]):
            a, b, c, d, lo, hi = bounds(points)
            if lo < 9.60 or hi > 17.56:
                continue
            if stock in ("granite", "interior"):
                if (len(points) == 8 and 0 < hi - lo < .22 and a >= -4.05 and b <= 3.0
                        and c >= -1.24 and d <= 1.93 and hi <= 16.68):
                    (steps if stock == "granite" else floors).append(millimetres((a,b,c,d,lo,hi)))
            elif a > -4 and b < 1.95 and c >= -.42 and d < 1.93 and len(points) >= 12 and len(points) % 2 == 0:
                # Each turned railing piece in the source has two ordered end rings.
                half = len(points) // 2
                start = sum(points[:half], Vector()) / half
                end = sum(points[half:], Vector()) / half
                radius = (points[0] - start).length
                if (end-start).length > .55 and .017 < radius < .078:
                    rails.append([stock, *millimetres((*start, *end, radius))])
    if len(steps) < 40 or not floors or len(rails) < 20:
        raise ValueError("The master no longer contains the complete relay stair")
    return {"steps": steps, "floors": floors, "rails": rails}


# The two public windows, including the return of the enamel moulding and the recessed liner.
WINDOWS = [(-3.63,2.37,-1.505,-.965,10.675,15.885), (-3.47,1.34,-.775,-.235,17.445,20.555)]


def window_stock(stock):
    obj = bpy.data.objects[stock]
    source = obj.data
    joined = bmesh.new()
    verts = {}
    for polygon in source.polygons:
        points = [obj.matrix_world @ source.vertices[i].co for i in polygon.vertices]
        if not any(all(a <= p.x <= b and c <= p.y <= d and lo <= p.z <= hi for p in points)
                   for a,b,c,d,lo,hi in WINDOWS):
            continue
        face = []
        for p in points:
            key = tuple(millimetres(p))
            if key not in verts:
                verts[key] = joined.verts.new(p)
            face.append(verts[key])
        if len(set(face)) == len(face) and not joined.faces.get(face):
            joined.faces.new(face)
    # The shoulder clipping in the master left coplanar cuts. Keep its actual rounded profiles.
    bmesh.ops.dissolve_limit(joined, angle_limit=.002, verts=list(joined.verts), edges=list(joined.edges))
    bmesh.ops.triangulate(joined, faces=list(joined.faces))
    joined.verts.index_update()
    positions = [millimetres(v.co) for v in joined.verts]
    indices = [v.index for face in joined.faces for v in face.verts]
    joined.free()
    if len(indices) < 36:
        raise ValueError("Missing public window stock: " + stock)
    return {"stock": stock, "points": positions, "indices": indices}


data = measured_stair()
data["frames"] = [window_stock(stock) for stock in ("lapis", "nickel", "bronze")]
output = Path(sys.argv[sys.argv.index("--")+1])
output.write_text(json.dumps(data, separators=(",", ":")) + "\n")
