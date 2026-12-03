"""Build the Rocket Lane receiving frontage, its service apron and parked freight in one opaque surface."""
from stock import APRON,LAYOUT
from forms import Works
from yard import cart,gully,litter,waste_drum

FRONT=.18
SHUTTER=(-2.,2.70,3.63)
STAFF=(4.16,6.36,2.85)
CLERESTORIES=[(-12.1,-7.05),(-6.85,-1.85),(-1.65,3.55),(3.75,8.75),(8.95,12.12)]

def facade(p):
    openings=[(a,.075,b,h) for a,b,h in [SHUTTER,STAFF]]+[(a,5.68,b,7.63) for a,b in CLERESTORIES]
    # Partition only where a bay opens. Reveals and their recessed stock replace the missing front faces.
    ys=sorted({.025,8.,*(y for _,y,_,_ in openings),*(h for _,_,_,h in openings)})
    for bottom,top in zip(ys,ys[1:]):
        gaps=sorted((a,b) for a,y,b,h in openings if y<(bottom+top)/2<h)
        left=-12.8
        for a,b in gaps+[(12.8,12.8)]:
            if a>left:p.front(left,bottom,a,top,FRONT,'wall')
            left=b
    for side in (-1,1):
        x=12.8*side
        p.face([(x,.025,-.14),(x,.025,FRONT),(x,8.,FRONT),(x,8.,-.14)],'wall',
               [(1 if side>0 else 0,1),(.982 if side>0 else .018,1),(.982 if side>0 else .018,0),(1 if side>0 else 0,0)],(side,0,0))
    for a,b in [(-12.8,SHUTTER[0]),(SHUTTER[1],STAFF[0]),(STAFF[1],12.8)]:
        p.box(((a+b)/2,.09,FRONT+.028),(b-a,.13,.060),'dark')
    for bay,(a,b) in enumerate(CLERESTORIES):
        for pane in range(4):
            left=a+(b-a)*pane/4.;right=a+(b-a)*(pane+1)/4.
            interior=1 if (bay,pane) in [(0,1),(0,2),(1,2),(1,3),(2,0),(2,1),(3,3),(4,0)] else 0
            p.face([(left,5.68,.08),(right,5.68,.08),(right,7.63,.08),(left,7.63,.08)],'glass',
                   [(0,1),(1,1),(1,0),(0,0)],(0,0,1),signal=interior)
        for x in [a,b,(a+b)/2]:p.box((x,6.655,.173),(.085,2.,.14),'dark')
        for y in [5.70,6.46,7.60]:p.box(((a+b)/2,y,.174),(b-a,.072,.15),'metal')
        for i in (1,3):p.box((a+(b-a)*i/4.,6.65,.143),(.040,1.88,.08),'metal')
    for x in LAYOUT['pipes']:
        p.pipe((x,.26,.31),(x,7.89,.31),.082,'metal',12)
        p.pipe((x,.26,.31),(x,.16,.47),.082,'metal',12,True)
        for y in [.42,2.26,4.35,6.76]:
            p.box((x,y,.225),(.26,.078,.12),'dark')
            p.pipe((x,y-.045,.31),(x,y+.045,.31),.100,'metal',12,True)

def apron(p):
    # The repair follows the slab joints. Its lip is flush and staggers by bay.
    for (a,depth),(b,_) in zip(APRON,APRON[1:]):
        p.face([(a,.012,-.02),(a,.012,depth),(b,.012,depth),(b,.012,-.02)],'apron',outward=(0,1,0))

def lamp(p,x,y,z):
    # Cast bracket, scalloped lid and a warm stepped opal, seen from underneath the skywalk.
    p.box((x,y+.09,z+.018),(.21,.28,.085),'dark')
    p.pipe((x,y+.14,z+.05),(x,y+.14,z+.43),.037,'metal',10,True)
    p.pipe((x,y+.14,z+.40),(x,y+.04,z+.40),.046,'metal',10)
    p.turn(x,z+.40,[(0.,y-.225,'dark'),(.088,y-.225,'opal'),(.186,y-.16,'opal'),
                    (.193,y-.137,'metal'),(.200,y-.125,'opal'),(.222,y-.08,'opal'),(.232,y-.045,'dark'),(.244,y-.02,'metal'),
                    (.210,y+.015,'metal'),(.12,y+.04,'metal'),(0.,y+.04,'metal')],18)

def freight(p):
    a,b,top=SHUTTER;c=(a+b)/2
    p.front(a,.075,b,top,.070,'dark')
    # Each concave lath catches its own narrow highlight, even with the floor in shade.
    n=28;step=(top-.105)/n
    for j in range(n):
        y=.10+j*step
        for low,high,za,zb,mat in [(0,.21,.084,.128,'red'),(.21,.84,.128,.123,'red'),(.84,1.,.123,.085,'dark')]:
            pts=[(a+.052,y+step*low,za),(b-.052,y+step*low,za),(b-.052,y+step*high,zb),(a+.052,y+step*high,zb)]
            # Carry the scraped paint across successive laths and keep the exposed lower rail darker.
            tex=[((x-a)/(b-a),1.-(yy-.10)/(top-.10)) for x,yy,z in pts]
            p.face(pts,mat,tex,(0,0,1))
    for x in [a-.034,b+.034]:
        p.box((x,top*.5,.195),(.13,top,.20),'metal')
        p.box((x,1.06,.306),(.083,1.85,.065),'blue')
    p.box((c,.10,.128),(b-a,.115,.13),'metal')
    p.cowl(c,top-.05,.12,b-a+.40,.37,.49,'metal')
    lamp(p,b-.58,top-.14,.23)
    a,b,top=STAFF;c=(a+b)/2
    p.front(a,.075,b,top,.063,'dark')
    for i in range(2):
        mid=a+(i+.5)*(b-a)/2
        p.box((mid,top/2,.096),((b-a)/2-.049,top-.10,.10),'blue')
        p.front(mid-.32,1.53,mid+.32,2.52,.151,'glass')
        for x in [mid-.34,mid+.34]:p.box((x,2.025,.166),(.041,1.06,.033),'metal')
        for yy in [1.50,2.54]:p.box((mid,yy,.166),(.71,.041,.033),'metal')
        p.box((mid,.27,.156),(.93,.29,.028),'metal')
        for yy in [1.01,1.29]:
            p.disc(c+(-.17 if i==0 else .17),yy,.159,.056,'metal',12)
        handle=c+(-.17 if i==0 else .17)
        for y in [1.,1.30]:p.pipe((handle,y,.15),(handle,y,.246),.027,'metal',8)
        p.pipe((handle,1.,.246),(handle,1.30,.246),.037,'metal',12,True)
    p.cowl(c,top+.06,.15,b-a+.34,.38,.46,'metal')
    lamp(p,b-.16,top-.005,.28)
    p.box((7.05,1.78,.218),(.83,.39,.059),'metal')
    p.front(6.66,1.61,7.44,1.95,.250,'plate',True)

def insignia(p):
    cx=1.15;y=4.23
    p.sign_band(cx,y-.07,.10,10.7,.54,.10,'metal')
    p.sign_band(cx,y,.12,10.57,.52,1.09,'oxide')
    p.sign_band(cx,y+1.055,.11,10.70,.54,.075,'metal')
    p.front(cx-4.57,y+.054,cx+4.57,y+1.003,.646,'sign',True)
    p.box((-8.35,1.82,.227),(2.03,.95,.075),'dark')
    p.front(-9.34,1.37,-7.36,2.27,.267,'bay',True)
    # Four mechanical dials in a single enamel casting. Tubes go into the machine room.
    p.box((-8.32,3.09,.258),(2.01,1.37,.16),'blue')
    for dx,dy,rad in [(-.48,.18,.38),(.46,.18,.37),(-.40,-.38,.165),(.36,-.38,.165)]:
        x=-8.32+dx;y=3.12+dy
        p.pipe((x,y,.32),(x,y,.405),rad,'dark',20,True)
        p.pipe((x,y,.401),(x,y,.431),rad*.94,'metal',20,True)
        p.disc(x,y,.433,rad*.85,'dial',20)
    for x in [-9.12,-8.91]:
        p.pipe((x,3.67,.29),(x,5.36,.29),.038,'metal',8)
        p.pipe((x,5.36,.29),(x,5.55,.10),.038,'metal',8)
    for x,y,w,h in [(-4.76,2.24,1.28,1.6),(9.97,1.87,1.51,1.44)]:
        p.box((x,y,.205),(w+.06,h+.06,.056),'dark')
        p.front(x-w/2,y-h/2,x+w/2,y+h/2,.239,'notices',True)
        if x>0:
            p.face([(x-.64,y-.53,.242),(x+.10,y-.58,.242),(x+.15,y+.34,.253),(x-.57,y+.39,.241)],
                   'news',[(0,1),(1,1),(1,0),(0,0)],(0,0,1))
    # Final bay ventilates the shop, protected by rolled angled louvres.
    x=10.51
    p.front(x-.92,3.23,x+.92,4.24,.20,'dark')
    for i in range(8):
        y=3.26+i*.121
        p.face([(x-.9,y,.293),(x+.9,y,.293),(x+.9,y+.081,.211),(x-.9,y+.081,.211)],'metal',outward=(0,.6,.8))

def model():
    mesh=Works('TramworksReceiving')
    facade(mesh);apron(mesh);freight(mesh);insignia(mesh);cart(mesh);waste_drum(mesh);gully(mesh);litter(mesh)
    return mesh
