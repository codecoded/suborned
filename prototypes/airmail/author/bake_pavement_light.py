"""Bake courtyard floor contact, solar aperture and sunlit bounce at 9.4 cm spacing."""

from pathlib import Path
import sys, math, struct, zlib
import numpy as np
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
from bake_court import read_shell, COURT_SUN


def write_png(path, data):
    """Write numeric RGB samples without applying an image colour transform."""
    h,w,_=data.shape
    def chunk(tag,payload):
        return struct.pack(">I",len(payload))+tag+payload+struct.pack(">I",zlib.crc32(tag+payload))
    rows=b"".join(b"\0"+row.tobytes() for row in data)
    header=struct.pack(">IIBBBBB",w,h,8,2,0,0,0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",header)+chunk(b"IDAT",zlib.compress(rows,9))+chunk(b"IEND",b""))


def run(shell,destination):
    tree,colours=read_shell(shell)
    w,h=512,256
    samples=np.empty((h,w,3),'f')
    directions=[]
    for i in range(26):
        # Cosine-weighted upper hemisphere. All receiver heights are world metres.
        y=math.sqrt((i+.5)/26.)
        a=i*math.pi*(3.-math.sqrt(5.));r=math.sqrt(1.-y*y)
        directions.append(Vector((r*math.cos(a),y,r*math.sin(a))))
    aperture=[(COURT_SUN+Vector((dx,0.,dz))).normalized() for dx,dz in [(0,0),(.011,.007),(-.011,-.007)]]
    for iz in range(h):
        z=-28.+(iz+.5)*24/h
        for ix in range(w):
            p=Vector((-24.+(ix+.5)*48/w,.184,z))
            sky=0.;bounce=0.
            # Rotate the fixed sample set between adjacent cells; spatial filtering
            # below integrates the interleaved rays without moving the shadow border.
            angle=((ix*7+iz*11)%13)*math.tau/13
            cx,sz=math.cos(angle),math.sin(angle)
            for ray in directions:
                heading=Vector((cx*ray.x-sz*ray.z,ray.y,sz*ray.x+cx*ray.z))
                hit,n,face,d=tree.ray_cast(p,heading,18.)
                if hit is None:
                    sky+=1.
                    continue
                sky+=.55*(1.-math.exp(-d/7.))
                incidence=n.dot(COURT_SUN)
                if n.dot(heading)<0. and incidence>.08 and tree.ray_cast(hit+n*.025,COURT_SUN,65.)[0] is None:
                    warm=colours[face,0]*.62+colours[face,1]*.34+colours[face,2]*.04
                    bounce+=incidence*warm*math.exp(-d/12.)
            sun=sum(tree.ray_cast(p,heading,70.)[0] is None for heading in aperture)/len(aperture)
            samples[iz,ix]=[sky/len(directions),sun,min(1.,bounce*4./len(directions))]
    # Blender's own image encoder would colour-transform these numeric channels.
    # A small separable filter and raw bytes keep their values linear until import.
    for axis in (0,1):
        indices=np.arange(samples.shape[axis])
        lo=np.take(samples,np.maximum(indices-1,0),axis=axis)
        hi=np.take(samples,np.minimum(indices+1,len(indices)-1),axis=axis)
        samples=(lo+2.*samples+hi)*.25
    write_png(destination,np.uint8(np.clip(samples,0,1)*255+.5))
    print('Baked floor samples',w*h,'sky, sun, bounce quartiles',np.percentile(samples,[10,50,90],axis=(0,1)).tolist())

if __name__=='__main__':run(*[Path(v) for v in sys.argv[sys.argv.index('--')+1:]])
