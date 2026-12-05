"""Grade the four optical elements from ImageGen job 424 into the Harbour shot atlas."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("plate", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
plate = Image.open(args.plate).convert("L")
atlas = Image.new("RGBA", (512, 512))
size = 256
y, x = np.mgrid[-1:1:complex(size), -1:1:complex(size)]
r = np.hypot(x, y)
theta = np.arctan2(y, x)


def specimen(col, row):
    w, h = plate.size
    tile = plate.crop((w*col//2, h*row//2, w*(col+1)//2, h*(row+1)//2))
    bounds = tile.point(lambda v: 255 if v > 10 else 0).getbbox()
    crop = tile.crop(bounds).resize((size-16, size-16), Image.Resampling.LANCZOS)
    stamp = Image.new("L", (size, size))
    stamp.paste(crop, (8, 8))
    return np.asarray(stamp, dtype=float)/255


def put(index, values, alpha, stops):
    levels, colors = zip(*stops)
    rgb = np.stack([np.interp(values, levels, [c[k] for c in colors]) for k in range(3)], axis=-1)
    # A transparent gutter protects each tile at oblique angles and lower mips.
    gutter = np.clip((.97-np.maximum(abs(x), abs(y)))*30, 0, 1)
    rgba = np.dstack((rgb, np.clip(alpha*gutter, 0, 1)*255))
    tile = Image.fromarray(rgba.astype("uint8")).resize((128, 128), Image.Resampling.LANCZOS)
    atlas.paste(tile, (index % 4 * 128, index // 4 * 128))


fire = [(0, (167, 55, 13)), (.16, (241, 125, 46)), (.42, (255, 202, 101)), (.68, (255, 239, 183)), (1, (255, 254, 240))]
rival = [(0, (142, 48, 78)), (.19, (230, 97, 114)), (.55, (255, 177, 128)), (1, (255, 246, 215))]
silver = [(0, (83, 112, 131)), (.26, (143, 195, 214)), (.7, (216, 244, 249)), (1, (255, 255, 244))]
pistol, carbine, puff, curl = [specimen(*pos) for pos in [(0, 0), (1, 0), (0, 1), (1, 1)]]
for i, shape, palette in [(0, pistol, fire), (1, carbine, fire), (2, pistol, rival)]:
    put(i, shape, np.clip((shape-.015)*2.25, 0, 1)**.84, palette)

crown = np.exp(-r*r*9) + .44*np.exp(-r*(4.9-2*np.cos(5*theta+.6)-.8*np.sin(3*theta)))
put(3, crown, np.clip(crown*1.65-.02, 0, 1), fire)
u = (x+1)*.5
streak = np.exp(-(y/(.18+.32*u))**2) * u**.57 * np.clip((1-u)*15, 0, 1)
put(4, streak*1.35, streak**.62, fire)
put(5, streak*1.35, streak**.62, rival)
dust = [(0, (112, 100, 95)), (.22, (162, 147, 126)), (.54, (198, 180, 152)), (1, (238, 221, 184))]
smoke = [(0, (93, 98, 104)), (.28, (155, 160, 162)), (.64, (200, 202, 199)), (1, (232, 227, 214))]
cloth = [(0, (75, 73, 83)), (.35, (124, 117, 124)), (1, (194, 181, 168))]
put(6, puff, puff**.65, dust)
put(7, curl*1.55, np.clip(curl*2.15, 0, 1)**.75, smoke)
put(8, puff, puff**.72, cloth)
facet = np.clip(1-np.maximum.reduce([.87*x+.46*y, -.7*x+.68*y, -.86*y-.1*x])*1.9, 0, 1)
relief = np.clip(.54+.24*x-.18*y+.24*(y < .23*x-.11), 0, 1)
edge = np.clip(facet*18, 0, 1)
put(9, relief, edge, dust)
put(10, streak*1.48, np.clip(streak*1.4, 0, 1), fire)
put(11, relief, edge, silver)
star = np.exp(-r*6) + .74*np.exp(-abs(x)*38-abs(y)*4) + .9*np.exp(-abs(y)*36-abs(x)*3.5)
put(12, star*1.3, np.clip(star*1.6-.014, 0, 1), silver)
put(13, relief, edge, cloth)
atlas.save(args.output, optimize=True)
