"""Manufactured sections for the booking pavilion, in the Harbour plan's Y-up metres."""
import math
import sys
from pathlib import Path

from surfaces import METAL, uv
from rail_print import SIZE as PRINT_SIZE
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"roadkit"))
from mesh import Part, unit, write_glb
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from public_craft.layout import uv as craft_uv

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
        if finish in ("train", "harbour", "lido"):
            # Negative U distinguishes the booking-window enamel from the cabinet
            # sheet. Both levels address the exact same painting on the original face.
            mapped = [craft_uv(finish,s,t) for s,t in texcoords]
            super().face(points,0,[(-1.-u,v) for u,v in mapped],outward,normals=normals)
            return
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
        tag = {"opal":1, "claret":2, "vermilion":2, "quay":3, "name":4,
               "tickets":4, "reserve":4, "routes":4, "glass":5, "clock":6, "map":7,
               "opal_fascia":8,"quay_stone":9,"mast_lens":10,"fin_face":11,"fin_return":12,"recessed_dial":15}.get(finish, 0)
        paint={"fin_face":"vermilion","fin_return":"claret","recessed_dial":"clock","opal_fascia":"ivory"}.get(finish,finish)
        super().face(points,tag,[uv(paint,s,t) for s,t in texcoords],outward,
                     signal=METAL.get(paint,.02)*16-.5,normals=normals)

    def clock_hand_face(self,vertices,offsets,side,kind,outward):
        # Local offsets from the spindle let the shader rotate the metal in the
        # existing draw on both faces. The mesh itself shows the opening time.
        paint="shadow" if kind==13 else "enamel"
        coords=[uv(paint,.5+u*10.,.87-h*2.) for u,h in offsets]
        super().face(vertices,kind,coords,outward,signal=(.75 if side>0 else .25)*16-.5)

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
    p.box((x,y,z+side*.04),(w-border,h-border,.026),"paper" if name=="map" else "shadow")
    inner_w,inner_h=w-border*1.8,h-border*1.8
    if name=="map":
        # Fit the sheet inside either size of frame without stretching the city's geography.
        aspect=PRINT_SIZE[0]/PRINT_SIZE[1]
        inner_w=min(inner_w,inner_h*aspect)
        inner_h=inner_w/aspect
    plate(p,x,y,z+side*.055,inner_w,inner_h,name,side)

def disk(p,x,y,z,r,mat,side,n):
    pts=[(x+side*r*math.cos(i*math.tau/n),y+r*math.sin(i*math.tau/n),z) for i in range(n)]
    tc=[(.5+.5*math.cos(i*math.tau/n),.5-.5*math.sin(i*math.tau/n)) for i in range(n)]
    p.face(pts,mat,tc,outward=(0,0,side))

def barrel(p,segments,low):
    length=6.44;radius=.80;rise=.57;y=3.82;z=-.22
    def arc(x,t,offset=0.):
        a=t*math.pi/segments
        return .42+x,y+(rise+offset)*math.sin(a),z+(radius+offset)*math.cos(a)
    def norm(t):
        a=t*math.pi/segments
        return unit((0,math.sin(a)/rise,math.cos(a)/radius))
    for i in range(segments):
        ns=[norm(i),norm(i),norm(i+1),norm(i+1)]
        p.face([arc(-length/2,i),arc(length/2,i),arc(length/2,i+1),arc(-length/2,i+1)],
               "glass",[(0,i/segments),(1,i/segments),(1,(i+1)/segments),(0,(i+1)/segments)],
               outward=ns[0],normals=ns)
    for hand in [-1,1]:
        p.face([arc(hand*length/2,i) for i in range(segments+1)],"glass",outward=(hand,0,0))
    for j in (0,3,7,10):
        x=(j/10-.5)*length; wide=.038 if j in (0,10) else .023
        for i in range(segments):
            p.face([arc(x-wide,i,.016),arc(x+wide,i,.016),arc(x+wide,i+1,.016),arc(x-wide,i+1,.016)],
                   "brass",outward=norm(i),normals=[norm(i),norm(i),norm(i+1),norm(i+1)])
    if not low:
        for t in [segments*.35,segments*.65]:
            p.face([arc(-length/2,t-.05,.008),arc(length/2,t-.05,.008),arc(length/2,t+.05,.008),arc(-length/2,t+.05,.008)],
                   "nickel",outward=norm(t))
