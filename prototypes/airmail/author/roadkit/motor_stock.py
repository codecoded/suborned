"""Pack paint, stamped nickel, rubber, fluted optics and upholstery for both street-fleet LODs."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageOps

HERE=Path(__file__).resolve().parent
SIDE, PAD=256, 8
SIZE=SIDE-2*PAD
FILTER=Image.Resampling.LANCZOS


def neutral(image, strength):
    values=np.asarray(ImageOps.grayscale(image),dtype=float)
    field=(values-np.median(values))/max(10.,np.percentile(values,90)-np.percentile(values,10))
    return np.uint8(np.clip(235+strength*field,0,255))


def bake():
    master=Image.open(HERE/'motor_stock.webp').convert('RGB')
    stock=Image.open(HERE.parent/'civic_facing_source.webp').convert('RGB')
    half=master.width//2
    def panel(rect):
        return stock.crop(rect).resize((SIZE,SIZE),FILTER)
    def cut(x,y,inset=3):
        return master.crop((x*half+inset,y*half+inset,(x+1)*half-inset,(y+1)*half-inset)).resize((SIZE,SIZE),FILTER)
    enamel=Image.fromarray(neutral(panel((1056,1056,2016,1504)),8)).convert('RGB')
    nickel=Image.fromarray(neutral(panel((1056,1568,2016,2016)),25)).convert('RGB')
    # Draw door shuts in elevation, with a highlight on only the folded metal lip.
    door=enamel.copy()
    d=ImageDraw.Draw(door)
    for u in (.313,.536,.731):
        x=round(u*SIZE)
        path=[(x+1,49),(x+2,116),(x-1,160),(x-5,171)]
        d.line(path,fill=(168,161,154),width=1)
        d.line([(a+1,b) for a,b in path],fill=(248,241,231),width=1)
    d.line(((.318*SIZE,.716*SIZE),(.708*SIZE,.716*SIZE)),fill=(182,174,163))
    rubber=Image.fromarray(neutral(cut(0,1),28)).convert('RGB')
    hub=cut(0,0,max(3,round(half*.032)))
    lens=cut(1,0)
    leather=cut(1,1)
    # Redistribute the stock contrast for lit optics; the vehicle shader supplies specular.
    lens=ImageOps.colorize(ImageOps.grayscale(lens),(105,105,101),(249,247,226))
    charts=[enamel,door,nickel,rubber,hub,lens,leather,enamel]
    roughness=[.245,.245,.22,.62,.24,.18,.57,.25]
    atlas=Image.new('RGBA',(4*SIDE,2*SIDE))
    for i,im in enumerate(charts):
        colour=np.asarray(im)
        value=np.asarray(im.convert('L'),dtype=float)/255.
        rough=np.clip(roughness[i]+(value.mean()-value)*.19,.13,.78)
        tile=np.dstack((colour,np.uint8(rough*255)))
        atlas.paste(Image.fromarray(np.pad(tile,((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')),(i%4*SIDE,i//4*SIDE))
    atlas.save(HERE.parents[1]/'game/roadkit/motor_finishes.png',optimize=True)


if __name__=='__main__':
    bake()
