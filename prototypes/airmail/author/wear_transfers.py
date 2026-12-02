"""Print ImageGen wear plates onto measured surfaces during asset authoring."""
import argparse
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

MASTER = Path(__file__).with_name("wear_transfers.webp")
PLATES = ("silt", "heels", "runoff", "salt")
CELL = 320


def prepare(source):
    with Image.open(source) as image:
        grey = image.convert("L")
        w, h = grey.width // 2, grey.height // 2
        master = Image.new("L", (CELL * 2, CELL * 2))
        for i in range(4):
            x, y = i % 2 * w, i // 2 * h
            tile = grey.crop((x, y, x+w, y+h)).resize((CELL, CELL), Image.Resampling.LANCZOS)
            master.paste(tile, (i%2*CELL, i//2*CELL))
        master.save(MASTER, lossless=True, method=6)
    plate.cache_clear()
    ink.cache_clear()


@lru_cache(maxsize=None)
def plate(name):
    heel = name.startswith("heel") and name != "heels"
    i = PLATES.index("heels" if heel else name)
    x, y = i%2*CELL, i//2*CELL
    with Image.open(MASTER) as master:
        tile = master.crop((x,y,x+CELL,y+CELL)).convert("L")
    if heel:
        part = int(name[-1])
        x, y = part%2*CELL//2, part//2*CELL//2
        tile = tile.crop((x,y,x+CELL//2,y+CELL//2))
    # Set a real clear border before reduction. Crop to the physical extents of the deposit.
    pixels = np.asarray(tile, dtype=float)
    coverage = np.clip((pixels-5.)/205., 0., 1.) ** .68
    tile = Image.fromarray(np.uint8(np.rint(coverage*255)))
    return tile.crop(tile.getbbox())


@lru_cache(maxsize=256)
def ink(name, width, height):
    source = plate(name)
    size = min(width, source.width), min(height, source.height)
    data = np.asarray(source.resize(size, Image.Resampling.LANCZOS), dtype=np.float32)/255.
    # A two-texel clear rim keeps the transfer boundary invisible at every rotation.
    return np.pad(data, 2)


class PrintBed:
    """A regularly spaced world-metre grid. Only touch the texels under each mark."""
    def __init__(self, xs, ys):
        self.xs, self.ys = np.asarray(xs), np.asarray(ys)
        self.pitch = min(abs(xs[1]-xs[0]), abs(ys[1]-ys[0]))
        self.shape = (len(ys), len(xs))

    def layer(self):
        return np.zeros(self.shape, dtype=np.float32)

    def window(self, centre, radius):
        x, y = centre
        w, h = radius
        a,b = np.searchsorted(self.xs, (x-w, x+w), side="left")
        c,d = np.searchsorted(self.ys, (y-h, y+h), side="left")
        return (slice(c,d),slice(a,b)), self.xs[None,a:b]-x, self.ys[c:d,None]-y

    def stamp(self, layer, name, centre, size, angle=0., strength=1., invert_y=False):
        """The plate's long axis follows angle in radians. Width and height are metres."""
        w,h = size
        cs,sn = np.cos(angle), np.sin(angle)
        radius = ((abs(cs)*w+abs(sn)*h)*.5, (abs(sn)*w+abs(cs)*h)*.5)
        window,x,y = self.window(centre,radius)
        dest=layer[window]
        if not dest.size:
            return
        u=(x*cs+y*sn)/w+.5
        v=(-x*sn+y*cs)/h
        v=.5-v if invert_y else .5+v
        sample=ink(name,max(3,round(w/self.pitch)),max(3,round(h/self.pitch)))
        # Bilinear lookup against a black border, after filtering at this transfer's texel density.
        iu=np.clip(1.5+u*(sample.shape[1]-4),0.,sample.shape[1]-1.001)
        iv=np.clip(1.5+v*(sample.shape[0]-4),0.,sample.shape[0]-1.001)
        ix,iy=iu.astype(int),iv.astype(int)
        fx,fy=iu-ix,iv-iy
        top=sample[iy,ix]*(1-fx)+sample[iy,ix+1]*fx
        bottom=sample[iy+1,ix]*(1-fx)+sample[iy+1,ix+1]*fx
        opacity = ((1-fy)*top+fy*bottom)*strength
        dest += (1.-dest)*opacity

    def stroke(self, layer, points, radius, opacity):
        """Feather a wheel contact or traffic lane along a surveyed or bent path."""
        for i,(a,b) in enumerate(zip(points,points[1:])):
            delta=b-a
            length2=np.dot(delta,delta)
            if length2<1.e-8:
                continue
            extent=np.abs(delta)*.5+radius+self.pitch
            window,x,y=self.window((a+b)*.5,extent)
            dest=layer[window]
            if not dest.size:
                continue
            x,y=x+delta[0]*.5,y+delta[1]*.5
            t=np.clip((x*delta[0]+y*delta[1])/length2,0.,1.)
            distance=np.hypot(x-delta[0]*t,y-delta[1]*t)
            fill=np.clip(1.-distance/(radius+self.pitch*.5),0.,1.)
            pressure=opacity[i]+t*(opacity[i+1]-opacity[i])
            np.maximum(dest,fill*pressure,out=dest)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    prepare(parser.parse_args().source)
