"""Prepare the café inlay from Poly Haven's CC0 Smoked Walnut Veneer (2K JPG maps).

python3 cafe_walnut.py <directory of source maps> <Godot records directory>
https://polyhaven.com/a/smoked_walnut_veneer
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

source, dest = map(Path,sys.argv[1:])
def read(name):
    return Image.open(source/("smoked_walnut_veneer_"+name+"_2k.jpg"))

colour, normal, rough = read("diff"),read("nor_gl"),read("rough").convert("L")
atlas = Image.new("RGB",(1024,512))
finish = Image.new("RGB",atlas.size)
# Full-length cuts from four parts of the photographed leaf. Each has registered
# colour, pore normals and roughness, plus four texels of filtering gutter.
for i,top in enumerate([.037,.236,.441,.692]):
    def board(im):
        w,h=im.size
        y=round(top*h)
        crop=im.crop((0,y,w,y+round(w*.20/2.68)))
        return np.asarray(crop.resize((1020,120),Image.Resampling.LANCZOS),dtype="f")/255.
    rgb=board(colour)
    # Anchor the scan's median to oiled dark walnut. Preserve its lighter latewood
    # and darker pores in the daylight grade instead of pushing the red channel.
    stained=np.array([73.,49.,37.])/255.+(rgb-np.array([183.,152.,125.])/255.)*np.array([1.,.94,.87])
    rg=board(normal)[:,:,:2]
    r=np.clip(.20+.45*board(rough),.29,.56)
    for sheet,data in [(atlas,stained),(finish,np.dstack((rg,r)))]:
        with_edges=np.pad(data,((4,4),(2,2),(0,0)),mode="edge")
        sheet.paste(Image.fromarray(np.uint8(np.clip(with_edges*255+.5,0,255))),(0,i*128))
atlas.save(dest/"cafe_walnut.jpg",quality=94,subsampling=0,optimize=True)
finish.save(dest/"cafe_walnut_surface.png",optimize=True)
