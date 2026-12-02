"""Size the actual timber, spun brass, nickel and Bakelite samples to the Lyric's fittings."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter

HERE = Path(__file__).resolve().parent
KICK, PULL, BAKELITE, INTARSIA = range(16, 20)
TIMBER = 7

def photo(src, box, size, centre=(.5, .5)):
    return ImageOps.fit(src.crop(box), size, Image.Resampling.LANCZOS, centering=centre)

def plate_heads(colour, relief, roughness):
    """Screw the sheet down at real positions. Every slot has a shallow countersink and a burnished lip."""
    h, w = roughness.shape
    yy, xx = np.mgrid[:h, :w]
    for i, cx in enumerate((.035, .34, .66, .965)):
        for j, cy in enumerate((.087, .913)):
            x, y = xx - cx * (w - 1), yy - cy * (h - 1)
            radius = np.hypot(x, y)
            # A 16 mm slotted head on an 880 mm plate, photographed square on.
            r = w * .010
            rim = np.exp(-((radius - .95*r) / (.22*r))**2)
            cone = np.exp(-((radius - .75*r) / (.20*r))**2)
            angle = .37 + i*.91 - j*1.15
            groove = np.exp(-(np.abs(y*np.cos(angle) + x*np.sin(angle))/(.20*r))**2)
            groove *= np.clip((.80*r-radius)/(.16*r), 0, 1)
            shade = 23*rim - 53*cone - 96*groove
            colour += shade[:, :, None]
            relief += .95*rim - .65*cone - 1.65*groove
            roughness += .14*cone + .24*groove - .12*rim

def sample_joinery(slot, size, master, fan):
    w, h = size
    if slot == TIMBER:
        image = photo(master, (6, 7, 507, 505), size, (.45, .5))
    elif slot == KICK:
        # Keep the complete wear pattern at the bottom. Take height out of the quiet upper stock.
        image = photo(master, (517, 4, 1019, 505), size, (.5, 1.))
    elif slot == PULL:
        image = photo(master, (10, 521, 502, 1012), size)
    elif slot == BAKELITE:
        image = photo(master, (520, 520, 1017, 1018), size)
    else:
        image = ImageOps.fit(fan, size, Image.Resampling.LANCZOS)
    colour = np.array(image, dtype=float)
    luma = np.asarray(image.convert('L'), dtype=float)/255
    # The finish and normal come from the same fibres or abrasion marks as the colour.
    fine = luma - gaussian_filter(luma, 2.2)
    mid = gaussian_filter(luma, 1.1) - gaussian_filter(luma, 11.)
    if slot == KICK:
        brushed = np.abs(mid) + .85*np.abs(fine)
        relief = fine*3.5 + mid*2.3
        roughness = .31 + brushed*1.2 + (.54-luma)*.25
        plate_heads(colour, relief, roughness)
    elif slot == PULL:
        relief = fine*1.15 + mid*.54
        roughness = .26 + (.54-luma)*.48 + np.abs(fine)*.72
    elif slot == BAKELITE:
        colour *= [1.24, 1.14, 1.12]
        relief = fine*.85
        roughness = .26 + .70*np.abs(mid) + .22*np.abs(fine)
    else:
        # Allow the walnut to hold its amber tone under the canopy and keep the grain directional.
        if slot == TIMBER:
            colour = colour*[.85, .93, 1.02]+[3, 3, 4]
        relief = fine*1.9 + mid*.85
        roughness = .41 - (luma-luma.mean())*.34 + np.abs(fine)*.48
    gy, gx = np.gradient(relief)
    packed = np.stack((128-gx*105, 128+gy*105, np.clip(roughness,.14,.72)*255), axis=-1)
    return tuple(Image.fromarray(np.uint8(np.clip(a,0,255))) for a in (colour, packed))
