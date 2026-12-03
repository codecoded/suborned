"""Pack eight upper-floor rooms for a single box-projected texture lookup per glazed bay."""
from pathlib import Path
import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
WIDTH, HEIGHT, PAD, INSET=512,192,6,.125


def build():
    source=Image.open(HERE/'office_bays.webp').convert('RGB')
    atlas=Image.new('RGB',(4*WIDTH,2*HEIGHT))
    h,w=HEIGHT-2*PAD,WIDTH-2*PAD
    y,x=(np.mgrid[:h,:w]+.5)/np.array([h,w])[:,None,None]
    # The outer eighth on every side belongs to the returns. The shader's perspective
    # projection places the true back wall between .125 and .875 on both axes.
    u=(x-INSET)/(1-2*INSET)
    v=(y-INSET)/(1-2*INSET)
    spill=np.maximum.reduce((-u,-v,u-1,v-1,np.zeros_like(u)))*(1-2*INSET)/INSET
    for i in range(8):
        col,row=i%2,i//2
        w,h=source.size
        bay=np.asarray(source.crop((col*w//2+2,row*h//4+2,(col+1)*w//2-2,(row+1)*h//4-2)))
        bh,bw=bay.shape[:2]
        back=bay[np.int32(np.clip(v,0,1)*(bh-1)),np.int32(np.clip(u,0,1)*(bw-1))].astype(float)
        # Neutral fitted reveals take colour bounce from the room. Side walls can
        # fill a window when the camera passes below it at a grazing angle.
        rim=np.where((v<0)[:,:,None], [117,113,102], [74,71,65])
        depth=np.clip(spill*12,0,1)[:,:,None]
        # Broad reflected colour on a reveal must not stretch the operator's legs onto the floor.
        bounce=np.median(bay,axis=(0,1))
        lit=(bounce*.22+rim*.78)*(.77+.23*spill[:,:,None])
        tile=np.rint(back*(1-depth)+lit*depth).clip(0,255).astype('uint8')
        packed=np.pad(tile,((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
        atlas.paste(Image.fromarray(packed),(i%4*WIDTH,i//4*HEIGHT))
    atlas.save(HERE.parents[1]/'game/records/occupied_storeys.jpg',quality=93,subsampling=0,optimize=True)


if __name__=='__main__':
    build()
