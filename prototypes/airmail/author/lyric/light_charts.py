"""Lay out planar receivers without changing the triangulation or the material UVs."""
from dataclasses import dataclass
import numpy as np
from roadkit.mesh import Part

SIZE = 1024
PAD = 2


@dataclass
class Chart:
    normal: np.ndarray
    u: np.ndarray
    v: np.ndarray
    origin: np.ndarray
    size: np.ndarray
    density: float
    xy: tuple = (0, 0)
    pixels: tuple = (0, 0)

    def coordinates(self, points):
        delta = points - self.origin
        st = np.column_stack((delta @ self.u, delta @ self.v)) / self.size
        return (self.xy + np.array([PAD+.5, PAD+.5]) + st*(np.asarray(self.pixels)-1)) / SIZE


class ReceiverPart(Part):
    def __init__(self, name, stocks):
        super().__init__(name)
        self.stocks = stocks
        self.faces = []
        self.lamps = []

    def face(self, points, slot=0, uv=None, outward=None, signal=0, normals=None):
        start = len(self.indices)
        super().face(points, slot, uv, outward, signal, normals)
        if slot not in self.stocks or signal==14 or (self.name.startswith('Marquee') and signal not in (0,1)):
            return
        xyz = np.asarray(points)
        if len(points)>10 or np.min(xyz[:,1])>18.5:
            return
        normal = np.asarray(self.vertices[self.indices[start]])[3:6]
        if np.linalg.norm(normal)<.99 or np.ptp(xyz @ normal)>.025:
            return
        u = np.cross([0.,1.,0.] if abs(normal[1])<.93 else [0.,0.,1.],normal)
        u /= np.linalg.norm(u)
        v = np.cross(normal,u)
        st = np.column_stack((xyz @ u,xyz @ v))
        size = np.ptp(st,axis=0)
        if min(size)<.12 or np.prod(size)<.22:
            return
        origin = u*st[:,0].min()+v*st[:,1].min()+normal*np.mean(xyz@normal)
        # Coplanar rectangles at either LOD share their light, including the same guard texels.
        key=tuple(np.round(np.r_[normal, origin, size],4))
        y = xyz[:,1].mean()
        detail = 22. if self.name.startswith('Rehearsal') and xyz[:,2].min()<-23. and y<5.6 else (12. if y<8 else 5.)
        self.faces.append((start,len(self.indices),key,Chart(normal,u,v,origin,size,detail)))


def layout(parts):
    charts = {}
    for part in parts:
        for _,_,key,chart in getattr(part,'faces',()):
            charts.setdefault(key,chart)
    # Shelf packing is deterministic. Long runs retain their metre-scale texel density.
    scale = 1.
    while True:
        for c in charts.values():
            c.pixels = tuple(np.maximum(2,np.ceil(c.size*c.density*scale).astype(int)))
        if any(max(c.pixels)+2*PAD>SIZE for c in charts.values()):
            scale*=.90
            continue
        x,y,row = 0,0,0
        for c in sorted(charts.values(),key=lambda c: (-c.pixels[1],-c.pixels[0])):
            w,h = np.asarray(c.pixels)+2*PAD
            if x+w>SIZE:
                x,y,row=0,y+row,0
            c.xy=(x,y)
            x+=w
            row=max(row,h)
        if y+row<=SIZE: break
        scale*=.90

    for part in parts:
        if not isinstance(part,ReceiverPart): continue
        base=list(part.vertices)
        part.lighting_uv=[(0.,0.)]*len(base)
        claimed={}
        for start,stop,key,_ in part.faces:
            indices=part.indices[start:stop]
            ids=list(dict.fromkeys(indices))
            xyz=np.array([base[i][:3] for i in ids])
            uv=charts[key].coordinates(xyz)
            mapped={}
            for i,st in zip(ids,uv):
                vertex=claimed.get((i,key))
                if vertex is None:
                    # Untreated triangles keep the original neutral coordinate.
                    vertex=len(part.vertices)
                    part.vertices.append(base[i]);part.lighting_uv.append(st)
                    claimed[i,key]=vertex
                mapped[i]=vertex
            part.indices[start:stop]=[mapped[i] for i in indices]
        # Drop original vertices used solely by charts.
        used=list(dict.fromkeys(part.indices));index={v:i for i,v in enumerate(used)}
        part.vertices=[part.vertices[i] for i in used]
        part.lighting_uv=[part.lighting_uv[i] for i in used]
        part.indices=[index[i] for i in part.indices]
    return list(charts.values())
