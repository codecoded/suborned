"""Bake the ImageGen material source into Harbour's shared 512px GPU data texture.

Use --sources <four-swatch sheet> <walnut end grain> <awning needlework> for the original
materials and --casting <satin metal> for the canopy. The game imports surface_grain.png.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter

AUTHOR = Path(__file__).resolve().parent
SOURCE = AUTHOR / "harbour_grain_source.webp"
OUTPUT = AUTHOR.parent / "game/records/surface_grain.png"
BORDER, OVERLAP = 16, 22
# Outer rectangles, including the wrapping gutters. Spend more texels on side grain.
LAYOUT = {
    "canvas": (0, 0, 256, 256),
    "casting": (256, 0, 256, 256),
    "walnut": (0, 256, 384, 256),
    "coating": (384, 256, 128, 96),
    "end_grain": (384, 352, 128, 96),
    "hem": (384, 448, 128, 64),
}
# Tone contrast, shallow relief, base roughness, roughness variation.
FINISH = {
    "canvas": (.21, 1.35, .82, .064),
    "casting": (.32, .47, .43, .12),
    "walnut": (.28, .88, .465, .088),
    "coating": (.065, .80, .46, .052),
    "end_grain": (.22, 1.05, .52, .085),
    "hem": (.32, 1.85, .82, .075),
}


def prepare(sheet_path, end_path, cloth_path, casting=None):
    with Image.open(sheet_path) as im, Image.open(end_path) as end, Image.open(cloth_path) as cloth:
        sheet = im.convert("L")
        w, h = sheet.size
        # Exclude the quadrant edges. Preserve photographed pixel proportions on every crop.
        cuts = {}
        for i, name in enumerate(("canvas", "coating", None, "walnut")):
            if name is None:
                continue
            x, y = i % 2 * (w // 2), i // 2 * (h // 2)
            cuts[name] = sheet.crop((x+7, y+7, x+w//2-7, y+h//2-7))
        cuts["end_grain"] = end.convert("L")
        # The two real rows of stitches in the selected ImageGen take are offset
        # toward the selvedge. Centre the crop on them before resizing.
        cloth = cloth.convert("L")
        cw, ch = cloth.size
        cuts["canvas"] = cloth.crop((7, 7, cw-7, round(ch*.495)))
        cuts["hem"] = cloth.crop((7, round(ch*.735), cw-7, round(ch*.928)))
        master = Image.new("L", (1024, 1024))
        cuts["casting"] = casting if casting is not None else existing_cast()
        for name, (x, y, w, h) in LAYOUT.items():
            crop = ImageOps.fit(cuts[name], (2*w, 2*h), Image.Resampling.LANCZOS)
            master.paste(crop, (2*x, 2*y))
        master.save(SOURCE, lossless=True, method=6)


def existing_cast():
    with Image.open(SOURCE) as master:
        return master.crop((512, 0, 1024, 512)).convert("L")


def replace_cast(casting):
    with Image.open(SOURCE) as current:
        master = current.convert("L")
    master.paste(ImageOps.fit(casting, (512, 512), Image.Resampling.LANCZOS), (512, 0))
    master.save(SOURCE, lossless=True, method=6)


def join_edge(patch, width):
    """Quilt consecutive rows along their least visible seam, retaining individual fibres."""
    head, tail = patch[:, :OVERLAP], patch[:, width:width+OVERLAP]
    difference = head - tail
    cost = difference**2 + .18*np.gradient(difference, axis=1)**2
    if patch.ndim == 3:
        cost = cost.mean(axis=2)
    # Leave both tips of the overlap intact. The seam may move one pixel per row.
    costs = cost[:, 3:-3].copy()
    height, span = costs.shape
    parents = np.zeros((height, span), dtype=np.int8)
    xs = np.arange(span)
    for y in range(1, height):
        previous = np.pad(costs[y-1], 1, constant_values=np.inf)
        paths = np.stack((previous[:-2], previous[1:-1], previous[2:]))
        best = paths.argmin(axis=0)
        parents[y] = best-1
        costs[y] += paths[best, xs]
    seam = np.empty(height, dtype=int)
    seam[-1] = costs[-1].argmin()
    for y in range(height-1, 0, -1):
        seam[y-1] = seam[y]+parents[y, seam[y]]
    mix = np.clip((np.arange(OVERLAP)-seam[:, None]-3+1.5)/3., 0., 1.)
    if patch.ndim == 3:
        mix = mix[:, :, None]
    out = patch[:, :width].copy()
    out[:, :OVERLAP] = head*mix+tail*(1-mix)
    return out


def swatch(source, name):
    x, y, outer_w, outer_h = LAYOUT[name]
    w, h = outer_w-2*BORDER, outer_h-2*BORDER
    rect = (2*x, 2*y, 2*(x+outer_w), 2*(y+outer_h))
    extra_h = 0 if name=="hem" else OVERLAP
    im = ImageOps.fit(source.crop(rect), (w+OVERLAP, h+extra_h), Image.Resampling.LANCZOS)
    patch = np.asarray(im, dtype=np.float64)/255
    tile = join_edge(patch, w)
    if extra_h:
        tile = join_edge(tile.T, h).T
    # Discard a broad illumination bias without erasing the material's own figure.
    slow = gaussian_filter(tile, min(w,h)/6., mode="wrap")
    detail = tile-tile.mean()-.50*(slow-slow.mean())
    low, high = np.percentile(detail, (4, 96))
    detail = np.clip(detail/max(high-low, .015), -1.6, 1.6)
    if name=="canvas":
        detail += .9*(gaussian_filter(detail, 2.7, mode="wrap")-gaussian_filter(detail, 15, mode="wrap"))
    if name=="casting":
        # Keep the bead impressions. The broad clouds in the specimen are studio illumination.
        detail -= .58*gaussian_filter(detail, 3.8, mode="wrap")
    relief = detail-gaussian_filter(detail, 2.8, mode="wrap")
    tone, strength, base_rough, rough_var = FINISH[name]
    height = relief*strength
    dx = (np.roll(height, 1, 1)-np.roll(height, -1, 1))*.5
    dy = (np.roll(height, 1, 0)-np.roll(height, -1, 0))*.5
    inv = .5/np.sqrt(1+dx*dx+dy*dy)
    rough = base_rough-rough_var*relief
    value = .5+tone*(detail-detail.mean())
    # The independent BC3 alpha block preserves the fine tone pattern, including
    # wood grain perpendicular to a highlight. Slopes and roughness are linear data.
    data = np.dstack((.5+dx*inv, .5+dy*inv, rough, value))
    pixels = np.uint8(np.rint(255*np.clip(data, 0, 1)))
    return Image.fromarray(np.pad(pixels, ((BORDER,BORDER),(BORDER,BORDER),(0,0)), mode="wrap"))


def build():
    with Image.open(SOURCE) as master:
        sheet = Image.new("RGBA", (512, 512))
        for name, (x, y, _, _) in LAYOUT.items():
            sheet.paste(swatch(master.convert("L"), name), (x, y))
        sheet.save(OUTPUT, optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", nargs=3, type=Path, metavar=("SHEET", "CROSSCUT", "NEEDLEWORK"))
    parser.add_argument("--casting", type=Path, help="Diffuse cast-aluminium specimen for the canopy")
    args = parser.parse_args()
    cast = None
    if args.casting:
        with Image.open(args.casting) as source:
            cast = source.convert("L")
    if args.sources:
        prepare(*args.sources, casting=cast)
    elif cast is not None:
        replace_cast(cast)
    build()
