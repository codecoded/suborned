"""Pack photographed pressed glass and spun metal into a shared optical-density / slope map."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'art/luminaire-stock.webp'
OUT=ROOT/'game/records/luminaire_optics.png'
TILE=256
PAD=5


def bake(source):
    image=Image.open(source).convert("L")
    w,h=image.size
    packed=Image.new("RGB",(2*TILE,2*TILE))
    for cell in range(4):
        x,y=cell%2,cell//2
        crop=image.crop((x*w//2,y*h//2,(x+1)*w//2,(y+1)*h//2))
        tone=np.asarray(crop.resize((TILE-2*PAD,)*2,Image.Resampling.LANCZOS),dtype=float)/255
        # Remove broad highlights from the photographed metal. The play camera supplies the reflection.
        if cell>=2:
            tone=tone-gaussian_filter(tone,11)
        if cell==1:
            # Join the first and last reed at a valley so the optic wraps continuously.
            mean=tone.mean(0); a=int(np.argmin(mean[2:19]))+2; b=tone.shape[1]-19+int(np.argmin(mean[-19:-2]))
            tone=np.asarray(Image.fromarray(tone[:,a:b+1].astype("float32")).resize((tone.shape[1],tone.shape[0]),Image.Resampling.BICUBIC))
        lo,hi=np.percentile(tone,(2,98))
        value=np.clip((tone-lo)/max(hi-lo,.003),0,1)
        dy,dx=np.gradient(gaussian_filter(value,.74))
        gain=2.8 if cell<2 else .65
        channels=np.stack((value,.5-gain*dx,.5-gain*dy),axis=2)
        pixels=np.uint8(np.clip(channels,0,1)*255+.5)
        packed.paste(Image.fromarray(np.pad(pixels,((PAD,PAD),(PAD,PAD),(0,0)),mode="edge")),(x*TILE,y*TILE))
    packed.save(OUT,optimize=True)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--source',type=Path,help='Optional full-resolution ImageGen four-up')
    args=cli.parse_args()
    if args.source:
        im=Image.open(args.source).convert('RGB').resize((1024,1024),Image.Resampling.LANCZOS)
        im.save(SOURCE,quality=92,method=6)
    bake(SOURCE)
