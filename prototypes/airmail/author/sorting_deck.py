"""Paint the surveyed sorting roof's bitumen, zinc repair laps and weathered airmail roof code."""

from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
from scipy.ndimage import gaussian_filter, map_coordinates

def bake(art,out):
    w,h=1536,640
    zz,xx=np.mgrid[:h,:w];x=-36.+(xx+.5)*18/w;z=-9.+(zz+.5)*8/h
    rng=np.random.default_rng(468)
    n=rng.normal(0,1,(h,w));cloud=gaussian_filter(n,13.);cloud/=cloud.std()
    stone=np.asarray(ImageOps.grayscale(Image.open(art/'marble-diff.jpg')).resize((478,478)),dtype=float)
    nick=stone[((z*112).astype(int))%478,((x*109).astype(int))%478]
    nick=(nick-nick.mean())/max(1.,nick.std())
    row=np.floor((z+9)/.91)
    ds=abs((z+9)/.91-np.round((z+9)/.91))*.91
    rolls=(x+(.7+row%4)*1.13)/4.63
    end=abs(rolls-np.round(rolls))*4.63
    seam=np.minimum(ds,end)
    joint=np.exp(-(seam/.031)**2)
    wash=np.clip(np.exp(-((z+8.2)/.88)**2)*(.67+.17*cloud),0,1)
    variation=1.9*cloud+2.5*nick+n*1.9+4*np.sin(2.8*row+4.5*np.floor(rolls))
    rgb=np.array([99,108,100])+variation[...,None]*[1.06,1.,.88]
    rgb*= (1.-.21*joint-.11*wash)[...,None]
    rough=.69+.025*cloud-.12*joint-.15*wash
    # Flashed curbs stop the damp felt short of machinery. Installation coordinates
    # are shared with the physical lantern, fan plinth and scupper.
    for cx,cz,rx,rz in [(-21.55,-5.04,1.18,2.48),(-26.42,-5.30,1.07,1.17),(-29.98,-6.05,.72,1.02)]:
        dx=abs(x-cx)-rx;dz=abs(z-cz)-rz
        bed=np.hypot(np.maximum(dx,0.),np.maximum(dz,0.))+np.minimum(np.maximum(dx,dz),0.)
        tar=np.exp(-((bed-.07)/.13)**2)
        rgb*= (1.-.30*tar)[...,None];rough+=.08*tar
    for cx,cz,lx,lz in [(-24.9,-3.04,.65,.33),(-29.10,-7.73,1.10,.41),(-19.02,-7.2,.43,.72)]:
        patch=np.maximum(abs(x-cx)-lx,abs(z-cz)-lz)
        m=np.clip(.50-patch/.022,0,1)
        rgb+=m[...,None]*(np.array([-17,-19,-14])+3*nick[...,None]);rough+=.055*m
    # A single painted landing identifier can be read from the postal skyway.
    mask=Image.new('L',(800,340));d=ImageDraw.Draw(mask)
    faces=['/System/Library/Fonts/Supplemental/Arial Narrow Bold.ttf','/System/Library/Fonts/Supplemental/Arial Bold.ttf','/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf']
    fontfile=next((f for f in faces if Path(f).is_file()),None)
    def font(n):return ImageFont.truetype(fontfile,n) if fontfile else ImageFont.load_default(n)
    d.text((380,153),'07',font=font(256),anchor='mm',fill=226,stroke_width=0)
    d.text((392,292),'MERIDIAN   AIR   POST',font=font(34),anchor='mm',fill=215)
    for dy in [0,29,58]:
        d.polygon([(13+dy,82+dy),(240,114+dy),(228-dy*.60,132+dy)],fill=202)
        d.polygon([(788-dy,82+dy),(555,114+dy),(567+dy*.60,132+dy)],fill=202)
    u=(z+5.68)/4.85+.5;v=.5-(x+24.62)/2.05
    ink=map_coordinates(np.asarray(mask,float)/255,[v*(mask.height-1),u*(mask.width-1)],order=1,mode='constant',cval=0)
    visible=ink*np.clip(.75+.17*cloud+.13*nick,0,1)*(1-.7*joint)
    rgb+=(np.array([191,177,143])+nick[...,None]*2.-rgb)*visible[...,None]
    rough+=.09*visible
    height=.0045*np.clip(ds/.042,0,1) - .002*joint + nick*.00014
    dz,dx=np.gradient(height,8/h,18/w)
    finish=np.dstack([.5-dx,.5-dz,np.clip(rough,.36,.91),np.full((h,w),.14)])
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(out/'sorting_deck.jpg',quality=92,subsampling=0)
    Image.fromarray(np.uint8(np.clip(finish,0,1)*255+.5)).save(out/'sorting_deck_finish.png',optimize=True)

if __name__=='__main__':bake(*map(Path,sys.argv[1:]))
