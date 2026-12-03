"""Metre-scale glazing, formed sheet and fitted architectural artwork."""
from math import cos, hypot, sin, sqrt
from roadkit.mesh import unit
from palace_stock import GOLD, BRONZE, STONE, OPAL, uv
from metalwork import rim
from light_fittings import fitting

def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def mix(a,b,t): return tuple(x+(y-x)*t for x,y in zip(a,b))

def bar(p,a,b,width,depth,slot=GOLD,signal=0):
    """An eased rectangular extrusion with a stable cross section on upright and sloping bars."""
    axis=unit(tuple(y-x for x,y in zip(a,b)))
    side=unit(cross(axis,(0,1,0) if abs(axis[1])<.90 else (0,0,1)))
    up=unit(cross(side,axis))
    rings=[]
    for ctr in (a,b):
        rings.append([tuple(ctr[k]+side[k]*w*width/2+up[k]*d*depth/2 for k in range(3))
                      for w,d in [(-1,-1),(-1,1),(1,1),(1,-1)]])
    for i in range(4):
        n=(i+1)%4
        normal=unit(tuple(rings[0][i][k]+rings[0][n][k]-2*a[k] for k in range(3)))
        p.face([rings[0][i],rings[1][i],rings[1][n],rings[0][n]],slot,outward=normal,signal=signal)
    # Ends are embedded in the adjoining frame.

def course(size,centre,y,steps,angle=0,divisions=(1,1)):
    """Same order at every section; extra points divide long straight sides into buildable panes."""
    w,d,r=size
    corners=rim(w,d,r,steps)
    cs,sn=cos(angle),sin(angle)
    ring=[]
    for i,(x,z,_,_) in enumerate(corners):
        bx,bz,*_=corners[(i+1)%len(corners)]
        n=1
        if (i+1)%(steps+1)==0:
            n=divisions[0] if abs(x-bx)>abs(z-bz) else divisions[1]
        for j in range(n):
            u=x+(bx-x)*j/n;v=z+(bz-z)*j/n
            ring.append((centre[0]+u*cs-v*sn,y,centre[1]+u*sn+v*cs))
    return ring

def band(p,a,b,slot,signal=0):
    length=0.
    for i,start in enumerate(a):
        j=(i+1)%len(a);end=a[j]
        dx,dz=end[0]-start[0],end[2]-start[2];span=hypot(dx,dz)
        n=unit(cross(tuple(b[i][k]-start[k] for k in range(3)),(dx,0,dz)))
        h=sqrt(sum((b[i][k]-start[k])**2 for k in range(3)))
        coords=[(length,0),(length+span,0),(length+span,h),(length,h)]
        p.face([start,end,b[j],b[i]],slot,coords,n,signal=signal)
        length+=span

def top(p,points,slot,signal=0):
    # Triangulate from an interior point. Collinear coping vertices would make a triangle fan at a corner degenerate.
    centre=tuple(sum(v[i] for v in points)/len(points) for i in range(3))
    for a,b in zip(points,points[1:]+points[:1]):
        p.face([a,b,centre],slot,outward=(0,1,0),signal=signal)

class Elevation:
    """Local u increases to a viewer's right. v measures projection toward that viewer."""
    def __init__(self,x,z,nx,nz):
        self.x,self.z,self.nx,self.nz=x,z,nx,nz
        self.ux,self.uz=nz,-nx
        self.distant=False
    def at(self,u,y,v=0):
        return (self.x+self.ux*u+self.nx*v,y,self.z+self.uz*u+self.nz*v)
    def face(self,p,u,y,w,h,v,slot,signal=0,fitted=False):
        points=[self.at(u-w/2,y-h/2,v),self.at(u+w/2,y-h/2,v),
                self.at(u+w/2,y+h/2,v),self.at(u-w/2,y+h/2,v)]
        coords=[uv(slot,s,t) for s,t in [(0,1),(1,1),(1,0),(0,0)]] if fitted else None
        if signal in (5,8):coords=[(0,1),(1,1),(1,0),(0,0)]
        p.face(points,slot,coords,(self.nx,0,self.nz),signal)
    def box(self,p,u,y,v,w,h,d,slot,signal=0):
        from math import atan2
        if self.distant and (d<=.36 or (min(w,h)<.20 and d<1.45)):
            self.face(p,u,y,w,h,v+d/2,slot,signal)
            return
        p.box(self.at(u,y,v),(w,h,d),slot,angle=atan2(self.nx,self.nz),signal=signal)
    def board(self,p,u,y,v,w,h,art,near,lit=True):
        self.box(p,u,y,v,w+.15,h+.16,.13,BRONZE)
        if near:self.box(p,u,y,v+.065,w+.053,h+.056,.033,GOLD)
        self.face(p,u,y,w,h,v+.092,art,4 if lit else 0,True)
    def sconce(self,p,u,y,v,near):
        self.box(p,u,y,v+.035,.37,.82,.18,BRONZE)
        fitting(p,"wall" if near else "wallFar",self.at(u,y,v+.124),.15,(self.nx,self.nz))
        # Slots in the two returns of the escutcheon wash the stone past the solid end caps.
        for sign in (-1,1):
            level=y+sign*.413
            points=[self.at(u+dx,level,v+depth) for dx,depth in
                    [(-.144,.078),(.144,.078),(.144,.117),(-.144,.117)]]
            p.face(points,OPAL,outward=(0,sign,0),signal=2)
            if near: p.lamps.append(("upslot" if sign>0 else "downslot",self.at(u,level,v+.098),.12,(self.nx,self.nz)))
