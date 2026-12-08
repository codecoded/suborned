"""Bake two registered, repeating Godot atlases from the interior material scans."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image


CELL = 512
GUTTER = 16
FACE = CELL - 2 * GUTTER
OVERLAP = 64
# Name, roughness, roughness variation, relief. Polished aggregate is nearly flush.
FINISHES = [
    ("limestone", .48, .065, .34), ("terrazzo", .38, .075, .085),
    ("enamel", .30, .045, .18), ("plaster", .78, .065, .41),
    ("walnut", .37, .065, .22), ("leather", .51, .085, .48),
    ("brass", .29, .075, .17), ("reeded_glass", .23, .035, .75),
]


def join_edges(image, axis):
    # Crossfade two continuations within the scan. The last texel now adjoins
    # its actual neighbour on the first edge, with no mirroring or hard seam.
    band = np.swapaxes(image, 0, axis)
    t = np.linspace(0, 1, OVERLAP, dtype=np.float32)[:, None, None]
    blend = t * t * (3 - 2 * t)
    tile = band[:FACE].copy()
    tile[:OVERLAP] = band[FACE:FACE + OVERLAP] * (1 - blend) + tile[:OVERLAP] * blend
    return np.swapaxes(tile, 0, axis)


def swatch(sheet, quadrant):
    w, h = sheet.size
    x, y = quadrant % 2 * (w // 2), quadrant // 2 * (h // 2)
    image = sheet.crop((x + 5, y + 5, x + w // 2 - 5, y + h // 2 - 5))
    patch = image.resize((FACE + OVERLAP, FACE + OVERLAP), Image.Resampling.LANCZOS)
    return join_edges(join_edges(np.asarray(patch, dtype=np.float32) / 255, 0), 1)


def response(colour, stock):
    name, roughness, variation, relief = stock
    grey = colour @ np.array([.213, .715, .072], dtype=np.float32)
    heights = (grey - grey.mean()) / max(.035, grey.std())
    if name == "reeded_glass":
        # Form comes from the ribs in this scan. Average along their length
        # so a photographed reflection can never turn into a bump in the pane.
        heights = .92 * heights.mean(axis=0, keepdims=True) + .08 * heights
    slopes = []
    for axis in [1, 0]:
        small = (np.roll(heights, -1, axis) - np.roll(heights, 1, axis)) * .5
        broad = (np.roll(heights, -3, axis) - np.roll(heights, 3, axis)) / 6
        slopes.append(-relief * (.60 * small + .40 * broad))
    x, y = slopes
    unit = np.sqrt(1 + x * x + y * y)
    rough = np.clip(roughness - variation * np.tanh(heights), .13, .92)
    return np.stack((.5 + .5 * x / unit, .5 - .5 * y / unit, rough), axis=-1)


def rgb(array):
    return Image.fromarray(np.uint8(np.clip(array, 0, 1) * 255 + .5))


def bake(architecture, joinery, output, qa):
    sheets = [Image.open(p).convert("RGB") for p in (architecture, joinery)]
    atlases = [Image.new("RGB", (CELL * 4, CELL * 2)) for _ in range(2)]
    output.mkdir(parents=True, exist_ok=True)
    if qa:
        qa.mkdir(parents=True, exist_ok=True)
    for i, stock in enumerate(FINISHES):
        colour = swatch(sheets[i // 4], i % 4)
        finish = response(colour, stock)
        for atlas, data in zip(atlases, (colour, finish)):
            padded = np.pad(data, ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0)), mode="wrap")
            atlas.paste(rgb(padded), (i % 4 * CELL, i // 4 * CELL))
        if qa:
            rgb(colour).save(qa / (stock[0] + ".png"))
    # Lossless source for the linear signal; the colour file is a visually
    # high-quality direct encode. Godot generates mipmaps and platform textures.
    atlases[0].save(output / "interior_albedo.webp", quality=91, method=6)
    response_size = (atlases[1].width // 2, atlases[1].height // 2)
    atlases[1].resize(response_size, Image.Resampling.BOX).save(output / "interior_response.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ["architecture", "joinery", "output"]:
        parser.add_argument(arg, type=Path)
    parser.add_argument("--qa", type=Path)
    args = parser.parse_args()
    bake(args.architecture, args.joinery, args.output, args.qa)
