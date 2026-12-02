"""Pack the four ImageGen contact transfers from the 396 Harbour wall study."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps


def pack(source, target):
    with Image.open(source) as image:
        sheet = image.convert("L")
    atlas = Image.new("L", (256, 128))
    w, h = sheet.width // 2, sheet.height // 2
    for i in range(4):
        x, y = i % 2 * w, i // 2 * h
        cell = np.asarray(sheet.crop((x, y, x + w, y + h)), dtype=float)
        # Remove the scanner floor and keep each mark's powder, gaps and soft tail.
        white = np.percentile(cell[cell > 12], 99)
        ink = np.clip((cell - 6) / (white - 6), 0, 1) ** .82
        tile = Image.fromarray(np.uint8(ink * 255))
        tile = ImageOps.contain(tile.crop(tile.getbbox()), (112, 48), Image.Resampling.LANCZOS)
        atlas.paste(tile, (i % 2 * 128 + (128 - tile.width) // 2,
                           i // 2 * 64 + (64 - tile.height) // 2))
    atlas.save(target, optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    args = parser.parse_args()
    pack(args.source, args.target)
