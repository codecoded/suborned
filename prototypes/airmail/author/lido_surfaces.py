"""Bake refracted sunlight and an opaque citrus-leaf colour tile for Sunset Lido."""

import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from harbour_stock import seamless

records = Path(__file__).resolve().parents[1] / "game/records"
sunlight = Path(__file__).with_name("lido_water_light.webp")


def caustics(source=None):
    if source:
        with Image.open(source) as image:
            seamless(image.convert("L"), 768, 768).save(sunlight, lossless=True, method=6)
    with Image.open(sunlight) as master:
        capture = np.asarray(master.convert("L").resize((512,512), Image.Resampling.LANCZOS), dtype="f")
    # Keep dim refracted bands between the brighter cusps in the linear light mask.
    dark, crest = np.percentile(capture, (3., 99.7))
    light = np.clip((capture-dark)/(crest-dark), 0., 1.)**.90
    Image.fromarray(np.uint8(np.rint(light * 255))).save(records / "lido_caustics.png", optimize=True)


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
        "shrub", nargs="?", type=Path, help="Art store source-art/DecoKit/Textures/gen/shrub_leaves_v1.png"
    )
    parser.add_argument("--caustic-source", type=Path)
    args = parser.parse_args()
    caustics(args.caustic_source)
    if args.shrub: foliage(args.shrub)
