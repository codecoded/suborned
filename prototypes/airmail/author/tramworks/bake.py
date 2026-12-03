"""Rebuild the shipping mesh and stock, including local occlusion. Run with uv run --with embreex --with pillow --with numpy --with scipy python."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from stock import GAME,RECT
from build import model
from forms import write_glb
from atlas import build as atlas
sys.path.append(str(Path(__file__).resolve().parents[1]/'street_machines'))
from occlusion import model_rays,vertex_cavities,visibility

def receive(scene,chart,ground):
    # Cut the installed works into the chart in the same local metres the mesh addresses.
    # The short rays measure the wheel and parcel contacts, pipe saddles, hoods and bay reveals.
    l,t,r,b=RECT[chart]
    cols,rows=(r-l)//3,(b-t)//3
    x,v=np.meshgrid((np.arange(cols)+.5)/cols*25.6-12.8,(np.arange(rows)+.5)/rows)
    if ground:
        points=np.stack([x,np.full_like(x,.014),v*4.4],axis=-1)
    else:points=np.stack([x,8.-v*8.,np.full_like(x,.182)],axis=-1)
    pts=points.reshape(-1,3).astype('f')
    normals=np.broadcast_to((0.,1.,0.) if ground else (0.,0.,1.),pts.shape)
    vis=visibility(scene,pts,normals,64,1.15).reshape(rows,cols)
    return Image.fromarray(np.uint8(np.clip(vis,0,1)*255)).resize(((r-l)//2,(b-t)//2),Image.Resampling.BICUBIC)

def build():
    mesh=model()
    v=np.asarray(mesh.vertices)[:,:3]
    # Keep the Embree geometry alive until both receiver charts have been sampled.
    scene,geometry=model_rays(v[np.asarray(mesh.indices).reshape(-1,3)])
    vertex_cavities(mesh,scene)
    count=write_glb(GAME/'tramworks_receiving.glb',[mesh])
    atlas()
    path=GAME/'tramworks_finish.png'
    im=Image.open(path).convert('RGBA')
    for chart in ['wall','apron']:
        x,y,r,b=RECT[chart];bounds=(x//2,y//2,r//2,b//2)
        diffuse=receive(scene,chart,chart=='apron')
        a=im.crop(bounds).getchannel('A')
        # Both local crevices and the larger contact print modulate indirect illumination.
        vis=np.asarray(diffuse)/255.
        a=Image.fromarray(np.uint8(np.asarray(a)*np.power(vis,1.85)))
        tile=im.crop(bounds);tile.putalpha(a);im.paste(tile,bounds[:2])
    im.save(path,optimize=True)
    print(f'{count} triangles; one surface; baked wall, pavement and freight occlusion')
if __name__=='__main__':build()
