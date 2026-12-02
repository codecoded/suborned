"""Bake local shelter into opaque sector colours. This runs on a fresh native mesh export."""
# /// script
# requires-python = ">=3.10"
# dependencies = ["embreex==4.4.0.post1", "numpy", "pillow", "scipy"]
# ///
from gallery_contacts import bake_gallery_contacts
import sys
from pathlib import Path

import numpy as np
from harbour_irradiance import read_geometry, RECORDS
import json, struct

def skylight(scene, positions, normals):
    samples=20
    i=(np.arange(samples,dtype='f')+.5)/samples
    azimuth=np.arange(samples,dtype='f')*2.39996323
    dx=np.sqrt(i)*np.cos(azimuth)
    dz=np.sqrt(i)*np.sin(azimuth)
    up=np.sqrt(1.-i)
    result=[]
    for offset in range(0,len(positions),2048):
        n=normals[offset:offset+2048]
        cross=np.where((np.abs(n[:,1])<.90)[:,None],[0,1,0],[0,0,1]).astype('f')
        u=np.cross(n,cross)
        u/=np.maximum(np.linalg.norm(u,axis=1,keepdims=True),.001)
        v=np.cross(n,u)
        dirs=(u[:,None]*dx[None,:,None]+n[:,None]*up[None,:,None]+v[:,None]*dz[None,:,None])
        origins=positions[offset:offset+len(n)]+n*.047
        distance=scene.run(np.repeat(origins,samples,axis=0),dirs.reshape(-1,3),query="DISTANCE").reshape(-1,samples)
        # Only nearby architecture darkens ambient fill. Existing sun shadows remain in charge of direct light.
        visibility=np.clip(distance/6.,0,1)
        result.append(np.mean(visibility*(2.-visibility),axis=1))
    return np.concatenate(result)

def bake(path):
    recipe=json.loads((RECORDS/'harbour_floor_light.json').read_text())
    (scene,world_mesh),_,_,_=read_geometry(path,recipe)
    bake_gallery_contacts(scene,path.with_name("gallery_contact.png"))
    touched=0
    with path.open('r+b') as f:
        def size(): return struct.unpack('<I',f.read(4))[0]
        def data(): return f.read(size())
        for _ in range(size()):
            kind,section,*_sector=data().decode().split('__')
            xyz=np.frombuffer(data(),'<f4').reshape(-1,3)
            normals=np.frombuffer(data(),'<f4').reshape(-1,3)
            count=size(); start=f.tell()
            colors=np.frombuffer(f.read(count),'<f4').reshape(-1,4).copy()
            data();data();end=f.tell()
            if kind not in ('solid','hardware','tower','viaduct','alloy') or section in ('train','liftcar','sidewalk','carriageway','tickets'):
                continue
            tag=np.rint(colors[:,3]*16).astype(int)%16
            ao=skylight(scene,xyz,normals)
            # Reserve 32 shelter levels for masonry and metals, 16 for softer finishes.
            code=np.where(tag<6,tag*32+np.rint(ao*31),192+(tag-6)*16+np.rint(ao*15))
            if np.any(code>255): raise ValueError("Architectural finish does not fit the vertex colour")
            colors[:,3]=code/255.
            f.seek(start); f.write(colors.tobytes()); f.seek(end)
            touched+=len(xyz)
    print(f'Baked 20-direction architectural shelter at {touched:,} vertices')

if __name__=='__main__': bake(Path(sys.argv[1]))
