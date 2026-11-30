"""Pack the testbed marble, ceramic glaze and polished metals into two Godot sheets."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageChops, ImageOps

source, output = map(Path, sys.argv[1:])
tile, guard = 256, 4
inner = tile - 2 * guard


def read(name):
    with Image.open(source / (name + ".webp")) as image:
        image = image.convert("RGB").resize((inner, inner), Image.Resampling.LANCZOS)
    return np.asarray(image)


colour = np.empty((tile * 2, tile * 2, 4), dtype=np.uint8)
relief = np.empty_like(colour)
for index, material in enumerate(("marble", "ceramic", "gold", "silver")):
    polished = material in ("gold", "silver")
    finish = read(("polish" if polished else material) + "-orm")
    if polished:
        tint = (249, 226, 162) if material == "gold" else (245, 245, 245)
        rgb = np.full((inner, inner, 3), tint, dtype=np.uint8)
    else:
        rgb = read(material + "-base")

    normal = read("marble-normal" if material == "marble" else "polish-normal")
    strength = .20 if material == "marble" else .12
    normal_xy = np.rint(128. + (normal[:, :, :2].astype(float) - 128.) * strength).astype(np.uint8)
    roughness = finish[:, :, 1].astype(float)
    if material == "gold":
        roughness *= 2.
    roughness = np.clip(roughness, 0, 255).astype(np.uint8)
    metal = finish[:, :, 2] if polished else np.zeros_like(roughness)
    channels = (
        (colour, np.dstack((rgb, roughness))),
        (relief, np.dstack((normal_xy, finish[:, :, 0], metal))),
    )

    x, y = (index % 2) * tile, (index // 2) * tile
    for atlas, pixels in channels:
        # Wrap the original tile into the gutter so filtering preserves the repeat.
        atlas[y:y + tile, x:x + tile] = np.pad(pixels, ((guard, guard), (guard, guard), (0, 0)), mode="wrap")

Image.fromarray(colour).save(output / "fountain_finishes.png", optimize=True)
Image.fromarray(relief).save(output / "fountain_relief.png", optimize=True)

# Six metres cover three repeats of the original two-metre glass mosaic.
# Its alpha channel stores the distance to the nearest of the twelve jet landings.
size, span, landing_radius = 512, 6., 2.02
with Image.open(source / "pool-mosaic.webp") as original:
    mosaic = ImageOps.flip(original.convert("RGB"))
    mosaic = ImageChops.offset(mosaic, mosaic.width // 2, mosaic.height // 2)
    repeated = np.tile(np.asarray(mosaic), (3, 3, 1))
    pool = Image.fromarray(repeated).resize((size, size), Image.Resampling.LANCZOS)
axis = (np.arange(size) + .5) / size * span - span / 2
x, z = np.meshgrid(axis, axis)
distance = np.full((size, size), 1.5)
for angle in np.arange(12) * np.pi / 6:
    np.minimum(distance, np.hypot(x - landing_radius * np.cos(angle), z - landing_radius * np.sin(angle)), out=distance)
pool.putalpha(Image.fromarray(np.rint(distance / 1.5 * 255).astype(np.uint8)))
pool.save(output / "fountain_mosaic.png", optimize=True)
