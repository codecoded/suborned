"""Cut the Harbour pier stone and metal from the approved quarry and workshop swatches.

Run with uv run --script prototypes/airmail/author/pier_shoe_stock.py.
The cobalt and brass both wrap through their gutters at the back of the pier.
"""
# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "pillow", "scipy"]
# ///
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from harbour_stock import cut, SPAN

RECORDS = Path(__file__).resolve().parents[1] / "game/records"
GUTTER = 6
SHEET = (1024, 512)


def tint(rgb, change, weights):
    return np.array(rgb) + change[..., None] * np.array(weights)


def wrapped_stock(name, x, y, across, rise, key):
    # A whole number of swatch periods in each direction closes the cylinder.
    # Coprime windings give one continuous cut without duplicating a prominent vein.
    span = SPAN[name]
    length = np.hypot(across, rise)
    u = x * across * span - y * rise / length
    v = x * rise * span + y * across / length
    return cut(name, u, v, span * length / x.shape[1], key=key)


def skirt(w, h):
    y, x = np.mgrid[:h, :w] + .5
    stone = wrapped_stock("verde", x/w, y*1.55/h, 3, 1, 16)
    fleck = wrapped_stock("basalt", x/w, y*1.55/h, 5, -1, 4)
    warm = np.clip((stone-.31)*1.35, 0, 1)
    colour = tint([34, 50, 86], stone, [20, 26, 33])
    colour += fleck[..., None] * [4, 5, 6] + warm[..., None]**1.42 * [64, 57, 39]
    foot = np.exp(-((h-y)/(h*.064))**2)
    colour += (foot*np.clip(.28+fleck, 0, .73))[..., None] * [14, 11, 7]
    return colour, .092*stone + .08*fleck, .27 + .032*fleck + .056*foot


def collar(w, h):
    y, x = np.mgrid[:h, :w] + .5
    metal = wrapped_stock("nickel", x/w, y*.20/h, 10, 1, 2)
    aged = wrapped_stock("basalt", x/w, y*.20/h, 5, 1, 4)
    # The rivets have domed heads, hollows under the rims and a vertical screwdriver slot.
    dx = ((x / w * 12 + .5) % 1 - .5) * w / 12
    dy = (y / h - .54) * 43
    distance = np.hypot(dx, dy)
    head = np.sqrt(np.clip(1 - (distance / 4.15) ** 2, 0, 1))
    rim = np.exp(-((distance - 4.5) / .85) ** 2)
    slot = np.exp(-(dx / .72) ** 2) * np.clip(2.4 - np.abs(dy), 0, 1)
    groove = np.exp(-((y / h - .16) / .032) ** 2) + np.exp(-((y / h - .87) / .026) ** 2)
    relief = .23 * metal + 2.19 * head - .52 * rim - .55 * slot - .39 * groove
    tone = 33 * metal + 9 * aged - 21 * groove - 30 * rim + 21 * head - 35 * slot
    return tint([165, 126, 74], tone, [1., .92, .80]), relief, .31 + .065 * metal + .10 * rim


def brace(w, h):
    y, x = np.mgrid[:h, :w] + .5
    metal = cut("nickel", x * 1.34/w, y * 5/h, 5/h)
    cast = cut("basalt", x * 1.34/w, y * 5/h, 5/h, key=3)
    end = np.minimum(y/h, 1-y/h)
    ferrule = end < .103
    groove = np.exp(-((end-.103)/.007)**2)
    tone = metal*34 + cast*12 + 28*ferrule - 35*groove
    return tint([120, 126, 124], tone, [.94, .96, 1.]), .31*metal + .34*ferrule - .45*groove, .36 + .054*metal


def bake():
    colour_sheet, tooling_sheet = (Image.new("RGB", SHEET) for _ in range(2))
    for make, (y, h) in ((skirt, (0, 320)), (collar, (320, 64)), (brace, (384, 128))):
        iw, ih = SHEET[0]-2*GUTTER, h-2*GUTTER
        colour, relief, roughness = make(ih, iw) if make == brace else make(iw, ih)
        if make == brace:
            colour, relief, roughness = (np.rot90(a, -1) for a in (colour, relief, roughness))
        # Retain the slope across the first/last texel in the mip chain as well as the pigment.
        height = gaussian_filter(relief, .54, mode=("nearest", "wrap"))
        dy = np.gradient(height, axis=0)
        dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*.5
        tooling = np.dstack((.5-dx*.65, .5-dy*.65, roughness)) * 255
        for sheet, pixels in ((colour_sheet, colour), (tooling_sheet, tooling)):
            pixels = np.uint8(np.clip(np.rint(pixels), 0, 255))
            padded = np.pad(pixels, ((0, 0), (GUTTER, GUTTER), (0, 0)), mode="wrap" if make != brace else "edge")
            padded = np.pad(padded, ((GUTTER, GUTTER), (0, 0), (0, 0)), mode="edge")
            sheet.paste(Image.fromarray(padded), (0, y))
    colour_sheet.save(RECORDS/"pier_stock.jpg", quality=94, subsampling=0, optimize=True)
    tooling_sheet.resize((512, 256), Image.Resampling.LANCZOS).save(RECORDS/"pier_tooling.png", optimize=True)


if __name__ == "__main__":
    bake()
