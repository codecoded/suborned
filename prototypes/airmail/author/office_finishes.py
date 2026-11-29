"""Build the shared civic architecture colour and relief sheets from the original district finish library."""

import argparse
from io import BytesIO
import json
from pathlib import Path
import struct
import numpy as np
from PIL import Image, ImageOps

cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("art", type=Path, help="the-suborned-store/testbed-art")
args = cli.parse_args()
store = args.art
dest = Path(__file__).resolve().parents[1] / "game/records"
tile = 512
road = store / "district-road"
garden = store / "civic-fountain"


def read(path):
    return (
        Image.open(path).convert("RGB").resize((tile, tile), Image.Resampling.LANCZOS)
    )


def embedded(name):
    with (store / "cafe-3d/cafe-3d.glb").open("rb") as f:
        head = f.read(20)
        g = json.loads(f.read(struct.unpack_from("<I", head, 12)[0]))
        f.read(8)
        start = f.tell()
        img = next(i for i in g["images"] if i["name"] == name)
        v = g["bufferViews"][img["bufferView"]]
        f.seek(start + v.get("byteOffset", 0))
        return read(BytesIO(f.read(v["byteLength"])))


def tint(img, colour, contrast):
    lum = np.asarray(ImageOps.grayscale(img), dtype=float) / 255
    values = np.array(list(bytes.fromhex(colour)), dtype=float)
    return Image.fromarray(
        np.uint8(
            np.clip((1 + (lum - lum.mean()) * contrast)[:, :, None] * values, 0, 255)
        )
    )


stone = read(road / "marble-base-v2.webp")
enamel = read(road / "enamel-base-v1.webp")
metal = read(road / "gold-base-v2.webp")
pearl = read(road / "pearl-base-v1.webp")
ns = read(road / "marble-normal-v2.webp")
ne = read(road / "enamel-normal-v1.webp")
nm = read(road / "gold-normal-v2.webp")
stone_orm = read(road / "marble-orm-v2.webp")
enamel_orm = read(road / "enamel-orm-v1.webp")
metal_orm = read(road / "gold-orm-v2.webp")
front = store / "civic-office"
rows = [
    (tint(stone, "c9bca5", 1.22), ns, stone_orm, 177),
    (tint(enamel, "27655f", 0.65), ne, enamel_orm, 73),
    (tint(metal, "b99860", 0.66), nm, metal_orm, 87),
    (tint(metal, "b2c5cb", 0.42), nm, metal_orm, 52),
    (tint(metal, "584b41", 0.60), nm, metal_orm, 125),
    (tint(pearl, "e5d7bd", 0.45), ne, enamel_orm, 100),
    (tint(enamel, "ded7c6", 0.54), ne, enamel_orm, 94),
    (tint(enamel, "2d454c", 0.32), ne, enamel_orm, 43),
    (read(front / "banner-cloth-base-v1.png"), ns, stone_orm, 176),
    (
        read(store / "cafe-table-set/furniture-base.png"),
        read(store / "cafe-table-set/furniture-normal.png"),
        read(store / "cafe-table-set/furniture-orm.png"),
        153,
    ),
    (embedded("back-wall-v1"), ns, stone_orm, 158),
    (read(front / "roof-panel-base-v1.png"), ne, enamel_orm, 107),
    (tint(pearl, "ffe2a3", 0.18), ne, enamel_orm, 82),
    (tint(stone, "e7dec9", 1.20), ns, stone_orm, 188),
    (
        read(garden / "marble-base.webp"),
        read(garden / "marble-normal.webp"),
        read(garden / "marble-orm.webp"),
        112,
    ),
    (tint(pearl, "378a8d", 0.12), ne, enamel_orm, 43),
]
albedo = Image.new("RGB", (tile * 4, tile * 4))
relief = albedo.copy()
for i, (base, normal, orm, roughness) in enumerate(rows):
    at = ((i % 4) * tile, (i // 4) * tile)
    albedo.paste(base, at)
    rough = np.asarray(orm.getchannel("G"), dtype=float)
    packed = Image.merge(
        "RGB",
        (
            normal.getchannel("R"),
            normal.getchannel("G"),
            Image.fromarray(
                np.uint8(np.clip(roughness + (rough - rough.mean()) * 0.32, 9, 249))
            ),
        ),
    )
    relief.paste(packed, at)
albedo.save(dest / "civic_finishes.jpg", quality=90, subsampling=0, optimize=True)
relief.resize((1024, 1024), Image.Resampling.LANCZOS).save(
    dest / "civic_relief.jpg", quality=87, subsampling=0, optimize=True
)
