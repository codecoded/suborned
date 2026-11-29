"""Build the Harbour planetarium as one opaque skyline mesh on its existing 188 m plot."""
import math
from pathlib import Path

from mesh import Part, PEARL, STEEL, ENAMEL, GLASS, WARM, ROSE, WALNUT, BED, unit, write_glb

site = Part("HarbourPlanetarium")
segments = 64
radius = 61.
vertical = 62.
equator = 108.


def around(angle, r, y):
    return (math.cos(angle)*r, y, math.sin(angle)*r)


def profile(rows, count=segments):
    # Continuous normals around each circumference. Retain hard edges between mouldings.
    for (r, y, finish), (s, h, _) in zip(rows, rows[1:]):
        for i in range(count):
            a, b = (math.tau*k/count for k in (i, i+1))
            pts = [around(a,r,y), around(b,r,y), around(b,s,h), around(a,s,h)]
            normals = [unit(around(side,h-y,r-s)) for side in (a,b,b,a)]
            uv = [(side*max(r,s),height) for side,height in ((a,y),(b,y),(b,h),(a,h))]
            if r == 0.: pts, normals, uv = pts[1:], normals[1:], uv[1:]
            if s == 0.: pts, normals, uv = pts[:3], normals[:3], uv[:3]
            site.face(pts, finish, uv, normals[0], normals=normals)


def globe(low, high):
    rows = math.ceil((high-low)/6.)
    for row in range(rows):
        lower, upper = [math.radians(low+(high-low)*j/rows) for j in (row,row+1)]
        for i in range(segments):
            a,b = (math.tau*k/segments for k in (i,i+1))
            angles = [(a,lower),(b,lower),(b,upper),(a,upper)]
            pts = [around(lon,radius*math.cos(lat),equator+vertical*math.sin(lat)) for lon,lat in angles]
            ns = [unit(around(lon,math.cos(lat)/radius,math.sin(lat)/vertical)) for lon,lat in angles]
            uv = [(lon/math.tau,lat*vertical) for lon,lat in angles]
            site.face(pts,WALNUT,uv,ns[0],normals=ns)


def buttress(angle):
    # Sculpted limestone feet extend through the upper garden and catch the globe at its haunch.
    levels = [(0,47,9.8,6.3),(4,46,9.1,5.8),(17,43,7.4,4.8),(35,38.5,5.9,4.1),
              (46,37,5.6,4.8),(55,37.4,6.6,6.1),(62,38.8,8.,7.3),
              (70,41.9,10.3,8.3),(79,46.3,12.8,8.9),(84,49.,14.8,8.3)]
    section=32
    def point(row, side):
        y,base,w,d=row
        flute=1.-.085*(.5+.5*math.cos(side*8.))
        d=base+math.cos(side)*d*flute
        t=math.sin(side)*w*flute
        return (math.cos(angle)*d-math.sin(angle)*t,y,math.sin(angle)*d+math.cos(angle)*t)
    for lo,hi in zip(levels,levels[1:]):
        for i in range(section):
            a,b = [math.tau*j/section for j in (i,i+1)]
            ns=[unit((math.cos(angle+k), .055, math.sin(angle+k))) for k in (a,b,b,a)]
            pts=[point(lo,a),point(lo,b),point(hi,b),point(hi,a)]
            site.face(pts,BED,outward=ns[0],signal=1,normals=ns)


def globe_radius(y):
    return radius*math.sqrt(1.-((y-equator)/vertical)**2)


# A stepped public podium with a darker arcade and planted viewing terrace.
profile([(51.,0.,PEARL),(51.,1.9,STEEL),(49.5,2.1,GLASS),(49.5,12.,PEARL),
         (51.,12.2,ENAMEL),(51.,13.6,PEARL),(49.,14.3,GLASS),(49.,24.,STEEL),
         (50.4,24.3,PEARL),(50.4,26.,ENAMEL),(47.,26.4,PEARL),(46.8,28.9,PEARL),
         (0.,28.9,PEARL)])
profile([(22.,27.,ENAMEL),(21.,32.,GLASS),(17.,41.,PEARL),(15.5,47.,PEARL),
         (19.4,53.,STEEL),(23.2,57.,PEARL)])
for i in range(6): buttress(math.tau*i/6.+math.pi/12.)

bottom,top=103.,119.
globe(-83.,math.degrees(math.asin((bottom-equator)/vertical)))
globe(math.degrees(math.asin((top-equator)/vertical)),86.)
base,head=globe_radius(bottom),globe_radius(top)
profile([(base,bottom-.5,STEEL),(base+2.25,bottom-.30,ROSE),(base+2.55,bottom+.25,ROSE),
         (base+2.55,bottom+1.07,WARM),(base+2.16,bottom+1.34,STEEL),(base-.55,bottom+1.34,GLASS),
         (base-.42,110.8,STEEL),(base-.12,111.04,PEARL),(base-.12,111.62,STEEL),
         (base-.53,111.83,GLASS),(head-.25,118.57,WARM),(head+.38,118.9,STEEL),
         (head+.16,119.43,PEARL),(head-.10,119.57,PEARL)])
# Meridian straps are narrow but physical; each emerges on both sides of the glazed belt.
for i in range(8):
    lon=math.tau*i/8.
    for start,end in [(-72.,-5.),(10.4,86.)]:
        for k in range(15):
            angles=[math.radians(start+(end-start)*j/15) for j in (k,k+1)]
            points=[]; normals=[]
            for row,sign in [(0,-1),(0,1),(1,1),(1,-1)]:
                lat=angles[row]
                side=lon+sign*.007
                points.append(around(side,(radius+.36)*math.cos(lat),equator+(vertical+.35)*math.sin(lat)))
                normals.append(unit(around(side,math.cos(lat),math.sin(lat))))
            site.face(points,WARM,outward=normals[0],normals=normals)
profile([(4.5,169.75,WARM),(4.35,170.8,STEEL),(3.12,171.35,WARM),(1.9,173.,STEEL),
         (.59,184.8,STEEL),(.44,186.3,WARM),(.94,186.7,WARM),(.88,187.5,WARM),
         (.21,188.0,WARM),(0.,188.1,WARM)],32)
path=Path(__file__).resolve().parents[2]/"game/records/planetarium.glb"
print(path.name,write_glb(path,[site]),"triangles")
