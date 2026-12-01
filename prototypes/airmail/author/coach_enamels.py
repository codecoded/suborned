"""Author the Harbour coachworks paint and material sheets from the city's original finish sources.

uv run --with numpy --with Pillow python coach_enamels.py ~/Projects/the-suborned-store <records>
The panel sheet stores the colour and metal-leaf coverage under a continuous clearcoat.
"""

from pathlib import Path
import argparse
import math
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2048, 544
RESAMPLE = Image.Resampling.LANCZOS


def field(path):
    return Image.open(path).convert("L").resize((W, H), RESAMPLE)


def normalised(image):
    grey = np.asarray(image, dtype=float)
    return np.clip(
        (grey - np.median(grey))
        / max(np.percentile(grey, 93) - np.percentile(grey, 7), 8),
        -1.7,
        1.7,
    )


def tracked(draw, x, y, text, font, ink, tracking, centre=True):
    width = sum(font.getlength(c) for c in text) + tracking * (len(text) - 1)
    x -= width / 2 if centre else 0
    for c in text:
        draw.text((x, y), c, font=font, fill=ink, anchor="ls", stroke_width=0)
        x += font.getlength(c) + tracking


def winged_orbit(draw, x, y, s, ink):
    # Nickel wings, a tilted atomic orbit and a polished four-point star.
    def poly(coords):
        draw.polygon([(x + a * s, y + b * s) for a, b in coords], fill=ink)

    for side in (-1, 1):
        for a, b, reach in [(-15, -8, 92), (-4, 3, 77), (7, 13, 58)]:
            poly(
                [
                    (side * 22, a),
                    (side * reach, a - 6),
                    (side * (reach - 12), b),
                    (side * 23, b),
                ]
            )
    for radius, width in [(26, 2), (19, 2)]:
        draw.ellipse(
            (x - radius * s, y - radius * s, x + radius * s, y + radius * s),
            outline=ink,
            width=round(width * s),
        )
    pts = []
    for t in np.linspace(0, math.tau, 120):
        a, b = 35 * math.cos(t), 9 * math.sin(t)
        pts.append((x + s * (a * 0.912 + b * 0.410), y + s * (-a * 0.410 + b * 0.912)))
    draw.line(pts, fill=ink, width=max(2, round(2 * s)))
    poly([(0, -14), (3, -3), (11, 0), (3, 3), (0, 14), (-3, 3), (-11, 0), (-3, -3)])


def make_sheet(root, out):
    source = root / "source-art/BoardingPavilionB/optimized/material-sources"
    steel = field(root / "source-art/DecoKit/Textures/gen/brushed_steel_v1.png")
    ivory = normalised(field(source / "pearl-base.png"))
    enamel = normalised(field(source / "enamel-base.png"))
    leaf = normalised(field(source / "gold-base.png"))
    rolled = normalised(steel)
    font_dir = Path("/System/Library/Fonts/Supplemental")
    caps = ImageFont.truetype(str(font_dir / "Copperplate.ttc"), 146, index=0)
    small = ImageFont.truetype(str(font_dir / "Futura.ttc"), 32, index=0)
    service_face = ImageFont.truetype(str(font_dir / "GillSans.ttc"), 99, index=0)
    services = json.loads((out / "harbour_plan.json").read_text())["rail"]
    x, y = np.meshgrid((np.arange(W) + 0.5) / W, (np.arange(H) + 0.5) / H)
    sheet = Image.new("RGBA", (1024, 1024))
    for row in range(4):
        # Twin gilt rules and a continuous midnight sill run straight through the cab.
        # The name is signwritten on pearl, once on each side of a coach.
        top = 0.721
        lower = 0.943
        blue = (y > top) & (y < lower)
        mask = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(mask)
        shadow = Image.new("L", (W, H), 0)
        letter = ImageDraw.Draw(shadow)
        if row == 0:
            tracked(letter, W * 0.50, H * 0.558, "HARBOUR", caps, 255, 21)
            tracked(d, W * 0.50, H * 0.551, "HARBOUR", caps, 88, 21)
            tracked(
                d,
                W * 0.50,
                H * 0.873,
                "P A S S E N G E R   R A I L W A Y",
                small,
                255,
                3,
            )
            for pos in [0.158, 0.842]:
                winged_orbit(letter, W * pos, H * 0.456, 0.75, 225)
                winged_orbit(d, W * pos, H * 0.450, 0.75, 182)
        elif row == 1:
            winged_orbit(letter, W * 0.5, H * 0.43, 2.05, 255)
            winged_orbit(d, W * 0.5, H * 0.419, 2.05, 222)
            tracked(
                d, W * 0.50, H * 0.874, "H A R B O U R   D I V I S I O N", small, 255, 3
            )
        elif row == 3:
            blue = np.ones((H, W), dtype=bool)
            for i, line in enumerate(services):
                base = H * i / len(services)
                tracked(
                    d,
                    W * 0.5,
                    base + H * 0.238,
                    line["id"].upper() + "   LINE",
                    service_face,
                    255,
                    18,
                )
        glyph = np.asarray(mask) / 255.0
        gilt = (
            (abs(y - top) < 0.009)
            | (abs(y - top - 0.037) < 0.004)
            | (abs(y - lower) < 0.007)
            | (abs(y - 0.975) < 0.0038)
        )
        if row == 3:
            gilt = np.zeros_like(blue)
        metal = np.maximum(gilt, glyph)
        col = np.where(
            blue[:, :, None],
            np.array([37.0, 54.0, 86.0]),
            np.array([231.0, 212.0, 175.0]),
        )
        patina = np.where(blue, 4.3 * enamel + 2.2 * rolled, 4.9 * ivory + 1.9 * enamel)
        # A subtle rolled edge and a fine flush joint belong to the pressed panel itself.
        col += patina[:, :, None]
        col -= ((abs(y - top + 0.013) < 0.003) | (abs(y - lower - 0.013) < 0.003))[
            :, :, None
        ] * np.array([18.0, 16.0, 13.0])
        for pos in [0.013, 0.987]:
            seam = np.exp(-(((x - pos) / 0.0009) ** 2))
            col -= seam[:, :, None] * np.array([24.0, 22.0, 18.0])
        dark = np.asarray(shadow)[:, :, None] / 255.0
        col = col * (1 - dark) + np.array([38.0, 49.0, 65.0]) * dark
        gold = (
            np.array([224.0, 183.0, 106.0])
            + leaf[:, :, None] * 7.0
            + rolled[:, :, None] * 4.0
        )
        rgb = col * (1 - metal[:, :, None]) + gold * metal[:, :, None]
        # The packed alpha is coverage of the metal inlay, independent of opacity.
        img = Image.fromarray(np.uint8(np.clip(rgb, 0, 255))).resize(
            (1024, 256), RESAMPLE
        )
        img.putalpha(
            Image.fromarray(np.uint8(np.rint(metal * 255))).resize(
                (1024, 256), RESAMPLE
            )
        )
        sheet.paste(img, (0, row * 256))
    sheet.save(out / "skytrain_coachwork.png", optimize=True)
    # Shared greyscale material modulation, with the source roughness of each finish
    # in its own channel. Source maps are archived project PBR assets.
    result = Image.new("RGB", (1024, 256))
    for i, (name, base, rough) in enumerate(
        [
            ("steel", steel, None),
            ("enamel", field(source / "enamel-base.png"), source / "enamel-orm.png"),
            ("gold", field(source / "gold-base.png"), source / "gold-orm.png"),
            ("pearl", field(source / "pearl-base.png"), source / "pearl-orm.png"),
        ]
    ):
        b = base.resize((256, 256), RESAMPLE)
        image = np.asarray(b, dtype=float)
        micro = normalised(b)
        if rough:
            r = np.asarray(
                Image.open(rough).convert("RGB").resize((256, 256), RESAMPLE),
                dtype=float,
            )[:, :, 1]
            r = (r - r.mean()) * 0.8 + 128
        else:
            r = 128 + micro * 19
        coarse = np.asarray(b.filter(ImageFilter.GaussianBlur(7)), dtype=float)
        packed = np.stack(
            (128 + micro * 43, 128 + np.clip(image - coarse, -30, 30) * 2.2, r), axis=-1
        )
        result.paste(Image.fromarray(np.uint8(np.clip(packed, 0, 255))), (256 * i, 0))
    # The exterior die-cast end lid fills the fourth coupon. Four flush fixings
    # and a maker's stamp live entirely in the colour map, even at platform distance.
    brushed = normalised(steel.resize((512, 512), RESAMPLE))
    v, u = np.mgrid[0:512, 0:512] / 511.0
    face = (
        np.array([144.0, 135.0, 121.0])
        + brushed[:, :, None] * 9.0
        + (1 - v[:, :, None]) * 10.0
    )
    panel = Image.fromarray(np.uint8(np.clip(face, 0, 255)))
    die = ImageDraw.Draw(panel)
    inset = (54, 53, 458, 385)
    die.rounded_rectangle(inset, 46, outline=(114, 108, 99), width=2)
    die.rounded_rectangle((55, 55, 457, 386), 45, outline=(175, 165, 148), width=1)
    for x, y in [(86, 87), (426, 87), (86, 349), (426, 349)]:
        die.ellipse((x - 5, y - 5, x + 5, y + 5), fill=(107, 103, 94))
        die.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(165, 155, 140))
        die.line((x - 2, y + 2, x + 2, y - 2), fill=(100, 96, 87), width=2)
    winged_orbit(die, 256, 192, 0.61, (101, 96, 87))
    winged_orbit(die, 256, 193, 0.61, (166, 156, 137))
    lettering = ImageFont.truetype(str(font_dir / "Copperplate.ttc"), 18, index=0)
    tracked(die, 256, 243, "HARBOUR", lettering, (99, 95, 87), 3)
    result.paste(panel.resize((256, 256), RESAMPLE), (768, 0))
    result.save(out / "skytrain_materials.png", optimize=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("art_store", type=Path)
    cli.add_argument("records", type=Path)
    a = cli.parse_args()
    make_sheet(a.art_store, a.records)
