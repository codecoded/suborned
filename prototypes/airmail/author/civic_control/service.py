"""Open the existing casting and fit the field-service hardware in cabinet-local metres."""
import math
from mathutils import Vector
from cuts import BLUE, PEARL, GOLD, JOINT, LENS, CAMERA, LAMPS, DISPATCH, DIAGRAM, LOOM

HINGE = (-.592, .337)
LEAF = 3

def door_parts(mesh, points):
    # The Unity FBX joins several named pressings into one mesh, splitting vertices at UV seams.
    # Recover its connected pressings so both sides of the original leaf and its latch move together.
    roots = {}
    def root(v):
        while v in roots:
            v = roots[v]
        return v
    keys = [tuple(round(c, 5) for c in p) for p in points]
    for tri in mesh.loop_triangles:
        a, b, c = [root(keys[i]) for i in tri.vertices]
        for k in (b, c):
            if root(k) != a:
                roots[k] = a
    members = {}
    for k in keys:
        members.setdefault(root(k), []).append(k)
    doors = {island for island, pts in members.items() if all(
        -.592 < x < .287 and .365 < y < 1.29 and z > .295 for x, y, z in pts)}
    return {i for i,k in enumerate(keys) if root(k) in doors}

def aperture(triangle):
    """Keep the exterior of the service well, interpolating original UVs and normals at each cut."""
    planes=((0,-.566,1),(0,.264,-1),(1,.385,1),(1,1.273,-1),(2,-.055,1))
    if any(all((v[0][axis]-edge)*sign<=0. for v in triangle) for axis,edge,sign in planes):
        yield triangle
        return
    inside = triangle
    for axis, edge, sign in planes:
        distances = [(v[0][axis]-edge)*sign for v in inside]
        if max(distances) <= 0:
            yield inside
            return
        if min(distances) >= 0:
            continue
        keep, remainder = [], []
        for j, (v, dist) in enumerate(zip(inside, distances)):
            previous, last = inside[j-1], distances[j-1]
            if dist*last < 0:
                f = last/(last-dist)
                cut = tuple(a.lerp(b,f) for a,b in zip(previous,v))
                keep.append(cut)
                remainder.append(cut)
            if dist <= 0: keep.append(v)
            if dist >= 0: remainder.append(v)
        if len(keep) >= 3: yield keep
        inside = remainder
        if len(inside) < 3: return

def front(p,x,y,z,w,h,slot,signal=0,back=False):
    sign = -1 if back else 1
    pts=[(x-w*sign/2,y-h/2,z),(x+w*sign/2,y-h/2,z),(x+w*sign/2,y+h/2,z),(x-w*sign/2,y+h/2,z)]
    p.face(pts,slot,[(0,1),(1,1),(1,0),(0,0)],outward=(0,0,sign),signal=signal)

def disc(p,x,y,z,r,depth,slot,near,signal=0):
    n = 12 if near else 8
    def ring(radius,at):
        return [(x+radius*math.cos(i*math.tau/n),y+radius*math.sin(i*math.tau/n),at) for i in range(n)]
    a,b,c = ring(r,z),ring(r,z+depth*.66),ring(r*.82,z+depth)
    for i in range(n):
        j=(i+1)%n
        p.face([a[i],a[j],b[j],b[i]],slot,signal=signal)
        p.face([b[i],b[j],c[j],c[i]],slot,signal=signal)
    p.face(c,slot,signal=signal)

def cable(p, path, radius, slot, near):
    # Parallel rings make a round continuous lead even around a sweep in the service loom.
    points=[Vector(pt) for pt in path]
    count=6 if near else 4
    rings=[]
    for i,point in enumerate(points):
        direction=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
        across=direction.cross(Vector((0,0,1))).normalized()
        raised=direction.cross(across)
        rings.append([point+radius*(across*math.cos(t*math.tau/count)+raised*math.sin(t*math.tau/count)) for t in range(count)])
    for a,b in zip(rings,rings[1:]):
        for i in range(count):
            j=(i+1)%count
            p.face([a[i],a[j],b[j],b[i]],slot)

def fit_door(p,near):
    hx,hz=HINGE
    for h in (.48,1.15):
        p.turn(hx,hz,[(.014,h-.064,GOLD),(.020,h-.060,GOLD),(.020,h+.060,GOLD),(.014,h+.064,GOLD)],10 if near else 6)
    # Commissioning diagram, folded edge and stiffening ribs on the inside face of the original leaf.
    front(p,-.15,.99,.298,.59,.275,DIAGRAM,LEAF,True)
    for x in [-.538,.229]:
        p.box((x,.828,.294),(.017,.835,.018),BLUE,signal=LEAF)
    for j in range(5):
        p.box((-.157,.464+j*.042,.290),(.585,.018,.023),JOINT,signal=LEAF)
    for y in [.396,1.255]:
        p.box((-.15,y,.29),(.78,.016,.020),BLUE,signal=LEAF)

def rack(p,near):
    # Well returns, mounting rails and three real drawers, proud of a recessed backplane.
    p.box((-.151,.829,-.046),(.84,.902,.014),JOINT)
    for x in [-.565,.265]:
        p.box((x,.829,.127),(.018,.907,.354),BLUE)
        p.box((x,.829,.300),(.024,.907,.024),JOINT)
    for y in [.387,1.27]:
        p.box((-.15,y,.127),(.84,.023,.354),BLUE)
    for x in [-.523,.196]:
        p.box((x,.825,.085),(.025,.818,.081),GOLD)
    for index,(y,art) in enumerate([(1.108,CAMERA),(.864,LAMPS),(.624,DISPATCH)]):
        p.box((-.154,y,.128),(.691,.187,.156),JOINT)
        front(p,-.154,y,.207,.684,.177,art)
        if near:
            for x in [-.474,.165]:
                for yy in [y-.070,y+.070]: disc(p,x,yy,.208,.010,.007,GOLD,False)
        for k,x in enumerate([-.346,-.268]):
            disc(p,x,y-.039,.21,.028,.009,GOLD,near)
            disc(p,x,y-.039,.219,.021,.013,LENS,near,4+2*index+k)
        if index==1:
            for x in [-.044,.025,.094]:
                p.box((x,y,.225),(.051,.103,.041),BLUE)
                p.box((x,y+.009,.259),(.024,.047,.03),PEARL,signal=12)
        else:
            disc(p,.045,y,.21,.072,.018,GOLD,near)
            disc(p,.045,y,.228,.057,.047,JOINT,near,11+index)
            p.box((.045,y+.021,.276),(.013,.044,.005),PEARL,signal=11+index)
        for x in [-.365,-.26,.117]:
            p.turn(x,.178,[(.017,y-.124,PEARL),(.024,y-.117,PEARL),(.019,y-.108,PEARL),(.023,y-.101,PEARL),(.018,y-.093,PEARL)],8 if near else 6)
    for i in range(3):
        x=.214+i*.014
        cable(p,[(x,1.22,.110),(x+.011,1.20,.11),(x+.011,.49+i*.01,.11),(x-.012,.454+i*.012,.13),(-.34,.454+i*.012,.14),(-.365,.472+i*.012,.17),(-.365,.507,.178)],.006,LOOM,near)
    for x in [-.438,-.37]:
        p.turn(x,.187,[(.027,.393,PEARL),(.03,.407,PEARL),(.029,.424,JOINT),
            (.021,.428,GOLD),(.021,.501,LENS),(.016,.520,LENS),(.004,.527,LENS)],10 if near else 8,signal=10)
