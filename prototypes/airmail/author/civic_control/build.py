"""Blender --background --python build.py. Reuse the Unity FBX at each LOD and form its relay bank in metres."""
from pathlib import Path
import math
import sys

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(HERE.parent / "roadkit"))
from mesh import Part, write_glb

sys.path.insert(0, str(HERE))
from service import door_parts, aperture, fit_door, rack, LEAF
from cuts import CUTS, HEAD, BLUE, PEARL, GOLD, JOINT, STONE, BOARD, SERIAL, LENS


class Casting(Part):
    relay_press = False

    def face(self, points, slot=BLUE, uv=None, outward=None, signal=0, normals=None):
        if self.relay_press:
            # Match the crest of the original casting with a shallower pressing on the long bonnet.
            points=[(x,.175+(y-.15)*.90,z) for x,y,z in points]
        if uv is None:
            p,q,r = map(Vector,points[:3])
            axis=max(range(3), key=lambda i:abs((q-p).cross(r-p)[i]))
            axes=[(2,1),(0,2),(0,1)][axis]
            xy=[(p[axes[0]],-p[axes[1]]) for p in points]
            # Millimetre grain stays at the same density on short folded returns.
            uv=[(.05+(u-min(v[0] for v in xy))*.27,.05+(v-min(t[1] for t in xy))*.27) for u,v in xy]
        x,y,X,Y=CUTS[slot]
        pad=0 if slot==HEAD else 3
        mapped=[((x+pad+min(1,max(0,u))*(X-x-2*pad))/1024,
                 (y+pad+min(1,max(0,v))*(Y-y-2*pad))/1024) for u,v in uv]
        super().face(points,slot,mapped,outward,signal,normals)


def original(part, lod):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path=ROOT/f"unity/Assets/Suborned/Kit/Models/Booths/DK_CivicCabinet_L{lod}.fbx"
    bpy.ops.import_scene.fbx(filepath=str(path))
    o=next(o for o in bpy.context.scene.objects if o.type=="MESH")
    m=o.data
    m.calc_loop_triangles()
    uv=m.uv_layers.active.data
    nmat=o.matrix_world.to_3x3().inverted().transposed()
    def axes(vec): return (vec.x,vec.z,-vec.y)
    points=[]
    for vert in m.vertices:
        a,b,c=axes(o.matrix_world @ vert.co)
        points.append(Vector((a*1.26,b*1.26+.175,c*1.26)))
    moving=door_parts(m,points)
    assert moving, "Numbered service door missing from the source cabinet"
    for t in m.loop_triangles:
        label=o.material_slots[t.material_index].name
        slot=GOLD if "Brass" in label else JOINT if "InstrumentInk" in label else LENS if "AmberLens" in label else HEAD
        p=[]; st=[]; normals=[]
        for li in t.loops:
            p.append(points[m.loops[li].vertex_index])
            normals.append(axes((nmat @ m.corner_normals[li].vector).normalized()))
            u,v=uv[li].uv
            st.append((u,1.-v))
        # The original upper amber and lower pearl jewels are wired to two independent circuits.
        lower=slot==HEAD and all(.432<x<.483 and .650<y<.753 and z>.321 for x,y,z in p)
        if t.vertices[0] in moving:
            part.face(p,slot,st,signal=LEAF,normals=normals)
            continue
        tri=list(zip(p,map(Vector,st),map(Vector,normals)))
        for polygon in aperture(tri):
            pos,uvs,directions=zip(*polygon)
            part.face(pos,LENS if lower else slot,uvs,signal=2 if lower else int(slot==LENS),
                      normals=[n.normalized() for n in directions])


def formed(part, rows, mid, front, back, segments):
    rings=[]
    for w,y,r,slot in rows:
        ring=[]
        for cx,cz,start in [(w-r,front-r,0),(-w+r,front-r,90),(-w+r,back+r,180),(w-r,back+r,270)]:
            for i in range(segments+1):
                a=math.radians(start+90*i/segments)
                ring.append((cx+r*math.cos(a),y,cz+r*math.sin(a)))
        rings.append(ring)
    for j,(a,b) in enumerate(zip(rings,rings[1:])):
        for i in range(len(a)):
            k=(i+1)%len(a)
            x=(a[i][0]+a[k][0])/2
            z=(a[i][2]+a[k][2])/2
            part.face([a[i],a[k],b[k],b[i]],rows[j][3],outward=(x,0,z-mid))
    # All caps have a straight long centre run. A fan from an interior point avoids degenerate bevel triangles.
    for ring,up,slot in ((rings[0],-1,rows[0][3]),(rings[-1],1,rows[-1][3])):
        for i,a in enumerate(ring):
            part.face([(0,a[1],mid),a,ring[(i+1)%len(ring)]],slot,outward=(0,up,0))


def plaque(p, side, z, width, bottom, top, slot, offset):
    # Outside viewer's right points toward local +Z on the west flank.
    a=z+side*width/2; b=z-side*width/2
    pts=[(side*offset,bottom,a),(side*offset,bottom,b),(side*offset,top,b),(side*offset,top,a)]
    p.face(pts,slot,[(0,1),(1,1),(1,0),(0,0)],outward=(side,0,0))


def relay(p, near):
    seg=4 if near else 3
    formed(p,[(.72,0,.15,STONE),(.74,.035,.15,STONE),(.74,.15,.15,STONE),(.704,.18,.14,STONE)],-1.35,.50,-3.20,seg)
    p.relay_press=True
    formed(p,[(.60,.15,.12,JOINT),(.622,.22,.13,GOLD),(.648,.241,.13,BLUE),
              (.648,1.395,.13,GOLD),(.665,1.418,.14,JOINT)],-1.65,-.274,-3.10,seg)
    formed(p,[(.668,1.403,.13,JOINT),(.691,1.428,.14,GOLD),(.692,1.454,.14,PEARL),
              (.694,1.501,.15,PEARL),(.679,1.548,.18,PEARL),(.602,1.602,.21,PEARL),
              (.55,1.616,.22,PEARL)],-1.68,-.235,-3.123,seg)
    for side in [-1,1]:
        for z in [-.997,-2.338]:
            p.box((side*.65,.78,z),(.028,1.02,1.255),JOINT)
            p.box((side*.669,.777,z),(.024,.984,1.216),BLUE)
            p.box((side*.683,.777,z),(.012,.37,.81),JOINT)
            for i in range(5):
                h=.61+i*.069
                p.face([(side*.681,h+.053,z-.41),(side*.681,h+.053,z+.41),
                        (side*.707,h+.014,z+.393),(side*.707,h+.014,z-.393)],BLUE,
                        outward=(side,.4,0))
            p.box((side*.687,.44,z-.43),(.037,.092,.045),GOLD)
            if near:
                for hinge in [.48,1.11]: p.box((side*.685,hinge,z+.527),(.033,.094,.035),GOLD)
        # Thin lithographed enamel transfers over formed metal: no extra transparent draw.
        plaque(p,side,-1.68,2.38,1.00,1.382,BOARD,.694)
        for z,signal in [(-.48,1),(-.57,2)]:
            p.box((side*.687,1.325,z),(.035,.045,.045),GOLD)
            p.box((side*.712,1.325,z),(.016,.029,.029),LENS,signal=signal)
    p.relay_press=False
    # A screwed number plate on the original left door, above the convex hand latch.
    p.face([(-.542,.800,.339),(-.266,.800,.339),(-.266,1.006,.339),(-.542,1.006,.339)],
           SERIAL,[(0,1),(1,1),(1,0),(0,0)],outward=(0,0,1),signal=LEAF)


if __name__=="__main__":
    parts=[]
    for level,tier in enumerate(["Near","Play"],1):
        p=Casting("Control"+tier)
        original(p,level)
        relay(p,level==1)
        fit_door(p,level==1)
        inside=Casting("Relay"+tier)
        rack(inside,level==1)
        parts.extend([p,inside])
        print(tier,"casting",len(p.indices)//3,"relay works",len(inside.indices)//3,"triangles")
    write_glb(ROOT/"prototypes/airmail/game/records/records_control.glb",parts)
