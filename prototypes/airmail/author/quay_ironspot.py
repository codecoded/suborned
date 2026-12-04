"""Prepare the Quay Exchange ironspot clay sample for Godot and Blender.

The ImageGen master covers 65 cm square. RGB is unlit sRGB clay, alpha is
linear glaze roughness. The mesh or shader supplies the panel joints.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter

from surface_grain import OVERLAP, join_edge


def bake(master, destination):
    pixels = 512
    with Image.open(master) as image:
        sample = ImageOps.fit(image.convert("RGB"), (pixels + OVERLAP,) * 2, Image.Resampling.LANCZOS)
    field = join_edge(np.asarray(sample, dtype=float), pixels)
    field = join_edge(field.swapaxes(0, 1), pixels).swapaxes(0, 1)
    # Match the fired body in the court concept. Keep dark inclusions and local
    # hue variation from the specimen when lifting its very dark blue channel.
    colour = field - np.median(field, axis=(0, 1)) + [172, 98, 62]
    value = colour @ np.array([.30, .59, .11])
    pores = np.maximum(gaussian_filter(value, 2, mode="wrap") - value, 0)
    roughness = np.clip(.35 - .0026 * (value - np.median(value)) + .009 * pores, .28, .49)
    packed = np.dstack([colour, 255 * roughness])
    Image.fromarray(np.clip(np.rint(packed), 0, 255).astype("uint8")).save(
        destination, quality=94, method=6, exact=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("master", type=Path)
    parser.add_argument("destination", type=Path, nargs="?",
                        default=Path(__file__).resolve().parents[1] / "game/records/quay_ironspot.webp")
    args = parser.parse_args()
    bake(args.master, args.destination)
