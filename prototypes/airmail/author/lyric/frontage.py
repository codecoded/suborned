"""Bent enamel canopy and porcelain cinema blade. Local coordinates match the street survey."""
import json
from math import cos, sin, hypot, pi
from pathlib import Path
from metalwork import board, print_face
from roadkit.mesh import unit
from stock import BRASS, NICKEL, RED, CLARET, JET, IVORY, BLADE

PLAN = json.loads((Path(__file__).resolve().parents[3]/"camera-court/massing/lyric-plan.json").read_text())
# Perimeter rows: point, outward unit normal, clear soffit height, overhang and brow height.
BROW = PLAN['brow']

def at(row, offset, y):
    x,z,nx,nz,*_ = row
    return (x+nx*offset, y, z+nz*offset)

def section(row):
    low,lip,depth = row[4:]
    return [(-2.10,low+.14,IVORY,2), (lip-.70,low+.01,BRASS,2),
            (lip-.65,low+.005,RED,4), (lip-.10,low-.07,RED,4),
            (lip+.015,low+.014,BRASS,4), (lip+.05,low+.065,CLARET,10),
            (lip+.12,low+.19,CLARET,10), (lip+.145,low+depth*.54,CLARET,0),
            (lip+.11,low+depth-.12,RED,0), (lip+.055,low+depth-.055,NICKEL,0),
            (lip+.07,low+depth+.012,BRASS,0), (lip-.03,low+depth+.055,CLARET,0),
            (-2.10,low+depth-.025,JET,0)]

def canopy(part,near):
    rows=BROW if near else [BROW[i] for i in (0,2,4,5,7,9,11,13,15,17,19,21)]
    walked=0.
    pitch=.82
    lamp=.38
    for a,b in zip(rows,rows[1:]):
        aa,bb=section(a),section(b)
        if not near:
            aa=[aa[i] for i in (0,2,3,4,5,7,9,11,12)]
            bb=[bb[i] for i in (0,2,3,4,5,7,9,11,12)]
        span=hypot(at(b,b[5],0)[0]-at(a,a[5],0)[0],at(b,b[5],0)[2]-at(a,a[5],0)[2])
        for i in range(len(aa)-1):
            u,y,slot,mood=aa[i];v,h,_,_=aa[i+1]
            pts=[at(a,u,y),at(b,*bb[i][:2]),at(b,*bb[i+1][:2]),at(a,v,h)]
            dr,dh=v-u,h-y
            normals=[unit((dh*q[2],-dr,dh*q[3])) for q in (a,b,b,a)]
            # Metre-based panel registration. Smooth across the plan curve, hard at metal folds.
            uv=[(s/1.55,t) for s,t in [(walked,1),(walked+span,1),(walked+span,0),(walked,0)]]
            if slot==CLARET:
                uv=[(s/1.55,(yy-q[4])/q[6]) for s,yy,q in
                    [(walked,y,a),(walked+span,bb[i][1],b),(walked+span,bb[i+1][1],b),(walked,h,a)]]
            if i==len(aa)-2:
                # Standing seams follow the curved survey on the lid, independent of the vertical enamel lip.
                slot,mood=RED,11
                uv=[(walked,-u),(walked+span,-bb[i][0]),(walked+span,-bb[i+1][0]),(walked,-v)]
            part.face(pts,slot,uv,normals[0],signal=mood,normals=normals)
        # Flash the inner roof back to the salon. A circular offset past its centre would fold the
        # sheets over one another; the curved corner tapers into a single point on the inner wall.
        def inner(row):
            x,z,nx,nz=row[:4]
            return (max(-4.20,x) if nz>.001 else -4.20,7.095,min(z,2.61))
        lip_a=at(a,-2.10,a[4]+a[6]-.025)
        lip_b=at(b,-2.10,b[4]+b[6]-.025)
        ia,ib=inner(a),inner(b)
        deck=[lip_a,lip_b,ib] if ia==ib else [lip_a,lip_b,ib,ia]
        coord=[(walked,2.10),(walked+span,2.10),(walked+span,4.4),(walked,4.4)]
        part.face(deck,RED,coord[:len(deck)],(0,1,0),signal=11)
        # Bulbs hang below the lip. Their globes have silhouettes against people and glass at street height.
        while lamp<walked+span:
            t=(lamp-walked)/span
            row=[k+(j-k)*t for k,j in zip(a,b)]
            x,y,z=at(row,row[5]+.028,row[4]-.05)
            opal(part,x,y,z,.146,near)
            lamp+=pitch
        walked+=span
    for row,sign in [(rows[0],-1),(rows[-1],1)]:
        levels=section(row)
        # Close each exposed end as structural cross-sections, including its sloping underside.
        outline=[at(row,r,y) for r,y,_,_ in levels]
        part.face(outline,CLARET,outward=(sign*row[3],0,-sign*row[2]))

def opal(part,x,y,z,r,near=True):
    if not near:
        # At 54 metres a dome spans a few pixels. An octahedral opal keeps its outline in every view.
        ring=[(x+r,y-.12,z),(x,y-.12,z+r),(x-r,y-.12,z),(x,y-.12,z-r)]
        for i,a in enumerate(ring):
            b=ring[(i+1)%4]
            mid=((a[0]+b[0])/2-x,0,(a[2]+b[2])/2-z)
            for dy in (-1,1):
                part.face([a,b,(x,y-.12+dy*r,z)],IVORY,outward=(mid[0],dy*r,mid[2]),signal=3)
        return
    if near:
        part.turn(x,z,[(r*.62,y-.07,BRASS),(r*.65,y+.015,BRASS)],8)
    yc=y-.105
    rings=[(.45,.69),(.94,.34),(1.,-.24),(.68,-.78),(0,-1.)] if near else [(.67,.55),(1.,-.12),(0,-1.)]
    part.turn(x,z,[(rr*r,yc+hh*r,IVORY) for rr,hh in reversed(rings)],10 if near else 6,3)

def blade(part,near):
    spec=PLAN['blade'];x,z=spec['centre'];base,top=spec['base'],spec['height']
    half=spec['width']/2; thick=spec['depth']/2
    # Opaque ivory edge and eased shoulders enclose the inset claret sign. No foot or pole below the canopy.
    outline=[(-half+.16,base),(-half,base+.2),(-half,top-.30),(-half+.075,top-.10),
             (-half+.28,top),(half-.28,top),(half-.075,top-.10),(half,top-.30),
             (half,base+.2),(half-.16,base)]
    for sign in (-1,1):
        pts=[(x+sign*thick,yy,z+u) for u,yy in outline]
        part.face(pts,IVORY,outward=(sign,0,0))
        low=base+.78
        for margin,depth,slot in [(.12,.018,BRASS),(.168,.035,CLARET)]:
            part.box((x+sign*(thick+depth), (low+top-.32)/2,z),(.032,top-.32-low,2*(half-margin)),slot)
        face_x=x+sign*(thick+.059)
        def p(u,v):return (face_x,v,z-sign*u)
        w=half-.20
        print_face(part,[p(-w,low+.14),p(w,low+.14),p(w,top-.52),p(-w,top-.52)],BLADE,(sign,0,0))
    for a,b in zip(outline,outline[1:]+outline[:1]):
        for lo,hi,slot in [(-thick,-thick*.70,BRASS),(-thick*.70,thick*.70,IVORY),(thick*.70,thick,BRASS)]:
            part.face([(x+lo,a[1],z+a[0]),(x+hi,a[1],z+a[0]),(x+hi,b[1],z+b[0]),(x+lo,b[1],z+b[0])],
                      slot,outward=(0,b[0]-a[0],a[1]-b[1]))
