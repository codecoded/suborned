"""Bake the Harbour plan's pavements, kerbs, transit rails and flush crossing studs."""

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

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
for road in plan["roads"]:
    for a, b in zip(road["path"], road["path"][1:]):
        if (
            max(a[0], b[0]) < -124
            or min(a[0], b[0]) > 52
            or max(a[1], b[1]) < -81
            or min(a[1], b[1]) > 44
        ):
            continue
        line([a, b], (136, 137, 121, 255), road["width"] + 0.28)
        line([a, b], (83, 88, 86, 255), road["width"])
for x in range(-100, 34, 6):
    line([(x, 12), (x + 1.85, 12)], (204, 193, 157, 187), 0.10)
for x in [-26.5, 22]:
    for z in range(-64, 10, 6):
        if abs(z + 14) > 3 and abs(z - 1.25) > 2:
            line([(x, z), (x, z + 1.8)], (198, 193, 162, 174), 0.10)
for z in [9.78, 11.12]:
    line([(-96, z), (32, z)], (45, 53, 51, 255), 0.16)
    line([(-96, z - 0.035), (32, z - 0.035)], (186, 190, 177, 215), 0.055)
for crossing, half in [(-14, 2.02), (1.25, 1.33)]:
    for sign in [-1, 1]:
        line(
            [(-33.1, crossing + half * sign), (-20, crossing + half * sign)],
            (122, 126, 111, 185),
            0.15,
        )
        for i in range(12):
            x = -32.77 + i * 1.13
            ellipse(x, crossing + half * sign, 0.103, (60, 73, 70, 255))
            ellipse(x, crossing + half * sign, 0.067, (241, 220, 149, 255))
# Oil at the actual tram joint and wear concentrated at the motor bay.
for i in range(7900):
    x, z = rng.uniform(-104, 32), rng.uniform(-61, 24)
    if not ((-33 < x < -20) or 6 < z < 18 or 10.7 < x < 16 and -25 < z < -6):
        continue
    line(
        [(x, z), (x + rng.uniform(0.03, 0.13), z + 0.02)],
        rng.choice([(47, 49, 44, 66), (218, 207, 167, 69)]),
        0.039,
    )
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
image.save(game / "records/civic_paving.jpg", quality=88, optimize=True)
