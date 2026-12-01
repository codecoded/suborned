"""Bake a shared physical-scale façade sheet from the Harbour stone, metal and glaze masters.
Each quadrant repeats independently. RG are surface slopes, B is value and A is roughness.
Wrapped gutters support filtering at bends and along the upper storeys.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

GAME = Path(__file__).resolve().parents[1] / "game"
TILE = 496
GUTTER = 8

def source(name):
    return np.asarray(Image.open(GAME/"assets"/("finish_"+name+".png")).convert("RGBA")
                      .resize((TILE,TILE),Image.Resampling.LANCZOS),dtype=float)/255.

def cloud(rng, size):
    noise=gaussian_filter(rng.normal(size=(TILE,TILE)),size,mode='wrap')
    return noise/max(noise.std(),.001)

def wall_tile(master, kind, rng):
    y,x=np.mgrid[0:TILE,0:TILE]+.5
    # Each 6.4 x 2.88 m limestone repeat contains four courses of sawn ashlar.
    cols,rows=(4,4) if kind=="stone" else (3,3) if kind=="porcelain" else (3,2)
    row=np.floor(y/TILE*rows).astype(int)
    u=x/TILE*cols+(.5*(row%2) if kind=="stone" else 0)
    v=y/TILE*rows
    col=np.floor(u).astype(int)%cols
    u=u%1;v=v%1
    across=np.minimum(u,1-u)*TILE/cols
    upright=np.minimum(v,1-v)*TILE/rows
    edge=np.minimum(across,upright)
    grout=np.exp(-(edge/(1.05 if kind=="stone" else .77))**2)
    bevel=1-np.exp(-(edge/(2.8 if kind=="stone" else 2.05))**2)
    face=rng.uniform(-1.,1.,(rows,cols))[row,col]
    drift=cloud(rng,11.)
    if kind=="stone":
        tone=.52+.76*(master[:,:,2]-.50)+face*.065+.018*drift-.29*grout
        rough=.47+.30*(master[:,:,3]-.5)+face*.025+.22*grout
        height=2.9*bevel+.27*drift
        normal_strength=.6
    elif kind=="porcelain":
        tone=.54+face*.032+.012*drift-.31*grout-.035*(1-bevel)
        rough=.26+.024*drift+.29*grout
        height=3.5*bevel+.38*np.sin(np.pi*u)*np.sin(np.pi*v)
        normal_strength=.07
    else:
        # Rolled steel skins have a shallow crown between the lock seams.
        surface=np.sin(np.pi*u)*np.sin(np.pi*v)
        tone=.49+.032*face+.013*drift+.028*surface-.225*grout
        rough=.215+.020*drift+.21*grout
        height=2.1*bevel+2.7*surface+.31*drift
        normal_strength=.035
    dx=(np.roll(height,1,1)-np.roll(height,-1,1))*.5
    dy=(np.roll(height,1,0)-np.roll(height,-1,0))*.5
    nx=dx+(master[:,:,0]-.5)*normal_strength
    ny=dy+(master[:,:,1]-.5)*normal_strength
    length=np.sqrt(1+nx*nx+ny*ny)
    return np.dstack((.5+nx/length*.5,.5+ny/length*.5,tone,rough))

def build():
    rng=np.random.default_rng(1812)
    stone=source("stone")
    metal=source("metal")
    tiles=[wall_tile(stone,name,rng) for name in ("stone","porcelain","enamel")]+[metal]
    sheet=Image.new("RGBA",(1024,1024))
    for i,tile in enumerate(tiles):
        tile=np.pad(np.uint8(np.rint(np.clip(tile,0,1)*255)),((GUTTER,GUTTER),(GUTTER,GUTTER),(0,0)),mode="wrap")
        sheet.paste(Image.fromarray(tile),((i%2)*512,(i//2)*512))
    sheet.save(GAME/"records/architectural_finishes.png",optimize=True)

if __name__=="__main__": build()
