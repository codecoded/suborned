"""Bake four repeating material swatches. RG store slopes, B reflectance variation and A roughness."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

RECORDS = Path(__file__).resolve().parents[1] / "game/records"
SIZE, BORDER = 224, 16


def field(rng, radius):
    a = gaussian_filter(rng.standard_normal((SIZE, SIZE)), radius, mode="wrap")
    return (a - a.mean()) / max(a.std(), 1e-5)


def pack(height, value, rough):
    dx = (np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1)) * .5
    dy = (np.roll(height, 1, axis=0) - np.roll(height, -1, axis=0)) * .5
    inv = .5 / np.sqrt(1 + dx * dx + dy * dy)
    return np.dstack((.5 + dx * inv, .5 + dy * inv, value, rough))


def canvas(rng):
    y, x = (np.indices((SIZE, SIZE)) + .5) / SIZE
    # Paired warp yarns pass alternately over and under the weft. Slow drift
    # changes yarn width and dye uptake without introducing panel-sized seams.
    u = x * 56 + .07 * np.sin(y * np.pi * 4) + .032 * field(rng, (8, 3))
    v = y * 48 + .06 * np.sin(x * np.pi * 6) + .026 * field(rng, (3, 8))
    warp = .5 + .5 * np.cos(u * np.pi * 2)
    weft = .5 + .5 * np.cos(v * np.pi * 2)
    over = .5 + .5 * np.cos(np.pi * u) * np.cos(np.pi * v)
    yarn = np.maximum(warp * (.55 + .45 * over), weft * (1 - .45 * over))
    slub = .55 * field(rng, (10, 1.3)) + .45 * field(rng, (1.1, 7.5))
    fibre = yarn - yarn.mean()
    value = .50 + .29 * fibre + .032 * slub + .022 * field(rng, 11)
    return pack(1.55 * yarn + .12 * slub, value, .82 - .12 * fibre + .022 * slub)


def coating(rng):
    peel = field(rng, 1.15)
    body = field(rng, 7.5)
    return pack(.49 * peel + .12 * body, .50 + .024 * peel + .022 * body,
                .46 - .044 * peel + .024 * body)


def plaster(rng):
    float_marks = field(rng, (5, 17))
    sand = field(rng, .9)
    pores = np.maximum(0, -sand - 1.15)
    return pack(.46 * sand + .65 * float_marks - .8 * pores,
                .50 + .031 * float_marks + .039 * sand - .061 * pores,
                .71 + .038 * sand + .046 * pores)


def walnut():
    # Registered colour and pore normals from the photographed café walnut.
    # Crossfade the extension of each edge into the start of the same cut.
    def cut(name):
        with Image.open(RECORDS / name) as im:
            patch = im.crop((215, 133, 791, 250)).resize((SIZE + BORDER,) * 2, Image.Resampling.LANCZOS)
            a = np.asarray(patch, dtype=float) / 255
        t = (np.arange(BORDER) / BORDER)[:, None, None]
        t = t * t * (3 - 2 * t)
        for axis in (0, 1):
            a = np.swapaxes(a, 0, axis)
            a[:BORDER] = a[SIZE:] * (1 - t) + a[:BORDER] * t
            a = np.swapaxes(a[:SIZE], 0, axis)
        return a

    colour = cut("cafe_walnut.jpg") @ np.array([.2126, .7152, .0722])
    surface = cut("cafe_walnut_surface.png")
    return np.dstack((surface[:, :, :2], .5 + 1.80 * (colour - colour.mean()), surface[:, :, 2]))


def build():
    rng = np.random.default_rng(392)
    sheet = Image.new("RGBA", (512, 512))
    for i, swatch in enumerate((canvas(rng), coating(rng), plaster(rng), walnut())):
        pixels = np.uint8(np.rint(255 * np.clip(swatch, 0, 1)))
        padded = np.pad(pixels, ((BORDER, BORDER), (BORDER, BORDER), (0, 0)), mode="wrap")
        sheet.paste(Image.fromarray(padded), ((i % 2) * 256, (i // 2) * 256))
    sheet.save(RECORDS / "surface_grain.png", optimize=True)


if __name__ == "__main__":
    build()
