"""Build the inspectable Meridian pavilion and its single-material near / far meshes."""
import argparse
import json
from pathlib import Path

from geometry import FinishMesh, casing, write_glb
from pavilion import canopy, clock_tower, stone_piers, counters, directory
from surfaces import GAME
from interior import clerk_room
from fixtures import MODULES, counter, module
import rooms

def booking(p,low):
    # A continuous customer desk uses the same rolled-edge section as Dispatch.
    desk=FinishMesh("Public counter"); counter(desk,8.12,.55,low)
    p.add(desk,(0,0,-.075))
    casing(p,4.211,-1.035,.40,1.92,.14,[(.015,0.,'seal'),(.15,0.,'ivory'),
        (2.79,0.,'brass'),(2.815,0.,'claret'),(2.974,0.,'ivory')],2 if low else 4)
    counters(p,low)
    if not low:
        for x in (-1.67,.73,3.32): p.add(module("DeskLamp",low),(x,1.04,-.127))

def components(hall,low=False):
    result=[]
    for name, make in [
        ("Enamel_canopy", canopy), ("Clock_mast", lambda p,l: clock_tower(p,hall,l)),
        ("Stone_piers", lambda p,l: stone_piers(p,hall,l)), ("Booking_windows", booking),
        ("Clerk_workroom", clerk_room), ("Court_directory", lambda p,l: directory(p,hall,l)),
    ]:
        part=FinishMesh(name)
        make(part,low)
        part.bake_lamp_fill([(x,2.47,-1.76) for x in (-2.46,0.,2.46)])
        result.append(part)
    return result

def joined(name,parts):
    result=FinishMesh(name)
    for p in parts:
        offset=len(result.vertices);result.vertices.extend(p.vertices)
        result.indices.extend(i+offset for i in p.indices)
    return result

if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--source',type=Path,help='Also save the individual authoring parts for Blender')
    cli.add_argument('--out',type=Path,default=GAME/'records/meridian_tickets.glb')
    cli.add_argument('--catalogue',type=Path,help='Export the nine individual parts at their insertion origins')
    cli.add_argument('--interiors',type=Path,default=GAME/'records/civic_shopfit.glb')
    args=cli.parse_args()
    hall=next(h for h in json.loads((GAME/'roadkit/precinct.json').read_text())['halls'] if h['name']=='tickets')
    near=components(hall);far=components(hall,True)
    if args.source:write_glb(args.source,near)
    if args.catalogue:
        write_glb(args.catalogue,[module(name) for name in MODULES])
    room_meshes=[make(low) for make in (rooms.dispatch,rooms.reading) for low in (False,True)]
    write_glb(args.interiors,room_meshes)
    lods=[joined("BookingNear",near),joined("BookingFar",far)]
    write_glb(args.out,lods)
    for mesh in lods+room_meshes: print(mesh.name,len(mesh.indices)//3,'triangles',len(mesh.vertices),'vertices')
