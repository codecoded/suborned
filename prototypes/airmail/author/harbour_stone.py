"""Metric stone, cast terrazzo, quarry setts and bronze inserts for Harbour's floor kit."""

from pathlib import Path

import numpy as np
from court_masonry import FACES, bed, courses, herringbone, quarry_uv
from harbour_stock import cut
from PIL import Image

PERIOD = 7.2
# A honed cut is the default for public stone. Exchange Gallery is the visual reference.
SATIN = 0.39
QUARRY_CUTS = {
    # Pigment response and the shallow relief left by finishing this stone.
    "travertine": ((24., 23., 20.), .0010),
    "pool_rose": ((25., 26., 23.), .00065),
    "verde": ((51., 55., 50.), .00035),
    "basalt": ((40., 42., 39.), .0011),
    "rose": ((27., 29., 26.), .0007),
}
# Albedo lots are intentionally related. Quartz content and the block's quarry face
# can change within a course without alternating individual tiles like a checkerboard.
LOTS = {
    # Ten pale cuts and two deeper cuts from the same quarry. A whole slab takes one lot.
    "field": ([
        (207, 193, 174), (202, 186, 167), (204, 190, 175), (197, 182, 165),
        (211, 198, 180), (200, 183, 171), (208, 194, 178), (194, 178, 161),
        (204, 192, 177), (198, 185, 169), (164, 147, 132), (177, 150, 141),
    ], .325),
    "jade": ([(108, 158, 147), (120, 166, 151), (112, 159, 148), (116, 163, 150)], SATIN),
    "rim": ([(182, 176, 164), (190, 184, 171), (177, 171, 160), (185, 178, 166)], .345),
    "porphyry": ([(163, 132, 116), (177, 144, 124), (150, 124, 113), (173, 146, 128)], 0.62),
    "setts": ([(115, 119, 112), (133, 129, 115), (124, 126, 119), (140, 133, 120)], 0.78),
    "gallery": ([(177, 177, 157), (199, 193, 171), (178, 176, 152), (192, 182, 163)], 0.27),
    "verde": ([(84,119,111),(96,132,121),(104,139,127),(90,122,117)], .19),
    "travertine": ([(205,180,147),(215,194,159),(199,174,148),(210,185,157)], SATIN),
    "pool_rose": ([(205,172,158),(215,185,171),(199,166,159),(210,176,169)], SATIN),
    "basalt": ([(88,105,108),(99,112,113),(103,119,121),(89,102,105)], SATIN),
    "rose": ([(173,128,117),(164,124,116),(182,137,124),(174,134,121)], SATIN),
}


def band(distance, half_width, pixel):
    return np.clip(0.5 + (half_width - abs(distance)) / pixel, 0.0, 1.0)


def inside(distance, pixel):
    return np.clip(0.5 - distance / pixel, 0.0, 1.0)


def rect(x, z, bounds, radius=0.0):
    left, top, w, h = bounds
    dx = abs(x - left - w * 0.5) - w * 0.5 + radius
    dz = abs(z - top - h * 0.5) - h * 0.5 + radius
    return np.hypot(np.maximum(dx, 0.0), np.maximum(dz, 0.0)) + np.minimum(np.maximum(dx, dz), 0.0) - radius


def limestone_uv(u, v, key, size):
    # Square crops inside photographed quarry faces. Quarter-turn individual cuts so
    # mineral pockets stop at the joint and the course has no continuous grain.
    face = FACES[key % len(FACES)]
    h, w = size
    span = np.minimum((face[..., 2] - face[..., 0]) * w, (face[..., 3] - face[..., 1]) * h)
    turn = (key // 7) % 4
    across = np.where(turn % 2 == 0, u, v) - .5
    down = np.where(turn % 2 == 0, v, u) - .5
    ix = (face[..., 0] + face[..., 2]) * .5 * w + np.where(turn >= 2, -across, across) * span
    iz = (face[..., 1] + face[..., 3]) * .5 * h + np.where((turn == 1) | (turn == 2), -down, down) * span
    return iz.astype("i"), ix.astype("i")


def limestone_joint(distance, pixel):
    # Box-filter the full 20 mm joint even when its centre lands between address-map texels.
    width = .020
    return np.clip((.5 * (width + pixel) - distance) / pixel, 0., min(width / pixel, 1.))


class Quarry:
    def __init__(self, art: Path):
        def scan(name):
            value = np.asarray(Image.open(art / name).convert("L"), dtype="f")
            return (value - np.median(value)) / max(value.std(), 1.0)

        self.grain = scan("marble-diff.jpg")
        self.rough = scan("marble-rough.jpg")
        self.terrazzo = scan("terrazzo.jpg")

    def face(self, name, course, pixel):
        u, v, key, side, end = course[:5]
        # Adjacent galleries and streets share a quarry and differ in cut and finish.
        limestone = name in ("field", "rim")
        if name in QUARRY_CUTS:
            stock = "rose" if name == "pool_rose" else name
            grain = cut(stock, u*course.width, v*course.depth, pixel, key, quarter_turns=True)
            rough = -.9*grain
        else:
            cut_uv = limestone_uv if limestone else quarry_uv
            iz, ix = cut_uv(u, v, key, self.grain.shape)
            grain = np.clip(self.grain[iz, ix], -2.7, 2.7)
            iz, ix = cut_uv(u, v, key, self.rough.shape)
            rough = np.clip(self.rough[iz, ix], -2.0, 2.0)
        palette, gloss = LOTS[name]
        key = key.astype("int32")
        scrambled = key * 73 + 11
        lot = ((scrambled ^ (scrambled >> 3)) * 31 % 797) % len(palette)
        sample = np.asarray(palette, dtype="f")[lot]
        if name in ("jade", "gallery"):
            # A cast panel has dispersed aggregate, no stone bedding or veins.
            h, w = self.terrazzo.shape
            chip = self.terrazzo[(v * h * 0.97).astype("i") % h, (u * w * 0.97).astype("i") % w]
            grain = 0.37 * grain + 1.07 * np.clip(chip, -2.6, 2.6)
        seam = np.minimum(side, end)
        if limestone:
            side_fill, end_fill = limestone_joint(side, pixel), limestone_joint(end, pixel)
            joint = side_fill + (1. - side_fill) * end_fill
            arris = band(seam, .028, pixel) * (1. - joint)
            mineral = 8.0 * grain - 2.2 * np.maximum(-grain - .65, 0.)
            colour = sample + (mineral + 3.0 * arris)[..., None]
            mortar = np.array([133., 135., 129.]) + 1.8 * grain[..., None]
            colour += (mortar - colour) * joint[..., None]
            relief = .00040 * grain - .006 * joint - .0016 * arris
            # The dry finish stays above the fountain spray range. Mineral and patch
            # differences soften the reflected sky, while mortar keeps its open grain.
            satin = np.maximum(.315, gloss + .016 * rough + .006 * (lot % 3 - 1))
            roughness = satin + (.70 - satin) * joint
            seal = (.76 if name == "field" else .70) * (1. - joint)
            return colour, relief, roughness, np.zeros_like(seam), seal
        joint = inside(seam - (0.016 if name == "setts" else 0.009), pixel)
        bevel = band(seam - 0.022, 0.023, pixel) * (1.0 - joint)
        tone = 5.3 * grain - 42.0 * joint + 3.4 * bevel
        colour = sample + tone[..., None]
        polished = name == "jade"
        depth = .00018 if polished else .00085
        if name in QUARRY_CUTS:
            pigment, depth = QUARRY_CUTS[name]
            colour += (grain*(1.-joint))[...,None]*np.asarray(pigment)
        relief = np.clip(grain * depth, -0.002, 0.002) - 0.007 * joint
        seal = {"jade":.58,"verde":.94,"gallery":.77,"rose":.61,
                "travertine":.54,"pool_rose":.54,"basalt":.65}.get(name,0.) * (1.-joint)
        microsurface = gloss + rough * (.017 if polished else .040) + (.32 if polished else .17) * joint
        return colour, relief, np.clip(microsurface,.085,.92), np.zeros_like(seam), seal


def bond(name, x, z):
    if name == "field":
        # Six aligned 1.2 m limestone squares span one Harbour repeat in either direction.
        return courses(x, z, 1.20, 1.20, 0.0)
    if name == "porphyry":
        return herringbone(x, z, 0.40)
    if name == "setts":
        return courses(z, x, 0.80, 0.40)
    if name == "gallery":
        return courses(x, z, 1.80, 1.20, 0.0)
    if name == "jade":
        return courses(x, z, 1.8, 1.8, 0.0)
    return courses(x, z, 1.20, 0.60)


class Surface:
    """Composite cut pieces before baking. All thicknesses, joint depths and cuts are metres."""

    def __init__(self, quarry, x, z, pixel, base="field"):
        self.x, self.z, self.pixel, self.quarry = x, z, pixel, quarry
        self.colour, self.height, self.rough, self.metal, self.seal = quarry.face(base, bond(base, x, z), pixel)

    def place(self, weight, name, cut=None):
        hit = weight > 0.0
        if not np.any(hit):
            return
        x, z = self.x[hit], self.z[hit]
        course = (cut or (lambda x, z: bond(name, x, z)))(x, z)
        self.blend(weight, hit, self.quarry.face(name, course, self.pixel))

    def blend(self, weight, hit, channels):
        w = weight[hit]
        for dst, src in zip((self.colour, self.height, self.rough, self.metal, self.seal), channels):
            a = w[:, None] if dst.ndim == 3 else w
            dst[hit] += (src - dst[hit]) * a

    def insert(self, weight, rgb, relief, rough, metal=0.0):
        hit = weight > 0.0
        if np.any(hit):
            self.blend(weight, hit, (np.asarray(rgb), relief, rough, metal, 0.))

    def bronze(self, line, width):
        self.insert(band(line, width * 0.5, self.pixel), (190, 155, 94), 0.001, 0.23, 0.90)

    def patina(self, weight, depth, polish):
        self.colour -= weight[..., None] * np.array([depth, depth * 0.94, depth * 0.78])
        self.rough = np.clip(self.rough + weight * polish, 0.075, 0.94)

    def images(self, wrap=False):
        if wrap:
            dx = (np.roll(self.height, -1, 1) - np.roll(self.height, 1, 1)) / (2 * self.pixel)
            dz = (np.roll(self.height, -1, 0) - np.roll(self.height, 1, 0)) / (2 * self.pixel)
        else:
            dz, dx = np.gradient(self.height, self.pixel)
        # Lower alpha values store polished mineral coverage. The top range is the brass inlay.
        response = self.seal*.56*(1.-self.metal) + self.metal
        finish = np.stack((0.5 - 0.5 * dx, 0.5 - 0.5 * dz, self.rough, response), axis=-1)
        return (
            Image.fromarray(np.uint8(np.clip(self.colour, 0, 255) + 0.0)),
            Image.fromarray(np.uint8(np.clip(finish, 0, 1) * 255 + 0.5), "RGBA"),
        )


def radial_blocks(x, z, centre, inner, width, count):
    dx, dz = x - centre[0], z - centre[1]
    r = np.hypot(dx, dz)
    a = np.arctan2(dz, dx) / (2 * np.pi) % 1.0
    row = np.floor((r - inner) / width)
    sector = a * count + 0.5 * (row % 2)
    return bed(sector % 1.0, (r - inner) / width % 1.0, np.floor(sector), row, 2 * np.pi * r / count, width)
