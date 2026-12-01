"""Prepare Harbour's reusable material stock from approved art. These sources stay outside the player."""
import argparse
import base64
import json
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter, map_coordinates

from surface_grain import OVERLAP, join_edge

AUTHOR = Path(__file__).resolve().parent
MASTER = AUTHOR / "harbour_stock.webp"
CELL = 384
# Metres covered by a full swatch in either direction. Rectangular pieces take rectangular cuts.
SPAN = {
    "limestone": 1.35, "porcelain": .76, "enamel": .89,
    "nickel": .58, "travertine": 1.62, "verde": 1.85,
    "basalt": 1.14, "rose": 1.47, "linoleum": .50,
}
NAMES = tuple(SPAN)


def seamless(image, width, height):
    size = (width + OVERLAP, height + OVERLAP)
    # Fit preserves the source aspect ratio. Quilt in colour so the same seam carries all pigments.
    source = np.asarray(ImageOps.fit(image, size, Image.Resampling.LANCZOS), dtype=float)
    patch = join_edge(source, width)
    patch = join_edge(patch.swapaxes(0, 1), height).swapaxes(0, 1)
    return Image.fromarray(np.uint8(np.rint(np.clip(patch, 0, 255))))


def prepare(store, quarry_sheet, lino_image):
    deco = store / "source-art/DecoKit/Textures/gen"
    pavilion = store / "source-art/BoardingPavilionB/optimized/material-sources"
    images = {}
    for name, path in (
        ("limestone", deco / "limestone_polished_v1.png"),
        ("porcelain", deco / "glazed_tile_ivory_v1.png"),
        ("enamel", pavilion / "enamel-base.png"),
        ("nickel", deco / "brushed_steel_v1.png"),
        ("linoleum", lino_image),
    ):
        with Image.open(path) as image:
            images[name] = image.convert("L")
    with Image.open(quarry_sheet) as image:
        quarry = image.convert("L")
        half_x, half_y = quarry.width // 2, quarry.height // 2
        for i, name in enumerate(("travertine", "verde", "basalt", "rose")):
            x, y = i % 2 * half_x, i // 2 * half_y
            images[name] = quarry.crop((x+6, y+6, x+half_x-6, y+half_y-6))
    master = Image.new("L", (3*CELL, 3*CELL))
    for i, name in enumerate(NAMES):
        master.paste(seamless(images[name], CELL, CELL), (i%3*CELL, i//3*CELL))
    master.save(MASTER, lossless=True, method=6)
    field.cache_clear()
    filtered.cache_clear()


@lru_cache(maxsize=None)
def field(name):
    i = NAMES.index(name)
    x, y = i%3*CELL, i//3*CELL
    with Image.open(MASTER) as source:
        values = np.asarray(source.crop((x, y, x+CELL, y+CELL)).convert("L"), dtype=np.float32)
    low, high = np.percentile(values, (5, 95))
    return np.clip((values - np.median(values))/max(high-low, 2.), -1.65, 1.65)


@lru_cache(maxsize=40)
def filtered(name, pitch):
    # Band-limit the stock to the actual output texel footprint before baking a lower-density cut.
    sigma = .45 * pitch * CELL / SPAN[name]
    values = field(name)
    return gaussian_filter(values, sigma, mode="wrap") if sigma > .5 else values


def cut(name, x, y, pitch, key=0, quarter_turns=False):
    """Sample a slab or panel at local x/y metres. Grain ends at its manufactured joint."""
    key = np.asarray(key, dtype=np.int32)
    if quarter_turns:
        turn = key % 4
        u = np.where(turn%2, y, x)
        v = np.where(turn%2, x, y)
        x = np.where(turn >= 2, -u, u)
        y = np.where((turn == 1) | (turn == 2), -v, v)
    density = CELL / SPAN[name]
    u = x*density + (key*73) % CELL
    v = y*density + (key*131) % CELL
    coordinates = np.stack(np.broadcast_arrays(v, u))
    return map_coordinates(filtered(name, pitch), coordinates, order=1, mode="grid-wrap", prefilter=False)


def linoleum(out):
    size = 256
    y, x = np.mgrid[:size, :size] + .5
    pitch = SPAN["linoleum"] / size
    fibre = cut("linoleum", x*pitch, y*pitch, pitch)
    # Light/dark pigment survives BC3 in the independent alpha block. Rolled sheet has shallow relief.
    dx = (np.roll(fibre, 1, 1) - np.roll(fibre, -1, 1)) * .075
    dy = (np.roll(fibre, 1, 0) - np.roll(fibre, -1, 0)) * .075
    roughness = .50 - .046*fibre
    values = np.dstack((.5+dx, .5+dy, roughness, .50+.30*fibre))
    Image.fromarray(np.uint8(np.rint(np.clip(values, 0., 1.)*255))).save(out, optimize=True)


def rail_stock():
    # Small synchronous source for the camera study and its Godot exporter. Both use the same pressings.
    size = (96, 32)
    trims = {"width": size[0], "height": size[1], "pixelsPerMetre": 144}
    y, x = np.mgrid[:size[1]+OVERLAP, :size[0]+OVERLAP] + .5
    pitch = 1 / trims["pixelsPerMetre"]
    for name in ("nickel", "enamel"):
        strip = cut(name, x*pitch, y*pitch, pitch)
        stock = join_edge(join_edge(strip, size[0]).T, size[1]).T
        pixels = np.uint8(np.rint(np.clip(128+96*stock, 0, 255)))
        trims[name] = base64.b64encode(pixels.tobytes()).decode("ascii")
    path = AUTHOR.parents[1]/"camera-court/massing/rail-stock.json"
    path.write_text(json.dumps(trims, indent=2)+"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", nargs=3, type=Path, metavar=("ART_STORE", "QUARRY", "LINO"))
    args = parser.parse_args()
    if args.sources:
        prepare(*args.sources)
    linoleum(AUTHOR.parent/"game/records/civic_linoleum.png")
    rail_stock()
