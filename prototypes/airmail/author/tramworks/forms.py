"""Draw the receiving works in local metres. +Z faces the pedestrian lane."""
import math
import sys
from pathlib import Path
import numpy as np
from stock import uv
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'roadkit'))
from mesh import Part,unit,write_glb

SLOT={'wall':0,'apron':1,'red':2,'oxide':2,'blue':2,'metal':3,'glass':4,'opal':5,'ticket':6,
      'notices':6,'news':6,'kraft':7,'dark':8,'sign':2,'bay':2,'dial':9,'plate':2}

class Works(Part):
    def face(self,points,mat,uvs=None,outward=None,signal=0,normals=None):
        if mat=='wall' and uvs is None:
            uvs=[((x+12.8)/25.6,1-y/8.) for x,y,z in points]
        elif mat=='apron' and uvs is None:
            uvs=[((x+12.8)/25.6,z/4.4) for x,y,z in points]
        elif uvs is None:
            a,b,c=map(np.asarray,points[:3]);normal=np.cross(b-a,c-a);axis=int(np.argmax(abs(normal)))
            coords=[((x,z) if axis==1 else ((z,-y) if axis==0 else (x,-y))) for x,y,z in points]
            coords=np.asarray(coords);span=np.ptp(coords,axis=0);lo=np.min(coords,axis=0)
            # Expose a real-size patch on narrow parts instead of stretching the entire sheet across a lip.
            scale=np.maximum(span,1.45 if mat in ('red','blue','metal') else .70)
            origin=(np.sin(lo*1.7)*.18+.46)*(1.-span/scale)
            uvs=(coords-lo)/scale+origin
        coords=[uv(mat,float(np.clip(s,0,1)),float(np.clip(t,0,1))) for s,t in uvs]
        super().face(points,SLOT[mat],coords,outward,signal,normals)

    def front(self,x0,y0,x1,y1,z,mat,print_face=False):
        st=[(0,1),(1,1),(1,0),(0,0)] if print_face else None
        self.face([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)],mat,st,(0,0,1))

    def pipe(self,start,end,radius,mat,segments=10,ends=False):
        a,b=map(np.asarray,[start,end]);axis=unit(b-a)
        ref=(0.,1.,0.) if abs(axis[1])<.8 else (1.,0.,0.)
        u=np.asarray(unit(np.cross(axis,ref)));v=np.cross(axis,u)
        ns=[u*math.cos(i*math.tau/segments)+v*math.sin(i*math.tau/segments) for i in range(segments)]
        for i,n in enumerate(ns):
            m=ns[(i+1)%segments]
            self.face([a+radius*n,a+radius*m,b+radius*m,b+radius*n],mat,
                      outward=n+m,normals=[n,m,m,n])
        if ends:
            self.face([a+radius*n for n in ns],mat,outward=-np.array(axis))
            self.face([b+radius*n for n in ns],mat,outward=axis)

    def disc(self,x,y,z,r,mat,segments=18):
        rim=[(math.cos(i*math.tau/segments),math.sin(i*math.tau/segments)) for i in range(segments)]
        self.face([(x+a*r,y+b*r,z) for a,b in rim],mat,[(.5+.5*a,.5-.5*b) for a,b in rim],(0,0,1))

    def cowl(self,x,y,z,w,h,reach,mat):
        # Extruded rolled eyebrow: smooth curved crown, real fascia, folded underside.
        profile=[(0.,0.),(reach*.72,-.08),(reach,-.035),(reach,h*.23),
                 (reach*.93,h*.54),(reach*.72,h*.83),(reach*.38,h),(0,h)]
        for i,(a,b) in enumerate(zip(profile,profile[1:])):
            n=(0,b[0]-a[0],a[1]-b[1])
            self.face([(x-w/2,y+a[1],z+a[0]),(x+w/2,y+a[1],z+a[0]),
                       (x+w/2,y+b[1],z+b[0]),(x-w/2,y+b[1],z+b[0])],
                      'dark' if i==0 else mat,outward=tuple(-k for k in n))
        for side in (-1,1):
            self.face([(x+side*w/2,y+v,z+u) for u,v in profile],mat,outward=(side,0,0))

    def sign_band(self,x,y,z,span,depth,rise,mat):
        # Streamlined returns wrap the painted face onto the factory wall.
        path=[(-span/2,0.),(-span/2,depth*.4),(-span/2+.08,depth*.70),
              (-span/2+.24,depth*.94),(-span/2+.42,depth),(span/2-.42,depth),
              (span/2-.24,depth*.94),(span/2-.08,depth*.70),(span/2,depth*.4),(span/2,0)]
        for a,b in zip(path,path[1:]):
            self.face([(x+a[0],y,z+a[1]),(x+b[0],y,z+b[1]),
                       (x+b[0],y+rise,z+b[1]),(x+a[0],y+rise,z+a[1])],mat,
                       outward=(a[1]-b[1],0,b[0]-a[0]))
        for yy,n in [(y,-1),(y+rise,1)]:
            self.face([(x+u,yy,z+v) for u,v in path],mat,outward=(0,n,0))
