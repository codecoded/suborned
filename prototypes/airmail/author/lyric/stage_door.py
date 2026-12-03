"""Bookmatched stage doors, fluted lights and cast pull hardware in the existing rehearsal-wing batches."""
from math import cos, hypot, sin, tau
from roadkit.mesh import unit
from metalwork import rim
from palace_stock import BRONZE, GOLD, PLASTER, RUBY, TIMBER, uv
from joinery_stock import BAKELITE, INTARSIA, KICK, PULL

LEAF = .655
SOCKET_DEPTH = 1.095
SOCKETS = (-1.29,-.66,0,.66,1.29)

def rectangle(left, bottom, right, top):
    return [(left,bottom),(right,bottom),(right,top),(left,top)]

def outline_scale(points, sx, sy, centre=None):
    if centre is None:
        xs,ys=zip(*points)
        centre=((min(xs)+max(xs))*.5,(min(ys)+max(ys))*.5)
    return [(centre[0]+(x-centre[0])*sx,centre[1]+(y-centre[1])*sy) for x,y in points]

class Leaf:
    def __init__(self, part, face, side):
        self.part,self.face,self.side=part,face,side

    def at(self, u, y, depth):
        return self.face.at(u*self.side,y,depth)

    def normal(self, u, y, depth):
        f=self.face
        return unit((self.side*u*f.ux+depth*f.nx,y,self.side*u*f.uz+depth*f.nz))

    def patch(self, points, depth, slot, grain=None, signal=0, target=None):
        """Map planar stock in joinery coordinates independently of the building's rotation."""
        if grain is not None:
            coords=[grain(x,y) for x,y in points]
        elif slot>=16:
            xs,ys=zip(*points)
            w,h=max(xs)-min(xs),max(ys)-min(ys)
            coords=[uv(slot,(x-min(xs))/w,(max(ys)-y)/h) for x,y in points]
        else:
            coords=[(x,-y) for x,y in points]
        (target or self.part).face([self.at(x,y,depth) for x,y in points],slot,coords,self.normal(0,0,1),signal)

    def moulding(self, outer, front, inner, back, slot, optical=False):
        """One ring can form either a proud rolled edge or a reveal receding into the leaf."""
        for a,b,c,d in zip(outer,outer[1:]+outer[:1],inner[1:]+inner[:1],inner):
            positions=[self.at(*xy,z) for xy,z in ((a,front),(b,front),(c,back),(d,back))]
            coords=[uv(slot,s,t) for s,t in ((.08,.86),(.89,.86),(.89,.16),(.08,.16))] if slot>=16 else None
            # Most of this ring faces out. The narrow return catches a grazing highlight from the side.
            self.part.face(positions,slot,coords,self.normal(0,0,1),signal=1 if optical else 0)

def veneer(x, y):
    return (.135+x*.74+(1.55-y)*.073,.978-y*.296)

def door_light(leaf, glass, near):
    # From the meeting stile to the hinge, step down twice at the upper outer corner.
    left,right,base=.178,.823,1.73
    skyline=[(left,2.92),(.54,2.92),(.558,2.89),(.565,2.842),(.638,2.842),
             (.690,2.817),(.710,2.775),(.714,2.726),(.767,2.718),(.805,2.684),(right,2.635)]
    if not near:
        skyline=[(left,2.92),(.61,2.92),(right,2.65)]
    for (x,y),(xx,yy) in zip(skyline,skyline[1:]):
        leaf.patch([(x,y),(xx,yy),(xx,3.075),(x,3.075)],LEAF,TIMBER,veneer,11)
    leaf.patch(rectangle(.018,.041,.979,base),LEAF,TIMBER,veneer,11)
    for r in (rectangle(.018,base,left,3.075),rectangle(right,base,.979,3.075)):
        leaf.patch(r,LEAF,TIMBER,veneer,11)
    outline=[(left,base),(right,base)]+skyline[::-1]
    bead=outline_scale(outline, .938,.967)
    pane=outline_scale(outline,.901,.946)
    leaf.moulding(outline,LEAF+.002,bead,LEAF+.020,BRONZE)
    if near:
        leaf.moulding(bead,LEAF+.020,pane,LEAF-.011,GOLD)
    # Vertical strip triangulation exactly follows the two shoulders of the glass.
    cx,cy=(left+right)*.5,(base+2.92)*.5
    def inner(points):
        return outline_scale(points,.901 if near else .938,.946 if near else .967,(cx,cy))
    def light_uv(x,y):
        return ((x-left)/(right-left),(2.92-y)/(2.92-base))
    if near:
        for (x,y),(xx,yy) in zip(skyline,skyline[1:]):
            leaf.patch(inner([(x,base),(xx,base),(xx,yy),(x,y)]),LEAF-.022,0,light_uv,6,glass)
    else:
        leaf.patch(inner(outline),LEAF-.022,0,light_uv,6,glass)
    # A softly lit wall is a separate surface behind the flutes. Its lamp shifts with viewing angle.
    leaf.patch(rectangle(left-.17,base-.13,right+.17,3.04),LEAF-.255,PLASTER,light_uv,12)

def marquetry(leaf,near):
    outer=rectangle(.115,.473,.897,1.138)
    field=outline_scale(outer,.940,.927)
    if near:
        bead=outline_scale(outer,.973,.967)
        leaf.moulding(outer,LEAF+.003,bead,LEAF+.026,TIMBER)
        leaf.moulding(bead,LEAF+.026,field,LEAF+.006,BRONZE)
    leaf.patch(field,LEAF+.008,INTARSIA)

def kick_sheet(leaf,near):
    # 1 cm turnover on the perimeter. The small corner cuts remain visible at shoe height.
    l,r,b,t,rad=.047,.952,.059,.439,.029
    corners=[(l+rad,b),(r-rad,b),(r,b+rad),(r,t-rad),(r-rad,t),(l+rad,t),(l,t-rad),(l,b+rad)]
    inside=outline_scale(corners,.985,.966)
    if near:
        leaf.moulding(corners,LEAF+.003,inside,LEAF+.011,KICK)
    # The heads and wear are fitted once to the face, inside the rolled edge.
    leaf.patch(inside,LEAF+.011,KICK)

def escutcheon(leaf,u,y,near):
    outline=[(u+.067*sin(tau*i/10),y+.104*cos(tau*i/10)) for i in range(10)]
    inner=outline_scale(outline,.82,.88)
    # A pressed oval plate has one continuous highlight around its return.
    for i,a in enumerate(outline):
        j=(i+1)%len(outline)
        points=[leaf.at(*xy,LEAF+depth) for xy,depth in ((a,.004),(outline[j],.004),(inner[j],.024),(inner[i],.024))]
        normals=[leaf.normal(sin(tau*k/10)*.82,cos(tau*k/10)*.59,.70) for k in (i,j,j,i)]
        coords=[uv(PULL,x,z) for x,z in ((.03,.87),(.96,.87),(.96,.28),(.03,.28))]
        leaf.part.face(points,PULL,coords,leaf.normal(0,0,1),normals=normals)
    leaf.patch(inner,LEAF+.024,PULL)
    if near:
        # An actual slotted set screw remains visible above/below the foot of the casting.
        top=y+(.066 if y>1.4 else -.066)
        disc=[(u+.011*cos(tau*i/6),top+.011*sin(tau*i/6)) for i in range(6)]
        leaf.patch(disc,LEAF+.026,KICK)
        leaf.patch([(u-.007,top+.001),(u+.006,top-.005),(u+.008,top-.002),(u-.005,top+.004)],LEAF+.027,BRONZE)

def cast_pull(leaf,near):
    u=.134
    if not near:
        # One side and one face across a bowed profile sell the finger gap at 57 m.
        path=[(1.085,.019,.043),(1.225,.137,.037),(1.35,.162,.044),(1.65,.162,.044),(1.78,.137,.037),(1.905,.019,.043)]
        for i,(a,b) in enumerate(zip(path,path[1:])):
            y,z,r=a;yy,zz,s=b
            slot=BAKELITE if i==2 else PULL
            for f,g in ((-1,0),(0,1)):
                coords=[uv(slot,us,vs) for us,vs in ((.1,.9),(.9,.9),(.9,.1),(.1,.1))]
                prof=[leaf.at(u+k*rr,hh,LEAF+dd+rr*(1-abs(k))) for k,rr,hh,dd in ((f,r,y,z),(g,r,y,z),(g,s,yy,zz),(f,s,yy,zz))]
                leaf.part.face(prof,slot,coords,leaf.normal((f+g)*.3,0,1))
        return
    escutcheon(leaf,u,1.085,near);escutcheon(leaf,u,1.905,near)
    # Profile of one continuous pull from the lower foot, through cast bells and turned grip, into the upper foot.
    rows=[(1.085,.017,.047,PULL),(1.082,.064,.037,PULL),(1.118,.115,.031,PULL),
          (1.183,.145,.030,PULL),(1.267,.154,.038,PULL),(1.281,.156,.049,PULL),(1.289,.157,.050,PULL),
          (1.295,.157,.044,PULL),(1.307,.158,.045,PULL),(1.314,.159,.047,BAKELITE),(1.338,.161,.040,BAKELITE),(1.493,.166,.047,BAKELITE),
          (1.652,.161,.040,BAKELITE),(1.676,.159,.047,PULL),(1.683,.158,.045,PULL),(1.695,.157,.044,PULL),
          (1.701,.157,.050,PULL),(1.709,.156,.049,PULL),
          (1.725,.154,.038,PULL),(1.807,.144,.030,PULL),(1.873,.113,.031,PULL),
          (1.908,.063,.037,PULL),(1.905,.017,.047,PULL)]
    sides=9
    rings=[]
    for i,(y,z,r,_) in enumerate(rows):
        a,b=rows[max(i-1,0)],rows[min(i+1,len(rows)-1)]
        dy,dz=b[0]-a[0],b[1]-a[1]
        length=hypot(dy,dz)
        ring=[]
        for j in range(sides):
            theta=tau*j/sides
            nx,ny,nz=cos(theta),-dz/length*sin(theta),dy/length*sin(theta)
            n=leaf.normal(nx,ny,nz)
            ring.append((leaf.at(u+r*nx,y+r*ny,LEAF+z+r*nz),n))
        rings.append(ring)
    for i,(lo,hi) in enumerate(zip(rings,rings[1:])):
        slot=rows[i][3]
        for j in range(sides):
            k=(j+1)%sides
            vertices=(lo[j],lo[k],hi[k],hi[j])
            t1,t2=1-((i/(len(rows)-1))*.88+.06),1-(((i+1)/(len(rows)-1))*.88+.06)
            coords=[uv(slot,s,t) for s,t in ((j/sides,t1),((j+1)/sides,t1),((j+1)/sides,t2),(j/sides,t2))]
            normals=[v[1] for v in vertices]
            facing=unit(tuple(sum(n[c] for n in normals) for c in range(3)))
            polished=slot==PULL and 1.27<rows[i][0]<1.72
            leaf.part.face([v[0] for v in vertices],slot,coords,facing,13 if polished else 0,normals)

def fit_stage_door(part,glass,face,near):
    for side in (-1,1):
        leaf=Leaf(part,face,side)
        leaf.patch(rectangle(.98,.025,1.125,3.24),LEAF+.01,TIMBER,veneer,11)
        door_light(leaf,glass,near)
        marquetry(leaf,near)
        kick_sheet(leaf,near)
        cast_pull(leaf,near)
    face.box(part,0,3.17,.58,2.26,.16,.17,BRONZE)
    face.face(part,0,1.55,.17,3.08,LEAF-.035,BRONZE)
    face.box(part,0,.032,.59,2.24,.052,.35,BRONZE)


def stage_canopy(part,face,near):
    if not near:
        face.box(part,0,4.02,.75,3.47,.37,1.19,RUBY)
        face.box(part,0,4.22,.75,3.60,.075,1.28,GOLD)
        return
    profile=[(3.38,1.11,3.82,BRONZE),(3.50,1.21,3.862,GOLD),(3.55,1.245,3.89,RUBY),
             (3.57,1.27,4.184,GOLD),(3.60,1.30,4.225,GOLD),(3.55,1.25,4.246,BRONZE)]
    rings=[]
    for w,d,y,_ in profile:
        rings.append([(face.at(u,y,.75+v),x,z) for u,v,x,z in rim(w,d,.255,3)])
    for k,(lo,hi) in enumerate(zip(rings,rings[1:])):
        rise=profile[k+1][2]-profile[k][2]
        flare=(profile[k+1][0]-profile[k][0])/2
        for i,a in enumerate(lo):
            j=(i+1)%len(lo)
            strip=[a,lo[j],hi[j],hi[i]]
            normals=[unit((rise*(face.ux*x+face.nx*z),-flare,rise*(face.uz*x+face.nz*z))) for _,x,z in strip]
            facing=unit(tuple(sum(n[c] for n in normals) for c in range(3)))
            part.face([v[0] for v in strip],profile[k][3],outward=facing,normals=normals)
    for k,direction in ((0,-1),(-1,1)):
        points=[v[0] for v in rings[k]]
        if direction<0:
            origin=face.at(0,0,0)
            relative=[(p[0]-origin[0],p[2]-origin[2]) for p in points]
            sockets=[(x*face.ux+z*face.uz,x*face.nx+z*face.nz-SOCKET_DEPTH) for x,z in relative]
            part.face(points,BRONZE,sockets,outward=(0,-1,0),signal=15)
        else:
            part.face(points,BRONZE,outward=(0,1,0))
