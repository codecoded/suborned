"""Write indexed, named metre-scale meshes with two UV channels and glTF sockets."""
import json
import math
import struct
from collections import defaultdict

import numpy as np

# UV1 addresses a finish tile; UV2 selects the material and an optional live circuit.
PEARL, STEEL, ENAMEL, GUTTER, OPAL, TACTILE, GRATE, DASH, BED, GLASS, SIGN, WARM, BEZEL, RULE, ROSE, WALNUT = range(16)
SLOTS = ["Pearl","Nickel","Lagoon","Channel","Opal","Tactile","Gully","Porcelain","Setts","Glazing","Station","Amber","Graphite","Notice","Coral","Walnut"]
FALLBACK = {"Road":[.18,.185,.19,1],"Hardware":[.6,.62,.55,1],"Paving":[.72,.67,.55,1],"Sidewalk":[.65,.63,.56,1]}
def unit(v):
    n=math.sqrt(sum(x*x for x in v))
    return tuple(x/n for x in v) if n>1.e-9 else (0.,1.,0.)

class Part:
    def __init__(self,name,kind="Hardware",sockets=()):
        self.name=name
        self.kind=kind
        self.sockets=sockets
        self.vertices=[]
        self.indices=[]
        self.lookup={}

    def face(self,points,slot=PEARL,uv=None,outward=None,signal=0,normals=None):
        a,b,c=points[:3]
        ab=[b[i]-a[i] for i in range(3)]; ac=[c[i]-a[i] for i in range(3)]
        normal=unit((ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0]))
        flip=outward is not None and sum(x*y for x,y in zip(normal,outward))<0
        if flip: normal=tuple(-x for x in normal)
        if uv is None:
            axis=max(range(3),key=lambda i:abs(normal[i]))
            uv=[(p[0],p[2]) if axis==1 else ((p[2],-p[1]) if axis==0 else (p[0],-p[1])) for p in points]
        ids=[]
        for i,(p,st) in enumerate(zip(points,uv)):
            direction=normals[i] if normals else normal
            vertex=tuple(round(float(v),5) for v in (*p,*direction,*st,(slot+.5)/16.,(signal+.5)/16.))
            if vertex not in self.lookup:
                self.lookup[vertex]=len(self.vertices)
                self.vertices.append(vertex)
            ids.append(self.lookup[vertex])
        for j in range(1,len(ids)-1):
            self.indices.extend((ids[0],ids[j+1],ids[j]) if flip else (ids[0],ids[j],ids[j+1]))

    def box(self,centre,size,slot=PEARL,angle=0,signal=0):
        x,y,z=centre; w,h,d=(v*.5 for v in size); co,si=math.cos(angle),math.sin(angle)
        def rot(a,b): return co*a+si*b,co*b-si*a
        def at(a,b,c):
            u,v=rot(a,c); return x+u,y+b,z+v
        p=[at(a,b,c) for a,b,c in [(-w,-h,-d),(w,-h,-d),(w,-h,d),(-w,-h,d),(-w,h,-d),(w,h,-d),(w,h,d),(-w,h,d)]]
        for indices in [(4,7,6,5),(0,1,2,3),(1,5,6,2),(0,3,7,4),(0,4,5,1),(3,2,6,7)]:
            self.face([p[i] for i in indices],slot,signal=signal)

    def turn(self,x,z,profile,segments=20,signal=0):
        """Solid of revolution; each radius/height row gives the finish of its outgoing face."""
        for (r,y,slot),(s,h,_) in zip(profile,profile[1:]):
            for i in range(segments):
                a=i*math.tau/segments;b=(i+1)*math.tau/segments
                mid=(a+b)*.5
                pts=[(x+math.cos(a)*r,y,z+math.sin(a)*r),(x+math.cos(b)*r,y,z+math.sin(b)*r),(x+math.cos(b)*s,h,z+math.sin(b)*s),(x+math.cos(a)*s,h,z+math.sin(a)*s)]
                facing=((h-y)*math.cos(mid),r-s,(h-y)*math.sin(mid))
                if r==0: pts=pts[1:]
                if s==0: pts=pts[:3]
                self.face(pts,slot,outward=facing,signal=signal)

    def badge(self,pts,slot,signal=0):
        self.face(pts,slot,[(.005,.995),(.995,.995),(.995,.005),(.005,.005)],signal=signal)

class Assembly:
    def __init__(self,chunk=48):
        self.parts={}
        self.chunk=chunk
    def get(self,kind,x,z,prefix=""):
        cell=(math.floor(x/self.chunk),math.floor(z/self.chunk))
        name=prefix or f"{kind}_{cell[0]+40:02}_{cell[1]+40:02}"
        if not prefix and kind=="Road" and (x < -125 or x > 52 or z < -86 or z > 55): name="Road_District"
        if name not in self.parts: self.parts[name]=Part(name,kind)
        return self.parts[name]

def write_glb(path,parts,placements=None):
    data=bytearray();views=[];accessors=[];meshes=[];nodes=[];materials=[]
    def accessor(array,typ,component,target,extents=False):
        while len(data)%4:data.append(0)
        raw=array.tobytes()
        views.append({"buffer":0,"byteOffset":len(data),"byteLength":len(raw),"target":target})
        data.extend(raw)
        record={"bufferView":len(views)-1,"componentType":component,"count":len(array),"type":typ}
        if extents:record.update(min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist())
        accessors.append(record);return len(accessors)-1
    kinds=list(FALLBACK)
    for kind in kinds:
        materials.append({"name":kind,"pbrMetallicRoughness":{"baseColorFactor":FALLBACK[kind],"roughnessFactor":.68,"metallicFactor":0}})
    for part in parts:
        if not part.indices:continue
        v=np.array(part.vertices,dtype='<f4')
        max_index=len(v)-1;small=max_index<65535
        index=accessor(np.array(part.indices,dtype='uint16' if small else '<u4'),"SCALAR",5123 if small else 5125,34963)
        attrs={name:accessor(np.ascontiguousarray(v[:,a:b]),t,5126,34962,name=="POSITION") for name,a,b,t in [('POSITION',0,3,'VEC3'),('NORMAL',3,6,'VEC3'),('TEXCOORD_0',6,8,'VEC2'),('TEXCOORD_1',8,10,'VEC2')]}
        if hasattr(part,"lighting_uv"):
            attrs["TEXCOORD_2"]=accessor(np.asarray(part.lighting_uv,dtype='<f4'),"VEC2",5126,34962)
        meshes.append({"name":part.name,"primitives":[{"attributes":attrs,"indices":index,"material":kinds.index(part.kind)}]})
        node={"name":part.name,"mesh":len(meshes)-1}
        if part.sockets:node['extras']={"sockets":json.dumps(part.sockets,separators=(',',':'))}
        if placements:node['translation']=placements[part.name]
        nodes.append(node)
    doc={"asset":{"version":"2.0","generator":"Suborned Harbour road workshop"},"scene":0,"scenes":[{"nodes":list(range(len(nodes)))}],"nodes":nodes,"meshes":meshes,"materials":materials,"buffers":[{"byteLength":len(data)}],"bufferViews":views,"accessors":accessors}
    raw=json.dumps(doc,separators=(',',':')).encode()
    raw+=b' '*(-len(raw)%4);data.extend(b'\x00'*(-len(data)%4))
    path.write_bytes(b'glTF'+struct.pack('<II',2,28+len(raw)+len(data))+struct.pack('<I4s',len(raw),b'JSON')+raw+struct.pack('<I4s',len(data),b'BIN\0')+data)
    return sum(len(p.indices)//3 for p in parts)
