"""Continuous Streamline Moderne corners. Profiles share tangents through the straight returns."""
import math
from mesh import Part, PEARL, ENAMEL, STEEL, WARM, GLASS, BEZEL, ROSE, WALNUT, unit
from halls import display, window_ring

def perimeter(cx,cz,w,d,r,div):
    r=min(r,w*.49,d*.49)
    out=[]
    for sx,sz,angle in [(1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)]:
        for j in range(div+1):
            a=math.radians(angle+j*90/div)
            co,si=math.cos(a),math.sin(a)
            out.append((cx+sx*(w*.5-r)+r*co,cz+sz*(d*.5-r)+r*si,co,si))
    return out

def band(p,cx,cz,w,d,r,levels,cap=False,div=6):
    # (height, expansion from footprint, outgoing finish). Chamfers are real even at grazing angles.
    rings=[perimeter(cx,cz,w+2*e,d+2*e,r+e,div) for _,e,_ in levels]
    for j,((y,e,kind),(top,f,_)) in enumerate(zip(levels,levels[1:])):
        u=0.
        for k,a in enumerate(rings[j]):
            b=rings[j][(k+1)%len(rings[j])];c=rings[j+1][(k+1)%len(rings[j])];v=rings[j+1][k]
            end=u+math.hypot(a[0]-b[0],a[1]-b[1])
            def n(q):return unit((q[2]*(top-y),e-f,q[3]*(top-y)))
            ns=[n(vv) for vv in [a,b,c,v]]
            q=[(a[0],y,a[1]),(b[0],y,b[1]),(c[0],top,c[1]),(v[0],top,v[1])]
            p.face(q,kind,[(u,-y),(end,-y),(end,-top),(u,-top)],ns[0],14 if kind==GLASS else 0,ns)
            u=end
    if cap:
        y,_,kind=levels[-1]
        for i,a in enumerate(rings[-1]):
            b=rings[-1][i-1]
            p.face([(cx,y,cz),(a[0],y,a[1]),(b[0],y,b[1])],kind,outward=(0,1,0))

def cornice(p,x,z,w,d,r,y,accent):
    band(p,x,z,w,d,r,[(y,.02,BEZEL),(y+.06,.25,STEEL),(y+.12,.34,accent),
                       (y+.33,.34,STEEL),(y+.40,.25,PEARL),(y+.49,.02,PEARL)])

def block(port):
    p=Part("WindowBay" if port else "TerraceBay")
    w,d=30.,12.3
    r=3.15 if port else 4.15
    accent=ENAMEL if port else ROSE
    band(p,0,0,w,d,r,[(0,-.20,BEZEL),(.33,-.13,PEARL),(.57,-.16,GLASS),(3.30,-.16,WARM),
                    (3.42,.035,PEARL),(17.10,0,PEARL),(17.26,-.09,PEARL)],True)
    for side in [-1,1]:
        for i in range(-3,4):
            x=i*3.
            # Shop bays occupy the straight return. Glazing follows the corner beyond.
            if side==1:display(p,x,1.89,side*(d*.5-.08),2.77,2.27,3+(i+3)%4)
            p.box((x-1.48,1.85,side*(d*.5-.01)),(.12,2.88,.13),STEEL)
    cornice(p,0,0,w,d,r,3.39,accent)
    for i in range(4):
        y=4.43+i*3.12
        band(p,0,0,w,d,r,[(y,0,STEEL),(y+.065,.13,GLASS),(y+2.03,.13,STEEL),(y+2.1,.035,PEARL)])
        if port and i==3:
            band(p,0,0,w,d,r,[(y+.06,.14,PEARL),(y+1.94,.14,STEEL),(y+2.0,.10,PEARL)])
            for x in range(-9,10,3):window_ring(p,x,y+1.01,d*.5+.15,.54)
        else:
            for sign in [-1,1]:
                for x in range(-9,10,3):p.box((x,y+1.07,sign*(d*.5+.142)),(.078,1.97,.046),STEEL)
        if i in [0,2]:cornice(p,0,0,w,d,r,y-.49,ENAMEL)
    cornice(p,0,0,w,d,r,16.88,ENAMEL)
    # Set-back rooftop salon, a recessed crown and a wide, shadowed roof terrace.
    band(p,-2.,.35,18.4,8.6,3.,[(17.26,0,PEARL),(17.76,0,GLASS),(19.28,0,STEEL),
        (19.39,.20,accent),(19.58,.16,PEARL),(19.66,-.06,PEARL)],True)
    return p
