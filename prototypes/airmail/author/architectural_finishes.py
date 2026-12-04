"""Bake the colour, normal and roughness of Harbour's five exterior facing materials."""
from argparse import ArgumentParser
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter

from surface_grain import OVERLAP, join_edge
from wear_transfers import PrintBed
import quarried_surfaces

AUTHOR = Path(__file__).resolve().parent
GAME = AUTHOR.parent / "game/records"
MASTER = AUTHOR / "civic_facing_source.webp"
SIZE, PAD = 1024, 16
# Bounds in the linear data page. The colour page has twice its resolution.
SLOTS = {"stone": (0,0,512,512), "faience": (512,0,512,512), "plaster": (0,512,512,512),
         "enamel": (512,512,512,256), "metal": (512,768,512,256)}
# Width and height of the continuous specimen, in metres. Match the shader.
SPAN = {"stone": (1.66,1.66), "faience": (.79,.79), "plaster": (1.55,1.55),
        "enamel": (.98,.457), "metal": (.60,.28)}
# Neutral reference under diffuse white light. Keep the actual material's spatial colour variation.
REFERENCE = {"stone": (215,200,175), "faience": (235,225,204), "plaster": (226,211,187),
             "enamel": (69,88,126), "metal": (182,180,175)}
RAIN_LOTS = {"stone": (1.60,.72,4,4,39541), "faience": (1.30,.80,3,3,39542),
             "enamel": (1.20,1.36,3,2,39543)}


def prepare(sheet, quarry, steel):
    quarried_surfaces.prepare(quarry)
    quarried_surfaces.build()
    with Image.open(sheet) as source:
        w,h=source.size
        pieces={}
        for name,(col,row) in {"faience":(1,0),"plaster":(0,1),"enamel":(1,1)}.items():
            pieces[name]=source.convert("RGB").crop((col*w//2+5,row*h//2+5,(col+1)*w//2-5,(row+1)*h//2-5))
    for name,path in (("stone",quarry),("metal",steel)):
        with Image.open(path) as source:
            pieces[name]=source.convert("RGB")
    master=Image.new("RGB",(SIZE*2,SIZE*2))
    for name,(x,y,w,h) in SLOTS.items():
        # Keep the two dimensions at the same physical scale; the metal pieces are horizontal cuts.
        size=((w-2*PAD)*2,(h-2*PAD)*2)
        crop=ImageOps.fit(pieces[name],(size[0]+OVERLAP,size[1]+OVERLAP),Image.Resampling.LANCZOS)
        tile=join_edge(np.asarray(crop,dtype=float),size[0]).swapaxes(0,1)
        tile=join_edge(tile,size[1]).swapaxes(0,1)
        master.paste(Image.fromarray(np.uint8(np.rint(tile))),((x+PAD)*2,(y+PAD)*2))
    master.save(MASTER,quality=94,method=6)


def rain_field(name, width, height):
    """The independent alpha mask registers the existing runoff prints to whole masonry courses."""
    if name not in RAIN_LOTS:
        return np.zeros((height,width))
    panel_x,panel_y,cols,rows,seed=RAIN_LOTS[name]
    total=panel_x*cols
    bed=PrintBed((np.arange(width)+.5)*total/width,(np.arange(height)+.5)*panel_y*rows/height)
    field=bed.layer()
    rng=np.random.default_rng(seed)
    for row in range(rows):
        offset=.5*(row%2) if name=="stone" else 0.
        for col in range(cols):
            if rng.random()<.32: continue
            length=panel_y*rng.uniform(.31,.88)
            breadth=panel_x*rng.uniform(.16,.54)
            x=(col+(.06 if col%2 else .89)-offset)*panel_x
            y=(row+1)*panel_y-.011-length*.5
            strength=rng.uniform(.60,1.)
            for shift in (-total,0,total):
                bed.stamp(field,"runoff",(x+shift,y),(breadth,length),strength=strength,invert_y=True)
    return field


def make_tile(name, crop):
    rgb=np.asarray(crop,dtype=float)/255.
    luma=rgb@np.asarray([.24,.64,.12])
    middle=np.median(rgb,axis=(0,1))
    reference=np.asarray(REFERENCE[name])/255.
    low,high=np.percentile(luma,(7,93))
    # Calibrate exposure only once. Real differences between the colour channels survive the bake.
    chroma=rgb-middle-(luma-np.median(luma))[:,:,None]
    figure=(luma-np.median(luma))/max(high-low,.055)
    strength={"stone":.28,"faience":.060,"plaster":.119,"enamel":.142,"metal":.093}[name]
    # A fired ivory glaze hides most of the buff body underneath it.
    colour=reference*(1.+strength*figure[:,:,None])+chroma*(.55 if name=="faience" else 1.08)
    colour=np.uint8(np.rint(colour.clip(.015,.979)*255))
    h,w=luma.shape
    grain=np.asarray(Image.fromarray(figure.astype('f')).resize((w//2,h//2),Image.Resampling.LANCZOS))
    macro=gaussian_filter(grain,6.,mode="wrap")
    fine=grain-gaussian_filter(grain,1.5,mode="wrap")
    mids=grain-macro
    if name=="stone":
        # Fossil colour runs through a honed face; only the pores interrupt its polish.
        pores=np.maximum(-mids-.13,0.)
        height=.00060*fine+.00052*mids-.0011*pores
        rough=.46+.24*pores-.048*macro
    elif name=="faience":
        pits=np.maximum(-mids-.17,0.)
        height=.00023*mids-.00065*pits
        rough=.202+.21*pits+.032*mids
    elif name=="plaster":
        height=.00150*mids+.0029*macro+.00085*fine
        rough=.69+.096*mids+.055*macro
    elif name=="enamel":
        height=.00045*mids+.00050*fine
        rough=.249+.105*mids+.045*macro
    else:
        height=.00022*fine+.00016*mids
        rough=.32+.12*mids
    width,height_metres=SPAN[name]
    du=(np.roll(height,1,1)-np.roll(height,-1,1))*(w//2)/(2.*width)
    dv=(np.roll(height,1,0)-np.roll(height,-1,0))*(h//2)/(2.*height_metres)
    inv=.5/np.sqrt(1.+du*du+dv*dv)
    channels=np.dstack((.5+du*inv,.5+dv*inv,rough.clip(.13,.90),rain_field(name,w//2,h//2)))
    return colour,np.uint8(np.rint(channels*255))


def build():
    colours=Image.new("RGB",(2*SIZE,2*SIZE))
    data=Image.new("RGBA",(SIZE,SIZE))
    with Image.open(MASTER) as stock:
        for name,(x,y,w,h) in SLOTS.items():
            rect=((x+PAD)*2,(y+PAD)*2,(x+w-PAD)*2,(y+h-PAD)*2)
            face = quarried_surfaces.specimen(0) if name == "stone" else stock.crop(rect)
            colour,channels=make_tile(name,face)
            for page,arr,scale in ((colours,colour,2),(data,channels,1)):
                p=PAD*scale
                padded=np.pad(arr,((p,p),(p,p),(0,0)),mode="wrap")
                page.paste(Image.fromarray(padded),(x*scale,y*scale))
    colours.save(GAME/"architectural_colour.jpg",quality=93,subsampling=0,optimize=True)
    data.save(GAME/"architectural_finishes.png",optimize=True)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('--sources',type=Path,nargs=3,metavar=('SWATCH_BOARD','QUARRY','BRUSHED_STEEL'))
    args=cli.parse_args()
    if args.sources: prepare(*args.sources)
    build()
