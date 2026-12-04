"""Prepare the two ImageGen specimens used on the public streets and civic ashlar."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from harbour_stock import seamless

HERE = Path(__file__).resolve().parent
MASTER = HERE / "cut_stone_source.webp"
STOCK = 960
CELL = 512
GUTTER = 16


def prepare(limestone, terrazzo=None):
    master = Image.new("RGB", (2 * STOCK, STOCK))
    for i, path in enumerate((limestone, terrazzo)):
        if path is None:
            face = specimen(i)
        else:
            with Image.open(path) as raw:
                face = seamless(raw.convert("RGB"), STOCK, STOCK)
        master.paste(face, (i * STOCK, 0))
    # Replacing just the architectural quarry must preserve the existing terrazzo.
    master.save(MASTER, quality=96, lossless=terrazzo is None, method=6)


def specimen(index):
    with Image.open(MASTER) as im:
        return im.crop((index * STOCK, 0, (index + 1) * STOCK, STOCK))


def build():
    atlas = Image.new("RGBA", (CELL * 2, CELL))
    for i in range(2):
        texels = CELL - 2 * GUTTER
        rgb = np.asarray(specimen(i).resize((texels, texels), Image.Resampling.LANCZOS))
        luminance = rgb @ np.array([.24, .64, .12]) / 255.
        if i == 0:
            # Dark pores hold a little less polish than the dressed calcite.
            pores = np.maximum(gaussian_filter(luminance, 3, mode="wrap") - luminance, 0.)
            rough = .40 + .80 * pores - .22 * (luminance - np.mean(luminance))
        else:
            # In a ground terrazzo the flush marble chips take a finer polish than the binder.
            marble = np.clip((luminance - .25) / .36, 0., 1.)
            rough = .53 - .23 * marble
        channels = np.dstack((rgb, np.uint8(np.rint(rough.clip(0., 1.) * 255))))
        padded = np.pad(channels, ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0)), mode="wrap")
        atlas.paste(Image.fromarray(padded), (i * CELL, 0))
    atlas.save(HERE.parent / "game/records/cut_stone.png", optimize=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--sources", nargs=2, type=Path, metavar=("LIMESTONE", "TERRAZZO"))
    args = cli.parse_args()
    if args.sources:
        prepare(*args.sources)
    build()
