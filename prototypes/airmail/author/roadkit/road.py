"""Compile a road section at native metre scale. The library and Harbour use this same assembler."""
import math
from collections import defaultdict

from shapely import constrained_delaunay_triangles, get_parts, orient_polygons, union_all
from shapely.geometry import box, LineString, MultiPolygon, Polygon
from mesh import *

DECK=-.15
def approach(a,b,t):return a+(b-a)*t
def clamp(a):return max(0.,min(1.,a))
def road_shape(roads,radius=4):
    bands=[]
    for r in roads:
        p=r["path"]; half=r["width"]*.5
        bands.append(LineString(p).buffer(half,cap_style='flat',join_style='round',quad_segs=8))
    merged=union_all(bands)
    return orient_polygons(merged.buffer(radius,quad_segs=8).buffer(-radius,quad_segs=8).simplify(.017,preserve_topology=True))
def polys(shape):
    return [p for p in get_parts(shape) if p.geom_type=='Polygon' and p.area>.0002]
def fill(parts,shape,kind,height=0,slot=PEARL,uv_fn=None):
    for poly in polys(shape):
        for tri in get_parts(constrained_delaunay_triangles(poly)):
            pts=list(tri.exterior.coords)[:3];x=sum(p[0] for p in pts)/3;z=sum(p[1] for p in pts)/3
            pts3=[(x,height,z) for x,z in pts]
            parts.get(kind,x,z).face(pts3,slot,[uv_fn(x,z) for x,z in pts] if uv_fn else None,(0,1,0))
def near(x,z,b):return b[0]<=x<=b[2] and b[1]<=z<=b[3]
def landing(c,sign):
    x,z=c["at"]
    return x+sign*c["span"]*.5,z
def ramp_height(x,z,crossings):
    h=0.
    for c in crossings:
        for s in [-1,1]:
            xx,zz=landing(c,s)
            along=abs(z-zz);back=(x-xx)*s
            if along>c['width']*.5+.48 or abs(back)>1.75:continue
            h=min(h,-.137*clamp(1.-max(0.,back)/1.65)*clamp((c['width']*.5+.48-along)/.48))
    return h

def kerb(out,ring,crossings,limits,open_ends):
    coords=list(ring.coords)[:-1]; n=len(coords)
    def normal(i):
        a,b=coords[i%n],coords[(i+1)%n];d=math.dist(a,b)
        return (-(b[1]-a[1])/d,(b[0]-a[0])/d)
    def offset(i):
        a,b=normal(i-1),normal(i)
        dot=max(.25,1+a[0]*b[0]+a[1]*b[1])
        return (a[0]+b[0])/dot,(a[1]+b[1])/dot
    # Transverse section, including the recessed face lens and its water channel.
    section=[(-.385,.001,PEARL),(-.338,.022,PEARL),(-.063,.022,PEARL),(-.031,.006,STEEL),
             (-.011,-.021,OPAL),(.007,-.063,BEZEL),(.012,-.082,PEARL),(.055,-.138,GUTTER),(.11,-.147,GUTTER),(.34,-.148,GUTTER)]
    cumulative=0.
    for i,a in enumerate(coords):
        b=coords[(i+1)%n];d=math.dist(a,b)
        if d<.006:continue
        if any(abs(a[axis]-v)<.025 and abs(b[axis]-v)<.025 for axis,v in open_ends):
            cumulative+=d;continue
        na,nb=offset(i),offset(i+1)
        # Small sections preserve the drop at each gate and the cadence of block joints.
        sections=max(1,math.ceil(d/1.15))
        old=None
        for k in range(sections+1):
            t=k/sections;x=approach(a[0],b[0],t);z=approach(a[1],b[1],t)
            nx=approach(na[0],nb[0],t);nz=approach(na[1],nb[1],t)
            h=ramp_height(x,z,crossings)
            row=[(x+nx*s,y+h*clamp((y-DECK)/.15),z+nz*s) for s,y,_ in section]
            if old is not None and near((x+old[0][0])*.5,(z+old[0][2])*.5,limits):
                part=out.get('Hardware',x,z)
                for j,(_,_,slot) in enumerate(section[:-1]):
                    if slot==OPAL and h<-.07:slot=GUTTER
                    u0=(cumulative+d*(k-1)/sections)/1.46;u1=(cumulative+d*t)/1.46
                    facing=(nx if j in [3,4,5,6] else 0.,.65,nz if j in [3,4,5,6] else 0.)
                    part.face([old[j],row[j],row[j+1],old[j+1]],slot,[(u0,0.04),(u1,.04),(u1,.94),(u0,.94)],facing)
            old=row
        cumulative+=d

def disc(part,x,y,z,r,slot,signal=0):
    # Two metal rims, a dark socket and a faceted glass optic.
    part.turn(x,z,[(r,y,BEZEL),(r,y+.012,STEEL),(r*.82,y+.022,STEEL),(r*.68,y+.019,slot),(r*.52,y+.035,slot),(0,y+.045,slot)],12,signal)

def signal_eye(part,x,z,phase,sign):
    # Vitreous enamel base, waist-high call button and a suspended optical head.
    part.turn(x,z,[(.34,0,BEZEL),(.34,.05,STEEL),(.31,.09,PEARL),(.285,.21,ENAMEL),(.22,.36,ENAMEL),(.135,1.10,PEARL),(.165,1.16,STEEL),(.152,1.30,ENAMEL),(.092,1.52,STEEL),(.12,1.59,STEEL),(0,1.59,STEEL)],18)
    part.turn(x,z,[(0,1.81,STEEL),(.18,1.84,ENAMEL),(.32,1.99,ENAMEL),(.36,2.13,PEARL),(.33,2.29,PEARL),(.22,2.43,STEEL),(0,2.50,STEEL)],22)
    # Double-faced eye has a real hood silhouette from both approaches.
    for d in [-1,1]:
        pts=[]
        for j in range(25):
            a=math.tau*j/24
            pts.append((x+.31*math.cos(a),2.15+.196*math.sin(a),z+d*.28))
        centre=(x,2.15,z+d*.345)
        for a,b in zip(pts,pts[1:]):
            part.face([a,b,centre],WARM,outward=(0,0,d),signal=phase+1)
        part.box((x,2.378,z+d*.28),(.62,.047,.195),ENAMEL)
    part.box((x+sign*.14,1.1,z),(.071,.18,.16),WARM)

def crossing(out,c,ground_cut):
    x,z=c['at'];w=c['width'];span=c['span'];phase=c['phase']
    part=out.get('Hardware',x,z)
    for sign in [-1,1]:
        xx,zz=landing(c,sign)
        zone=box(min(xx,xx+sign*1.68),z-w*.5-.49,max(xx,xx+sign*1.68),z+w*.5+.49)
        ground_cut.append(zone)
        for i in range(5):
            for j in range(10):
                s0=i*1.68/5;s1=(i+1)*1.68/5
                z0=z+(j/10-.5)*(w+.98);z1=z+((j+1)/10-.5)*(w+.98)
                q=[(xx+sign*s0,z0),(xx+sign*s1,z0),(xx+sign*s1,z1),(xx+sign*s0,z1)]
                slot=TACTILE if 1<=i<=2 and 1<=j<=8 else PEARL
                part.face([(a,ramp_height(a,b,[c])+.004,b) for a,b in q],slot,[(a/.45,b/.45) for a,b in q],(0,1,0))
        signal_eye(part,xx+sign*.88,z+sign*(w*.5+.88),phase,sign)
    count=int(span/.94)
    for row in [-1,1]:
        for j in range(count):
            u=(j+.5)/count
            disc(part,x+(u-.5)*span,DECK+.001,z+row*(w*.5-.07),.15,OPAL,phase+1)

def markings(out,roads,shape,crossings,limits,tram):
    nodes=defaultdict(list)
    for r in roads:
        for p in r['path']:nodes[tuple(p)].append(r['width'])
    for road in roads:
        for a,b in zip(road['path'],road['path'][1:]):
            length=math.dist(a,b);dx,dz=(b[0]-a[0])/length,(b[1]-a[1])/length
            count=int(length/6)
            for i in range(count):
                t=(length-(count-1)*6)*.5+i*6;x,z=a[0]+dx*t,a[1]+dz*t
                if not near(x,z,limits) or t<8 or length-t<8:continue
                if any(abs(z-c['at'][1])<c['width']*.5+2.1 and abs(x-c['at'][0])<c['span']*.5+2 for c in crossings):continue
                if tram and road['id']=='rocket-lane':z+=1.55
                if not shape.covers(LineString([(x-dx,z-dz),(x+dx,z+dz)])):continue
                out.get('Hardware',x,z).face([(x+dx*s-dz*side,DECK+.006,z+dz*s+dx*side) for s,side in [(-1,-.06),(-1,.06),(1,.06),(1,-.06)]],DASH,outward=(0,1,0))
            # A cast iron gully on the gutter, away from turns and tactile landings.
            for t in range(12,int(length-8),19):
                for side in [-1,1]:
                    lateral=(road['width']*.5-.38)*side
                    x=a[0]+dx*t-dz*lateral;z=a[1]+dz*t+dx*lateral
                    if not near(x,z,limits) or shape.boundary.distance(LineString([(x,z),(x+.01,z+.01)]))>.7:continue
                    if any(abs(z-c['at'][1])<3.4 and abs(x-c['at'][0])<c['span']*.5+1 for c in crossings):continue
                    q=[(x+dx*s-dz*e,DECK+.009,z+dz*s+dx*e) for s,e in [(-.54,-.15),(-.54,.15),(.54,.15),(.54,-.15)]]
                    out.get('Hardware',x,z).face(q,GRATE,[(.01,.01),(.01,.99),(.99,.99),(.99,.01)],(0,1,0))

def track(out,tram,quay):
    start,end=tram['x']; z=tram['z']
    pos=start
    while pos<end-.01:
        stop=min(pos+6.,end);length=stop-pos;x=(pos+stop)*.5
        part=out.get('Hardware',x,z)
        def strip(a,b,y,slot):
            part.face([(pos,y,z+a),(pos,y,z+b),(stop,y,z+b),(stop,y,z+a)],slot,
                      [(pos/2.2,a/2.2),(pos/2.2,b/2.2),(stop/2.2,b/2.2),(stop/2.2,a/2.2)],(0,1,0))
        strip(-1.47,1.47,DECK+.006,BED)
        for gauge in [-.7175,.7175]:
            strip(gauge-.085,gauge+.085,DECK+.010,BEZEL)
            strip(gauge-.037,gauge+.037,DECK+.017,STEEL)
        pos=stop
    # Bay curb plate and route sign visible from the tram queue.
    if quay:
        x,cz=quay
        part=out.get('Hardware',x,cz)
        for i in range(9):
            part.box((x-4+i,.017,cz-.56),(.94,.035,.51),TACTILE)
        px=x+4.62;pz=cz-.92
        part.turn(px,pz,[(.30,0,STEEL),(.3,.13,PEARL),(.20,.24,ENAMEL),(.13,2.9,ENAMEL),(.16,3.03,STEEL),(.12,3.68,STEEL),(0,3.69,STEEL)],16)
        part.box((px,2.72,pz),(1.89,1.02,.17),ENAMEL)
        part.badge([(px-.86,2.31,pz+.091),(px+.86,2.31,pz+.091),(px+.86,3.13,pz+.091),(px-.86,3.13,pz+.091)],SIGN)
        part.badge([(px+.86,2.31,pz-.091),(px-.86,2.31,pz-.091),(px-.86,3.13,pz-.091),(px+.86,3.13,pz-.091)],SIGN)
        part.turn(px,pz,[(0,3.65,STEEL),(.26,3.70,ENAMEL),(.27,3.78,OPAL),(.19,4.02,OPAL),(0,4.10,OPAL)],18)

def build(out,roads,crossings,limits,*,tram=None,quay=None,bay=None,paving=None,open_ends=()):
    shape=road_shape(roads)
    if bay:
        # The public getaway stays at its mission coordinate, in an actual recessed kerb bay.
        x,z=bay
        pocket=Polygon([(x-8,z+2.05),(x-5.2,z-1.09),(x+4.4,z-1.09),(x+7.7,z+2.05)])
        shape=orient_polygons(shape.union(pocket.buffer(.68,quad_segs=6).buffer(-.68,quad_segs=6)).simplify(.012))
    # Partition by position for culling while retaining shared UVs at the joins.
    bounds=shape.bounds; cell=out.chunk
    for x in range(math.floor(bounds[0]/cell),math.ceil(bounds[2]/cell)):
        for z in range(math.floor(bounds[1]/cell),math.ceil(bounds[3]/cell)):
            region=box(x*cell,z*cell,(x+1)*cell,(z+1)*cell)
            fill(out,shape.intersection(region),'Road',DECK)
    for poly in polys(shape):
        for ring in [poly.exterior,*poly.interiors]:kerb(out,ring,crossings,limits,open_ends)
    cuts=[]
    for c in crossings:crossing(out,c,cuts)
    if paving:
        grounds=box(*paving).difference(shape)
        if cuts:grounds=grounds.difference(union_all(cuts))
        xmin,zmin,xmax,zmax=paving
        fill(out,grounds,'Paving',0,uv_fn=lambda x,z:((x-xmin)/(xmax-xmin),(z-zmin)/(zmax-zmin)))
    if tram:track(out,tram,quay)
    markings(out,roads,shape,crossings,limits,tram)
    return shape
