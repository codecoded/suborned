"""Fit the shared Harbour lighting profiles to an existing single-surface batch."""
from functools import lru_cache
from pathlib import Path
import json
import subprocess
from roadkit.mesh import Part, write_glb

AUTHOR = Path(__file__).resolve().parent
SOURCE = AUTHOR.parents[1]/"camera-court/massing/luminaire-profiles.js"
CIRCUIT = 14


@lru_cache
def library():
    return json.loads(subprocess.check_output(["bun", str(SOURCE)]))


def fitting(part, kind, centre, radius, axis=(0, 1)):
    # The open back of a half-cylinder sits in the escutcheon, +Z faces the street.
    nx,nz = axis
    if hasattr(part, "lamps") and kind in ("wall","stage","apron","ceiling"):
        part.lamps.append((kind,centre,radius,axis))
    def rotate(x,y,z):
        return (nz*x+nx*z,y,-nx*x+nz*z)
    for face in library()[kind]:
        points, normals, uvs = [], [], []
        for x,y,z,a,b,c,s,t in face["vertices"]:
            xyz=rotate(x,y,z)
            points.append(tuple(o+radius*v for o,v in zip(centre,xyz)))
            normals.append(rotate(a,b,c))
            uvs.append((s,t))
        part.face(points,0,uvs,outward=normals[0],signal=CIRCUIT,normals=normals)


def cafe_mesh(directory):
    lamp=Part("PressedGlass")
    fitting(lamp,"ceiling",(0,0,0),1)
    write_glb(directory/"canopy_light.glb",[lamp])
