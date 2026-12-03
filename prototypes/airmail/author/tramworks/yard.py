"""Deliveries leave marks, parcels, and windblown litter beside the works."""
import math
import random
from stock import LAYOUT

def parcel(p,x,y,z,w,h,d,label=True):
    p.box((x,y+h/2,z),(w,h,d),'kraft')
    p.box((x+w*.10,y+h+.002,z),(.055,.004,d*.98),'kraft')
    p.box((x+w*.10,y+h/2,z+d/2+.002),(.055,h,.004),'kraft')
    if label:p.front(x-w*.4,y+h*.29,x-w*.12,y+h*.72,z+d/2+.005,'ticket',True)

def wheel(p,x,y,z,r,side):
    p.pipe((x,y,z-.048),(x,y,z+.048),r,'dark',16,True)
    zz=z+side*.052
    p.pipe((x,y,zz),(x,y,zz+side*.017),r*.76,'metal',16,True)
    p.pipe((x,y,zz+side*.018),(x,y,zz+side*.031),r*.56,'blue',14,True)
    p.pipe((x,y,zz+side*.033),(x,y,zz+side*.077),r*.20,'metal',10,True)

def cart(p):
    x,z,w,d=LAYOUT['cart']
    p.box((x,.45,z),(w,.10,d),'blue')
    p.box((x,.52,z),(w-.065,.048,d-.065),'kraft')
    for side in (-1,1):
        zz=z+side*(d/2-.047)
        wheel(p,x-w*.31,.275,zz,.275,side)
        wheel(p,x+w*.34,.18,zz,.18,side)
        p.box((x+w*.34,.315,zz),(.078,.21,.07),'metal')
        p.pipe((x-w*.47,.46,zz),(x-w*.49,1.15,zz),.031,'metal')
        p.pipe((x-w*.49,1.15,zz),(x-w*.42,1.23,zz),.032,'metal')
        p.pipe((x-w*.46,.73,zz),(x+w*.47,.73,zz),.021,'metal')
        p.pipe((x+w*.47,.46,zz),(x+w*.47,.74,zz),.026,'blue')
    p.pipe((x-w*.42,1.23,z-d*.45),(x-w*.42,1.23,z+d*.45),.038,'dark',10,True)
    parcel(p,x-.26,.544,z,.83,.49,.58)
    parcel(p,x+.46,.544,z+.01,.46,.32,.54)
    parcel(p,x-.23,1.034,z-.055,.51,.25,.41)
    # An unfolded carton beside the plinth; a torn flap is part of its silhouette.
    bx,bz,bw,bd=LAYOUT['empties']
    parcel(p,bx+.24,.012,bz-.075,.54,.40,.55)
    x=bx-.25;z=bz+.08;w=.57;d=.42;h=.27;y=.013
    for side in (-1,1):
        p.box((x+side*w/2,y+h/2,z),(.015,h,d),'kraft')
        p.box((x,y+h/2,z+side*d/2),(w,h,.014),'kraft')
        p.face([(x-w/2,y+h,z+side*d/2),(x+w/2,y+h,z+side*d/2),
                (x+w*.45,y+h-.06,z+side*(d/2+.14)),(x-w*.44,y+h+.03,z+side*(d/2+.14))],'kraft',
               outward=(0,1,0))
    p.box((x,y+.012,z),(w,.024,d),'dark')
    p.face([(x-w/2,y+h,z-d/2),(x-w/2,y+h,z+d/2),(x-w*.71,y+h+.12,z+d*.43),
            (x-w*.72,y+h+.10,z-d*.43)],'kraft',outward=(0,1,0))

def litter(p):
    rng=random.Random(363)
    for cx,cz,count in [(-10.5,.46,8),(-3.82,1.44,9),(2.82,.47,6),(9.1,.59,9),(-6.8,1.80,3),(5.7,2.94,3)]:
        for i in range(count):
            x=cx+rng.uniform(-.65,.62);z=max(.27,cz+rng.uniform(-.31,.29))
            a=rng.uniform(-2.5,2.5);w=rng.uniform(.075,.23);d=w*rng.uniform(.68,1.43)
            # The wind folds the ridge, not all four outside corners.
            curl=rng.uniform(.014,.072);lift=.019+rng.random()*.012
            def point(u,v,h):
                return (x+math.cos(a)*u-math.sin(a)*v,lift+h,z+math.sin(a)*u+math.cos(a)*v)
            bl=point(-w/2,-d/2,0);fl=point(-w/2,d/2,.002)
            bm=point(w*.08,-d/2,curl);fm=point(-w*.02,d/2,curl*.41)
            br=point(w/2,-d*.43,.006);fr=point(w*.46,d/2,.001)
            mat=['ticket','notices','kraft','ticket','dark'][i%5]
            for pts,lo,hi in [([bl,fl,fm,bm],0.,.5),([bm,fm,fr,br],.5,1.)]:
                p.face(pts,mat,[(lo,0),(lo,1),(hi,1),(hi,0)],outward=(0,1,0))

    # A few broad sheets survive the squad camera. Keep the bulk of the waste near a catch point.
    for x,z,angle in [(-10.05,.78,.31),(-9.61,1.21,-.17),(-4.36,1.68,.87),
                      (-3.95,2.04,-.43),(-2.84,2.15,-.31),(-2.24,1.97,.2),(-.92,2.82,-.55), (2.78,1.16,.68),(5.64,3.34,-.83),
                      (6.25,3.91,.33),(8.82,.85,.36)]:
        co,si=math.cos(angle),math.sin(angle)
        def corner(u,v,y):return (x+co*u-si*v,y,z+si*u+co*v)
        ridge=rng.uniform(.027,.064)
        for j,(u,v) in enumerate([(-.23,-.067),(-.067,.20)]):
            l=.014 if not j else ridge;r=ridge if not j else .022
            p.face([corner(u,-.15,l),corner(u,.15,l+.012),corner(v,.14,r),corner(v,-.16,r+.012)],
                   'news',[(j*.5,0),(j*.5,1),((j+1)*.5,1),((j+1)*.5,0)],outward=(0,1,0))
    for x,z in [(-4.47,1.52),(-10.32,.68),(8.57,.62)]:
        # Rolled waxed-paper rims with a dark, visibly open mouth.
        p.turn(x,z,[(0.,.015,'kraft'),(.038,.015,'kraft'),(.062,.118,'ticket'),(.062,.13,'kraft'),
                    (.053,.13,'dark'),(.041,.075,'dark'),(0.,.075,'dark')],9)

def waste_drum(p):
    x,z,w,d=LAYOUT['bin'];r=w/2
    # Rolled steel salvage drum with a recessed dark mouth and waxed broadsheets caught in the rim.
    p.turn(x,z,[(0.,.012,'dark'),(r-.04,.012,'metal'),(r,.055,'blue'),(r-.018,.18,'blue'),
                (r+.006,.21,'metal'),(r+.006,.235,'blue'),(r-.016,.25,'blue'),(r-.016,.60,'blue'),
                (r+.008,.624,'metal'),(r+.008,.652,'blue'),(r-.01,.672,'blue'),
                (r-.01,.84,'metal'),(r+.008,.865,'metal'),(r-.030,.881,'dark'),
                (r-.048,.71,'dark'),(0.,.71,'dark')],12)
    for i in range(2):
        a=x-.18+.15*i
        p.face([(a,.74,z-.06),(a+.18,.78,z-.10),(a+.16,.93,z+.10),(a-.032,.89,z+.12)],
               'news',[(0,1),(1,1),(1,0),(0,0)],outward=(0,1,0))
    p.face([(x-.19,.87,z+.11),(x+.02,.93,z+.10),(x+.09,.82,z+.34),(x-.16,.76,z+.34)],
           'ticket',[(0,0),(1,0),(1,1),(0,1)],outward=(0,.8,.45))

def gully(p):
    for x in LAYOUT['pipes']:
        p.box((x,.023,1.04),(.35,.020,.55),'dark')
        for side in (-1,1):p.box((x+side*.169,.035,1.04),(.017,.014,.56),'metal')
        for j in range(7):p.box((x,.037,.80+j*.08),(.32,.015,.032),'metal')
