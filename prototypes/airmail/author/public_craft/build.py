"""Bake the glazed flower boxes, carved Records wings and pavement directions from the playable plan."""
import json
import math
import sys
from pathlib import Path

from layout import COMPASS_AT, RECORDS, uv
from planting import plant
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from roadkit.mesh import Part, unit, write_glb


def rounded(width, depth, radius):
    # Quadratic corners match the original cast-stone planter under the glaze.
    vertices = []
    for start, control, end in (
        ((1,0), (1,1), (0,1)), ((0,1), (-1,1), (-1,0)),
        ((-1,0), (-1,-1), (0,-1)), ((0,-1), (1,-1), (1,0))):
        cx = (width/2-radius)*control[0]
        cz = (depth/2-radius)*control[1]
        for i in range(6):
            t = i/5
            px, pz = [(1-t)**2*a+2*t*(1-t)*b+t*t*c for a,b,c in zip(start,control,end)]
            tx, tz = [2*((1-t)*(b-a)+t*(c-b)) for a,b,c in zip(start,control,end)]
            vertices.append((cx+radius*px,cz+radius*pz,unit((tz,0.,-tx))))
    return vertices


def planter(part, rect):
    x, z, w, d = rect
    x += w/2
    z += d/2
    rim = rounded(w, d, .29)
    distances = [math.dist(a[:2], b[:2]) for a,b in zip(rim, rim[1:]+rim[:1])]
    length = sum(distances)
    # Complete an even number of friezes under the coping. Butt the paintings
    # at a real grout joint, with their brushwork matched across the rounded end.
    repeats = max(2, 2*round(length/(2*1.31)))
    run = length/repeats
    at = 0.
    for i, span in enumerate(distances):
        a, b = rim[i], rim[(i+1)%len(rim)]
        start = at
        while start < at+span-1e-8:
            tile = math.floor(start/run+1e-8)
            stop = min(at+span,(tile+1)*run)
            points, normals, tex = [], [], []
            for p, h, v in ((start,.065,1), (stop,.065,1), (stop,.478,0), (start,.478,0)):
                t = (p-at)/span
                n = unit(tuple((1-t)*j+t*k for j,k in zip(a[2],b[2])))
                points.append((x+(1-t)*a[0]+t*b[0]+.007*n[0],h,z+(1-t)*a[1]+t*b[1]+.007*n[2]))
                normals.append(n)
                u = max(0.,min(1.,p/run-tile))
                tex.append(uv("blossom",u if tile%2==0 else 1.-u,v))
            part.face(points,uv=tex,outward=normals[0],normals=normals)
            start = stop
        at += span
    inset = rounded(w-.105,d-.105,.24)
    for i, (u,v,_) in enumerate(inset):
        a,b,_ = inset[(i+1)%len(inset)]
        positions = [(0.,0.),(u,v),(a,b)]
        part.face([(x+s,.614,z+t) for s,t in positions],outward=(0,1,0),
                  uv=[uv("soil",.5+t/d,.5+s/w) for s,t in positions])


def records_wing(part, centre, span, terrace_height, z, art):
    # Seat the relieved block into the lower street plinth. The string course
    # and rail above cast real shadows onto its top bevel.
    half = span*.466
    h0, h1 = .043, terrace_height-.033
    def ring(inset, forward):
        return [(centre+dx,y,z+forward) for dx,y in
                ((-half+inset,h0+inset),(half-inset,h0+inset),
                 (half-inset,h1-inset),(-half+inset,h1-inset))]
    bed, face = ring(0.,-.003), ring(.016,.018)
    corners = [(0,1),(1,1),(1,0),(0,0)]
    part.face(face,uv=[uv(art,*c) for c in corners],outward=(0,0,1))
    for i, corner in enumerate(bed):
        j = (i+1)%4
        coords = [uv(art,*corners[k]) for k in (i,j,j,i)]
        part.face([corner,bed[j],face[j],face[i]],uv=coords)


def compass(part):
    # A single casting is bedded flush inside one 1.2-metre paving slab.
    x,z = COMPASS_AT
    circle=[(math.sin(i*math.tau/40),math.cos(i*math.tau/40)) for i in range(40)]
    for i,a in enumerate(circle):
        points=[(0.,0.),a,circle[(i+1)%len(circle)]]
        part.face([(x+.475*u,.007,z+.475*v) for u,v in points],
                  uv=[uv("compass",.5+u*.5,.5+v*.5) for u,v in points],outward=(0,1,0))


def build():
    plan = json.loads((RECORDS/"harbour_plan.json").read_text())
    flower_boxes, sculpture, directions = [Part(n) for n in ("TerraceTiles","ArchiveFriezes","QuayWayfinding")]
    beds = [bed["rect"] for bed in plan["paving"]["planters"] if bed["area"]=="cafe"]
    for i,bed in enumerate(beds):
        planter(flower_boxes, bed)
        plant(flower_boxes, bed, i)
    terrace = plan["terraces"][0]
    x,z,w,d = terrace["rect"]
    flight = terrace["flights"][0]
    for a,b,art in ((x,flight["at"]-flight["span"]/2,"register"),
                    (flight["at"]+flight["span"]/2,x+w,"reel")):
        records_wing(sculpture,(a+b)/2,b-a,terrace["h"],z+d,art)
    # A single decision point in the Fountain Quay footway, off the café apron.
    compass(directions)
    parts = [flower_boxes,sculpture,directions]
    write_glb(RECORDS/"public_craft.glb",parts)
    for part in parts:
        print(part.name,len(part.indices)//3,"triangles")


if __name__ == "__main__":
    build()
