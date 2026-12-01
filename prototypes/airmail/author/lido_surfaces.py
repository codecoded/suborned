"""Bake periodic sun caustics and an opaque citrus-leaf colour tile for Sunset Lido."""

import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from harbour_stock import seamless

records = Path(__file__).resolve().parents[1] / "game/records"


def caustics():
    size = 512
    y, x = np.mgrid[:size, :size] / size
    rng = np.random.default_rng(381)
    sites = (np.indices((9, 9)).reshape(2, -1).T + rng.uniform(0.14, 0.86, (81, 2))) / 9
    # All warp frequencies are integer cycles across the tile, including at the seam.
    u = x + 0.016 * np.sin(2 * np.pi * (3 * y + x)) + 0.006 * np.sin(2 * np.pi * (6 * x - 4 * y))
    v = y + 0.014 * np.sin(2 * np.pi * (2 * x - 2 * y)) + 0.007 * np.cos(2 * np.pi * (5 * y + x))
    dist = cKDTree(sites, boxsize=1).query(np.stack((u % 1, v % 1), axis=-1), k=2)[0]
    edge = (dist[:, :, 1] - dist[:, :, 0]) * 9
    thread = 0.70 * np.exp(-((edge / 0.037) ** 2)) + 0.30 * np.exp(-((edge / 0.095) ** 2))
    light = 0.65 + 0.35 * np.sin(2 * np.pi * (u + 2 * v)) ** 2
    Image.fromarray(np.uint8(np.clip(thread * light, 0, 1) * 255)).save(records / "lido_caustics.png")


def foliage(source):
    # An off-centre patch wholly inside the shrub avoids the studio background.
    # Quilt a continuous canopy. Each leaf keeps its original growth direction.
    with Image.open(source) as im:
        rgb = im.convert("RGB")
        box = tuple(round(v*s) for v,s in zip((.28,.32,.72,.76), rgb.size*2))
        tile = seamless(rgb.crop(box), 256, 256)
    tile.save(records / "lido_leaves.jpg", quality=92, subsampling=0, optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "shrub", type=Path, help="Art store source-art/DecoKit/Textures/gen/shrub_leaves_v1.png"
    )
    caustics()
    foliage(parser.parse_args().shrub)
