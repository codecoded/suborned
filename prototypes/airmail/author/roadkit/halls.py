"""Sheltered public counters; open doorways and freestanding canopies share the collision plan."""
import math
from mesh import Part, PEARL, STEEL, ENAMEL, OPAL, GLASS, WARM, WALNUT, BEZEL, ROSE

def display(p,x,y,z,w,h,room):
    p.badge([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],WALNUT,room)

def dome(p,x,y,z,w,d):
    # Glazed roof lantern with standing seams over each springing.
    n=14
    def point(a,dx):return (x+dx,y+math.sin(a)*d*.38,z+math.cos(a)*d*.50)
    for i in range(n):
        a=i*math.pi/n;b=(i+1)*math.pi/n
        p.face([point(a,-w*.5),point(a,w*.5),point(b,w*.5),point(b,-w*.5)],GLASS,outward=(0,math.sin((a+b)/2),math.cos((a+b)/2)))
        if i%3==0:p.face([point(a,-w*.5),point(a,w*.5),point(a+.028,w*.5),point(a+.028,-w*.5)],STEEL,outward=(0,1,0))
    for side in [-1,1]:
        for i in range(n):
            p.face([(x+side*w*.5,y,z),point(i*math.pi/n,side*w*.5),point((i+1)*math.pi/n,side*w*.5)],ENAMEL,outward=(side,0,0))

def public_halls(cfg):
    parts=[]
    for i,hall in enumerate(cfg['halls']):
        x,z,w,d=hall['rect'];y=hall['height'];cx=x+w/2;cz=z+d/2;accent=[ENAMEL,ROSE][i]
        floor=Part("Counter_"+hall['name']); roof=Part("Canopy_"+hall['name'])
        floor.box((cx,.023,cz),(w,.046,d),PEARL)
        # Public floor from both ends; timber counter, display and staff space against the rear wall.
        floor.box((cx,1.63,z+.12),(w,3.26,.24),accent)
        display(floor,cx,1.91,z+.251,w-.48,2.55,3 if i==0 else 8)
        floor.box((cx,.55,z+.88),(w-.8,1.1,.63),WALNUT)
        floor.box((cx,1.13,z+.9),(w-.57,.10,.78),STEEL)
        for k in [-.29,.29]:
            floor.box((cx+w*k,1.23,z+.93),(.41,.075,.35),ROSE)
        for s in [-1,1]:
            px=cx+s*(w*.5-.21)
            floor.turn(px,z+d-.24,[(.24,0,BEZEL),(.23,.17,ENAMEL),(.15,.39,STEEL),(.13,y-.26,STEEL),(.27,y-.14,PEARL),(0,y-.10,PEARL)],12)
        # Elliptical streamline canopy ends, exposed underside, fascia and a narrow reflected soffit.
        for axis_y,height,slot in [(y-.14,.13,STEEL),(y+.01,.23,accent),(y+.18,.12,PEARL)]:
            points=[]
            for j in range(37):
                a=j*math.tau/36
                xx=(w*.5+.39)*abs(math.cos(a))**.54*(1 if math.cos(a)>=0 else -1)
                zz=(d*.5+.42)*abs(math.sin(a))**.64*(1 if math.sin(a)>=0 else -1)
                points.append((cx+xx,cz+zz))
            for a,b in zip(points,points[1:]):
                for sign in [-1,1]:
                    top=axis_y+sign*height*.5
                    roof.face([(cx,top,cz),(a[0],top,a[1]),(b[0],top,b[1])],slot,outward=(0,sign,0))
                roof.face([(a[0],axis_y-height*.5,a[1]),(b[0],axis_y-height*.5,b[1]),(b[0],axis_y+height*.5,b[1]),(a[0],axis_y+height*.5,a[1])],slot,outward=(a[0]-cx,0,a[1]-cz))
        roof.box((cx,y-.222,z+d-.43),(w-1.1,.035,.28),WARM)
        dome(roof,cx,y+.25,cz,w*.67,d*.53)
        parts.extend([floor,roof])
    return parts

def window_ring(p,x,y,z,r):
    for j in range(24):
        def pt(k,rad,front):
            a=k*math.tau/24
            return (x+math.cos(a)*rad,y+math.sin(a)*rad,z+front)
        p.face([pt(j,r,.0),pt(j+1,r,.0),pt(j+1,r*.85,.11),pt(j,r*.85,.11)],STEEL,outward=(0,0,1))
        p.face([(x,y,z+.06),pt(j,r*.86,.06),pt(j+1,r*.86,.06)],GLASS,outward=(0,0,1))

def street_wall(port):
    p=Part("WindowBay" if port else "TerraceBay")
    h=32.7
    p.box((0,h*.5,-3.92),(5.995,h,7.84),PEARL)
    p.box((0,1.73,.045),(5.67,3.06,.12),GLASS)
    display(p,0,1.68,.122,4.89,2.30,5 if port else 3)
    p.box((0,.41,.15),(5.56,.57,.20),ENAMEL)
    for x in [-2.8,2.8]:
        p.box((x,1.72,.19),(.27,3.42,.39),STEEL)
        p.box((x,h*.5+.10,-7.85),(.18,h,.10),ENAMEL)
    p.box((0,3.52,.26),(5.99,.3,.92),ENAMEL)
    p.box((0,3.74,.28),(6.,.12,1.02),STEEL)
    for i in range(8):
        y=5.39+3.23*i
        p.box((0,y,-3.92),(6.012,1.93,7.91),GLASS)
        for x in [-2.56,0,2.56]:p.box((x,y,.086),(.108,2.1,.17),PEARL)
        p.box((0,y-.97,-3.87),(6.025,.23,8.26),ENAMEL)
        p.box((0,y-.79,-3.84),(6.02,.08,8.35),STEEL)
        if port and i%3==1:
            p.box((0,y,.13),(5.64,2.10,.22),PEARL)
            for x in [-1.35,1.35]:window_ring(p,x,y,.26,.77)
        elif not port and i%2==0:
            p.box((0,y-.89,.47),(5.55,.16,1.15),PEARL)
            p.box((0,y-.46,.99),(5.43,.12,.12),ENAMEL)
            for x in [-2.61,-.85,.85,2.61]:p.box((x,y-.65,.99),(.085,.52,.09),STEEL)
    for y,dep,ht,slot in [(31.0,8.12,.29,ENAMEL),(32.1,8.40,.27,PEARL),(32.37,8.27,.075,STEEL),(32.83,7.65,.42,ENAMEL)]:
        p.box((0,y,-3.85),(6.,ht,dep),slot)
    dome(p,0,33.08,-3.78,3.75,3.45)
    return p

def shelter(at):
    x,z=at;p=Part("Shelter_frame");roof=Part("Canopy_boarding")
    for sign in [-1,1]:
        px=x+sign*3.69
        for dz in [-.75,.71]:
            p.turn(px,z+dz,[(.255,0,BEZEL),(.26,.12,STEEL),(.20,.23,ENAMEL),(.1,.51,PEARL),(.085,2.75,STEEL),(.19,2.9,ENAMEL),(0,2.91,STEEL)],14)
    # The rear windbreak leaves both ends open to boarding passengers.
    for i in range(3):
        px=x+(i-1)*2.35
        p.box((px,1.41,z-.79),(2.22,1.82,.064),GLASS)
        for yy in [.45,2.37]:p.box((px,yy,z-.79),(2.28,.067,.098),STEEL)
    for sx in [-1,1]:p.box((x+sx*2.45,.23,z-.13),(.21,.46,.45),ENAMEL)
    for k in range(3): p.box((x,.48,z-.35+k*.16),(5.9,.095,.13),WALNUT)
    for sign in [-1,1]:
        roof.box((x,2.85,z+sign*.94),(8.95,.28,.19),ENAMEL)
        roof.box((x,2.99,z+sign*.94),(9.12,.065,.22),STEEL)
        roof.box((x,2.68,z+sign*.92),(8.64,.041,.11),OPAL)
    dome(roof,x,2.97,z,9.10,1.96)
    return [p,roof]

def east_overpass():
    # The coast transfer joins the opposite Rocket Lane frontages beyond the playable square.
    # Leave a clear 7 m loading gauge and keep both pier feet behind the kerbs.
    p=Part("East_Transfer");x=38.5
    for z in [4.1,20.15]:
        p.turn(x,z,[(.78,0,BEZEL),(.85,.25,PEARL),(.50,1.1,ENAMEL),(.38,6.8,PEARL),(.84,7.47,STEEL),(0,7.48,STEEL)],16)
    for xoff in [-1.48,1.48]:
        for i in range(23):
            a=(i/23-.5)*math.pi;b=((i+1)/23-.5)*math.pi
            z1=12+14.5*math.sin(a);z2=12+14.5*math.sin(b)
            y1=7.2+2.15*math.cos(a);y2=7.2+2.15*math.cos(b)
            p.face([(x+xoff,y1,z1),(x+xoff,y2,z2),(x+xoff,y2+.66,z2),(x+xoff,y1+.66,z1)],ENAMEL,outward=(xoff,0,0))
            p.face([(x+xoff,y1+.70,z1),(x+xoff,y2+.70,z2),(x+xoff,y2+.82,z2),(x+xoff,y1+.82,z1)],STEEL,outward=(xoff,0,0))
            if xoff<0:
                p.face([(x-1.48,y1,z1),(x+1.48,y1,z1),(x+1.48,y2,z2),(x-1.48,y2,z2)],PEARL,outward=(0,-1,0))
                p.face([(x-1.48,y1+.83,z1),(x+1.48,y1+.83,z1),(x+1.48,y2+.83,z2),(x-1.48,y2+.83,z2)],PEARL,outward=(0,1,0))
            if 1<i<22:p.box((x+xoff,y1+1.38,z1),(.10,1.08,.10),STEEL)
            p.face([(x+xoff,y1+1.85,z1),(x+xoff,y2+1.85,z2),(x+xoff,y2+1.98,z2),(x+xoff,y1+1.98,z1)],ENAMEL,outward=(xoff,0,0))
    for z in [-2.5,26.5]:
        p.box((x,4.77,z),(5.52,9.54,4.25),PEARL)
        p.box((x,7.42,z),(5.64,2.12,4.37),GLASS)
        p.box((x,9.66,z),(5.78,.29,4.54),ENAMEL)
        dome(p,x,9.82,z,4.75,3.55)
    return p
