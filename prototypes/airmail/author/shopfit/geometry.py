"""Manufactured sections for the booking pavilion, in the Harbour plan's Y-up metres."""
import math
import sys
from pathlib import Path

from surfaces import METAL, uv
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"roadkit"))
from mesh import Part, unit, write_glb

class FinishMesh(Part):
    def add(self,part,at=(0.,0.,0.),scale=(1.,1.,1.)):
        """Place a kit piece in a precombined room. Preserve UVs and compensate normals for scale."""
        offset=len(self.vertices)
        for v in part.vertices:
            position=tuple(at[i]+v[i]*scale[i] for i in range(3))
            normal=unit(tuple(v[i+3]/scale[i] for i in range(3)))
            self.vertices.append((*position,*normal,*v[6:]))
        self.indices.extend(offset+i for i in part.indices)

    def bake_lamp_fill(self,lamps):
        """Store fixed shelf-light spill with the finish ID, without adding a light or texture sample."""
        baked=[]
        for v in self.vertices:
            x,y,z=v[:3]
            fill=0.
            for lx,ly,lz in lamps:
                dx=max(0.,abs(x-lx)-.72)
                drop=ly-y
                if drop<=0. or z<lz-.18: continue
                fade=max(0.,1.-(dx*dx+.65*(z-lz)**2+.42*drop*drop))
                fill=max(fill,fade*min(1.,drop*11.))
            code=(int(v[8]*16.)+.125+.75*fill)/16.
            baked.append((*v[:8],code,v[9]))
        self.vertices=baked

    def face(self,points,finish,texcoords=None,outward=None,signal=0,normals=None):
        # Plate and print UVs are specified from the viewer's left. Solid pieces use box projection.
        if texcoords is None:
            p,q,r=points[:3]
            u=[q[i]-p[i] for i in range(3)];v=[r[i]-p[i] for i in range(3)]
            cross=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
            axis=max(range(3),key=lambda i: abs(cross[i]))
            st=[(x,-y) if axis==2 else ((z,-y) if axis==0 else (x,z)) for x,y,z in points]
            lo=[min(v[i] for v in st) for i in range(2)]
            span=[max(v[i] for v in st)-lo[i] for i in range(2)]
            texcoords=[tuple((p[i]-lo[i])/span[i] if span[i]>.0001 else .5 for i in range(2)) for p in st]
        tag=1 if finish=='opal' else 3 if finish in ["name","badge","tickets","reserve","quay","routes"] else 0
        super().face(points,tag,[uv(finish,s,t) for s,t in texcoords],outward,
                     signal=METAL.get(finish,.02)*16-.5,normals=normals)

    def turn(self,x,z,profile,segments=16):
        # Smooth the circumference, keeping the manufactured steps at the rim sharp.
        for (r,y,mat),(s,h,_) in zip(profile,profile[1:]):
            for i in range(segments):
                a,b=(i*math.tau/segments,(i+1)*math.tau/segments)
                ring=[(r,y,a),(r,y,b),(s,h,b),(s,h,a)]
                if r==0: ring=ring[1:]
                if s==0: ring=ring[:3]
                normals=[unit(((h-y)*math.cos(t),r-s,(h-y)*math.sin(t))) for _,_,t in ring]
                self.face([(x+rad*math.cos(t),yy,z+rad*math.sin(t)) for rad,yy,t in ring],mat,
                          outward=normals[0],normals=normals)

def rounded_perimeter(w,d,r,segments):
    # Analytic corner normals keep the nickel reflections smooth between even a few segments.
    ring=[]
    for q,(sx,sz) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for j in range(segments+1):
            a=(q+j/segments)*math.pi/2; nx,nz=math.cos(a),math.sin(a)
            ring.append((sx*(w/2-r)+r*nx,sz*(d/2-r)+r*nz,nx,nz))
    return ring

def casing(p,x,z,w,d,r,rows,segments=5):
    """Rounded horizontal courses. Each row gives height, outward offset and outgoing finish."""
    rings=[rounded_perimeter(w+2*off,d+2*off,min(d/2+off-.001,max(.015,r+off)),segments) for _,off,_ in rows]
    for row in range(len(rows)-1):
        yy,off,mat=rows[row];hh,grow,_=rows[row+1]
        bottom,top=rings[row:row+2]
        for i in range(len(bottom)):
            j=(i+1)%len(bottom)
            a,b,c,d2=bottom[i],bottom[j],top[j],top[i]
            norms=[unit((n[2]*(hh-yy),off-grow,n[3]*(hh-yy))) for n in [a,b,c,d2]]
            p.face([(x+a[0],yy,z+a[1]),(x+b[0],yy,z+b[1]),(x+c[0],hh,z+c[1]),(x+d2[0],hh,z+d2[1])],
                   mat,[(0,1),(1,1),(1,0),(0,0)],outward=norms[0],normals=norms)
    for i,normal in [(0,(0,-1,0)),(-1,(0,1,0))]:
        y,_,mat=rows[i]
        p.face([(x+xx,y,z+zz) for xx,zz,_,_ in rings[i]],mat,outward=normal)

def plate(p,x,y,z,w,h,name,side=1):
    """One-sided vertical print. Reverse-side artwork reads correctly from Fountain Court."""
    left=x-side*w*.5; right=x+side*w*.5
    p.face([(left,y-h/2,z),(right,y-h/2,z),(right,y+h/2,z),(left,y+h/2,z)],
           name,[(0,1),(1,1),(1,0),(0,0)],outward=(0,0,side))

def frame(p,x,y,z,w,h,name,side=1,border=.045):
    p.box((x,y,z),(w,h,.065),"nickel")
    p.box((x,y,z+side*.04),(w-border,h-border,.026),"shadow")
    plate(p,x,y,z+side*.055,w-border*1.8,h-border*1.8,name,side)

def disk(p,x,y,z,r,mat,side,n):
    pts=[(x+side*r*math.cos(i*math.tau/n),y+r*math.sin(i*math.tau/n),z) for i in range(n)]
    tc=[(.5+.5*math.cos(i*math.tau/n),.5-.5*math.sin(i*math.tau/n)) for i in range(n)]
    p.face(pts,mat,tc,outward=(0,0,side))

def crest(p,x,y,z,r,side,n):
    for hand in [-1,1]:
        for i in range(3):
            long=r*(3.15-i*.44); hi=r*(.56-i*.37)
            outline=[(.65*r,hi),(long,hi),(long-r*.24,hi-r*.20),(.65*r,hi-r*.20)]
            front=[(x+hand*s,y+t,z+side*.018) for s,t in outline]
            back=[(px,py,pz-side*.065) for px,py,pz in front]
            p.face(front,"brass",outward=(0,0,side))
            for j in range(4 if n>16 else 0):
                k=(j+1)%4
                p.face([front[j],front[k],back[k],back[j]],"nickel",
                       outward=(0,1,0) if j==0 else ((0,-1,0) if j==2 else (hand if j==1 else -hand,0,0)))
    for i in range(n if n>16 else 0):
        a=i*math.tau/n;b=(i+1)*math.tau/n
        xx=x+r*math.cos(a);yy=y+r*math.sin(a);bx=x+r*math.cos(b);by=y+r*math.sin(b)
        n1=(math.cos(a),math.sin(a),0);n2=(math.cos(b),math.sin(b),0)
        p.face([(xx,yy,z-side*.040),(bx,by,z-side*.040),(bx,by,z+side*.065),(xx,yy,z+side*.065)],
               "brass",outward=n1,normals=[n1,n2,n2,n1])
    disk(p,x,y,z+side*.066,r,"badge",side,n)

def barrel(p,segments,low):
    length=5.75;radius=.57;rise=.38;y=3.56;z=-.35
    def arc(x,t,offset=0.):
        a=t*math.pi/segments
        return x,y+(rise+offset)*math.sin(a),z+(radius+offset)*math.cos(a)
    def norm(t):
        a=t*math.pi/segments
        return unit((0,math.sin(a)/rise,math.cos(a)/radius))
    for i in range(segments):
        ns=[norm(i),norm(i),norm(i+1),norm(i+1)]
        p.face([arc(-length/2,i),arc(length/2,i),arc(length/2,i+1),arc(-length/2,i+1)],
               "glass",[(0,i/segments),(1,i/segments),(1,(i+1)/segments),(0,(i+1)/segments)],
               outward=ns[0],normals=ns)
    for hand in [-1,1]:
        p.face([arc(hand*length/2,i) for i in range(segments+1)],"nickel",outward=(hand,0,0))
    rib_count=5 if low else 9
    for j in range(rib_count):
        x=(j/(rib_count-1)-.5)*length; wide=.038 if j in [0,rib_count-1] else .023
        for i in range(segments):
            p.face([arc(x-wide,i,.016),arc(x+wide,i,.016),arc(x+wide,i+1,.016),arc(x-wide,i+1,.016)],
                   "nickel",outward=norm(i),normals=[norm(i),norm(i),norm(i+1),norm(i+1)])
    if not low:
        for t in [segments*.35,segments*.65]:
            p.face([arc(-length/2,t-.05,.008),arc(length/2,t-.05,.008),arc(length/2,t+.05,.008),arc(-length/2,t+.05,.008)],
                   "nickel",outward=norm(t))
