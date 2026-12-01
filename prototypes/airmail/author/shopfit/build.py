"""Build the inspectable Meridian pavilion and its single-material near / far meshes."""
import argparse
import json
from pathlib import Path

from geometry import FinishMesh, barrel, casing, crest, disk, frame, plate, write_glb
from surfaces import GAME
from interior import clerk_room
from fixtures import MODULES, counter, module
import rooms

def roof(p, low):
    # A pressed-metal soffit, two rolled nickel edges and a broad vitreous enamel sign band.
    casing(p,0,0,9.23,4.22,.78,[
        (2.975,-.11,"soffit"),(2.99,-.055,"nickel"),(3.035,-.007,"nickel"),
        (3.073,.0,"enamel"),(3.355,0.,"nickel"),(3.38,.006,"ivory"),
        (3.50,-.01,"nickel"),(3.525,-.053,"ivory")],2 if low else 6)
    if not low:
        for xx in [-3.35,-2.64,-1.91,-1.19,-.46,.46,1.19,1.91,2.64,3.35]:
            p.face([(xx-.004,3.527,-2.01),(xx+.004,3.527,-2.01),(xx+.004,3.527,2.01),(xx-.004,3.527,2.01)],
                   "stone",outward=(0,1,0))
    for side in [-1,1]:
        plate(p,0,3.212,side*2.115,6.80,.276,"name",side)
        if not low:
            for xx in [-3.6,-2.4,-1.2,0,1.2,2.4,3.6]:
                plate(p,xx,3.445,side*2.113,.012,.104,"stone",side)
    casing(p,0,-.35,5.96,1.31,.33,[(3.525,0,"nickel"),(3.56,0,"seal"),(3.59,-.025,"nickel")],2 if low else 4)
    barrel(p,4 if low else 11,low)
    crest(p,0,3.55,2.105,.238,1,12 if low else 28)

def pilasters(p, hall,low):
    _,_,w,d=hall['rect']
    for ox,oz in hall["posts"]:
        x,z=ox-w/2,oz-d/2
        # Spun enamel base, straight nickel shaft, flared capitals from the recovered kiosk.
        profile=[(.215,.015,'nickel'),(.218,.080,'brass'),(.209,.103,'enamel'),(.158,.327,'enamel'),
                    (.145,.34,'brass'),(.136,.38,'nickel'),(.113,.401,'nickel'),(.113,2.83,'nickel'),
                    (.14,2.86,'brass'),(.159,2.91,'nickel'),(.156,2.976,'nickel')]
        if low: profile=[profile[i] for i in (0,2,6,7,10)]
        p.turn(x,z,profile,6 if low else 14)
    if low: return
    for x in [-3.25,-1.64,0,1.64,3.25]:
        p.turn(x,1.11,[(0,2.947,'opal'),(.078,2.947,'opal'),(.101,2.957,'brass'),(.103,2.976,'nickel')],10)

def booking(p,low):
    # A continuous customer desk uses the same rolled-edge section as Dispatch.
    desk=FinishMesh("Public counter"); counter(desk,8.12,.55,low)
    p.add(desk,(0,0,-.075))
    casing(p,4.211,-1.035,.40,1.92,.14,[(.015,0.,'enamel'),(.15,0.,'ivory'),
        (2.79,0.,'nickel'),(2.815,0.,'enamel'),(2.974,0.,'ivory')],2 if low else 4)
    casing(p,0,-.11,8.81,.49,.19,[(2.71,0.,'nickel'),(2.745,-.01,'enamel'),
        (2.912,-.01,'nickel'),(2.935,0.,'ivory'),(2.978,0.,'ivory')],2 if low else 4)
    for x,caption in [(-2.46,"tickets"),(0.,"reserve"),(2.46,"routes")]:
        plate(p,x,2.829,.130,1.60,.158,caption)
        if not low:
            for dx in [-.90,-.28,.28,.90]:
                p.box((x+dx,.568,.205),(.014,.69,.017),"shadow")
    for x in [-3.74,-1.23,1.23,3.74]:
        p.box((x,1.878,-.15),(.065,1.664,.072),"nickel")
    if not low:
        for x in (-1.67,.73,3.32): p.add(module("DeskLamp",low),(x,1.04,-.127))

def court_side(p,low):
    # A second public face addresses Fountain Court. The enamel crest and printed routes give it its own composition.
    p.box((0,1.986,-2.053),(8.34,1.91,.064),"ivory")
    p.box((0,.60,-2.064),(8.36,.79,.049),"ivory")
    for x in ([] if low else [-3.65,-2.80,-1.88,-.95,0,.95,1.88,2.80,3.65]):
        p.box((x,1.575,-2.089),(.012,2.72,.013),"stone")
    crest(p,.35,1.96,-2.103,.373,-1,12 if low else 28)
    plate(p,.35,1.39,-2.091,1.77,.214,"quay",-1)
    frame(p,-2.82,1.72,-2.122,1.62,1.39,"map",-1,.057)
    frame(p,2.91,1.72,-2.122,1.03,1.38,"board",-1,.057)
    x,z=4.414,-1.03
    p.box((x,1.91,z),(.043,1.03,.62),"nickel")
    pts=[(x+.024,y,z+dz) for y,dz in [(1.445,.273),(1.445,-.273),(2.375,-.273),(2.375,.273)]]
    p.face(pts,"poster2",[(0,1),(1,1),(1,0),(0,0)],outward=(1,0,0))
    if not low:
        for x in [-3.91,3.92]: frame(p,x,.45,-2.069,.36,.18,"vent",-1,.015)

def components(hall,low=False):
    result=[]
    for name,make in [("Enamel_canopy",roof),("Nickel_columns",lambda p,l:pilasters(p,hall,l)),
                      ("Booking_windows",booking),("Clerk_workroom",clerk_room),("Court_directory",court_side)]:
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
