"""Bake the Harbour plan's pedestrian stone courses, fountain inlays and doorstep wear."""

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter
from terrace_finish import finish_stone

game = Path(__file__).resolve().parents[1] / "game"
plan = json.loads((game / "records/office_precinct.json").read_text())
size = (3264, 2040)
density = 24
rng = random.Random(1947)


def px(x, z):
    return round((x + 104) * density), round((z + 61) * density)


def tiled(asset, tile):
    source = Image.open(game / "assets" / asset).convert("RGB")
    if asset == "paving_course.jpg":
        source = source.crop((0, 0, source.width // 2, source.height // 2))
    source = source.resize((tile, tile), Image.Resampling.LANCZOS)
    result = Image.new("RGB", size)
    for row in range(math.ceil(size[1] / tile)):
        for col in range(-1, math.ceil(size[0] / tile) + 1):
            result.paste(source, (col * tile + row % 2 * tile // 3, row * tile))
    return result


image = tiled("pavement.jpg", 182)
service = tiled("paving_course.jpg", 156)
mask = Image.new("L", size)
m = ImageDraw.Draw(mask)
m.rounded_rectangle([px(-19.4, -47), px(15.9, -24.1)], radius=14, fill=240)
m.rectangle([px(11.9, -25), px(16, -6)], fill=255)
image.paste(service, mask=mask)
draw = ImageDraw.Draw(image, "RGBA")


def line(points, colour, width):
    draw.line(
        [px(*p) for p in points],
        fill=colour,
        width=max(1, round(width * density)),
        joint="curve",
    )


def ellipse(x, z, r, c, outline=False):
    box = [px(x - r, z - r), px(x + r, z + r)]
    if outline:
        draw.ellipse(box, outline=c, width=2)
    else:
        draw.ellipse(box, fill=c)


def arc(x, z, r, lo, hi, colour, width):
    line(
        [
            (x + r * math.cos(math.radians(i)), z + r * math.sin(math.radians(i)))
            for i in range(lo, hi + 1, 2)
        ],
        colour,
        width,
    )


for inset, c in [(0.35, (71, 102, 91, 175)), (0.53, (143, 132, 99, 170))]:
    for x, z, w, h in plan["plots"].values():
        draw.rounded_rectangle(
            [px(x + inset, z + inset), px(x + w - inset, z + h - inset)],
            radius=24,
            outline=c,
            width=3,
        )
for poly in plan["beds"]:
    draw.polygon([px(*p) for p in poly], fill=(90, 110, 76, 235))
fx, fz = plan["fountain"]
for r in [3.82, 4.04, 5.28]:
    ellipse(fx, fz, r, (86, 117, 99, 175), True)
for offset in [-1, 1]:
    for inset in [1.73, 1.96]:
        z = fz + offset * inset
        line(
            [(-72.35, z), (-65.3, z), (-62.8, z + offset * 1.64)],
            (76, 112, 101, 200),
            0.085,
        )
        line(
            [(-52.2, z + offset * 1.64), (-49.7, z), (-33.28, z)],
            (76, 112, 101, 200),
            0.085,
        )
    for radius in [2.72, 2.91]:
        arc(0, -3.5, radius, 25, 155, (73, 115, 98, 195), 0.1)
for r in [2.1, 3.2]:
    arc(10.8, -9, r, 0, 83, (88, 77, 67, 65), 0.16)
for x, z in [(-13.56, -29.5), (-74.3, -15)]:
    line([(x - 0.42, z - 0.84), (x - 0.42, z + 0.84)], (141, 113, 73, 181), 0.11)
contact = Image.new("L", size)
ink = ImageDraw.Draw(contact)
for x, z, w, h in [(-8.5, -24.5, 17, 21), (-18.5, -33.6, 4.9, 8.3)]:
    ink.rounded_rectangle([px(x, z), px(x + w, z + h)], radius=11, fill=58)
ink.ellipse([px(fx - 3.42, fz - 3.42), px(fx + 3.42, fz + 3.42)], fill=70)
image.paste((76, 70, 56), mask=contact.filter(ImageFilter.GaussianBlur(8)))
finish_stone(image, game, plan, px)
