"""Bake the colour of the aggregate in Harbour's cast terrazzo from its archived slab."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

from harbour_stock import seamless

RECORDS = Path(__file__).resolve().parents[1] / "game/records"
ARCHIVE = Path.home() / "Projects/the-suborned-store/source-art/DecoKit/Textures/gen/terrazzo_ivory_v1.png"


def cast(path, source=ARCHIVE):
    with Image.open(source) as slab:
        mineral = np.asarray(seamless(slab.convert("RGB"), 512, 512), dtype=np.float32)
    # The game tints the binder to each district. Preserve the original chips' different
    # hues around a neutral average so a polished floor keeps its existing overall colour.
    neutral = mineral - mineral.mean(axis=(0, 1))
    pigment = (129., 130., 128.) + neutral * (.72, .72, .68)
    tile = Image.fromarray(np.uint8(np.rint(np.clip(pigment, 30., 225.))))
    tile.save(path, quality=92, subsampling=0, optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ARCHIVE, help="Ivory terrazzo image from the art store")
    cast(RECORDS / "terrazzo_chips.jpg", parser.parse_args().source)
