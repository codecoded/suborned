"""Metric stone, cast terrazzo, quarry setts and bronze inserts for Harbour's floor kit."""

from pathlib import Path

import numpy as np
from court_masonry import bed, courses, herringbone, quarry_uv
from PIL import Image

PERIOD = 7.2
# Albedo lots are intentionally related. Quartz content and the block's quarry face
# can change within a course without alternating individual tiles like a checkerboard.
LOTS = {
    "field": ([(192, 171, 150), (199, 181, 161), (186, 159, 143), (195, 172, 152), (202, 182, 160)], 0.53),
    "jade": ([(135, 155, 141), (142, 159, 145), (133, 150, 139), (137, 154, 142)], 0.35),
    "rim": ([(197, 178, 148), (208, 191, 162), (188, 169, 146), (194, 176, 156)], 0.48),
    "porphyry": ([(163, 132, 116), (177, 144, 124), (150, 124, 113), (173, 146, 128)], 0.62),
    "setts": ([(115, 119, 112), (133, 129, 115), (124, 126, 119), (140, 133, 120)], 0.78),
    "gallery": ([(180, 178, 157), (191, 188, 169), (176, 174, 154), (187, 182, 163)], 0.49),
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


class Quarry:
    def __init__(self, art: Path):
        def scan(name):
            value = np.asarray(Image.open(art / name).convert("L"), dtype="f")
            return (value - np.median(value)) / max(value.std(), 1.0)

        self.grain = scan("marble-diff.jpg")
        self.rough = scan("marble-rough.jpg")
        self.terrazzo = scan("terrazzo.jpg")

    def face(self, name, course, pixel):
        u, v, key, side, end = course
        # Adjacent galleries and streets share a quarry and differ in cut and finish.
        iz, ix = quarry_uv(u, v, key, self.grain.shape)
        grain = np.clip(self.grain[iz, ix], -2.7, 2.7)
        iz, ix = quarry_uv(u, v, key, self.rough.shape)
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
        joint = inside(seam - (0.016 if name == "setts" else 0.009), pixel)
        bevel = band(seam - 0.022, 0.023, pixel) * (1.0 - joint)
        tone = 5.3 * grain - 42.0 * joint + 3.4 * bevel
        colour = sample + tone[..., None]
        relief = np.clip(grain * 0.00085, -0.002, 0.002) - 0.007 * joint
        return colour, relief, np.clip(gloss + rough * 0.04 + 0.17 * joint, 0.24, 0.90), np.zeros_like(seam)


def bond(name, x, z):
    if name == "field":
        # Long sawn flags run from the café towards the civic crossing.
        return courses(x + 0.26, z - 0.42, 2.40, 0.90)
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
        self.colour, self.height, self.rough, self.metal = quarry.face(base, bond(base, x, z), pixel)

    def place(self, weight, name, cut=None):
        hit = weight > 0.0
        if not np.any(hit):
            return
        x, z = self.x[hit], self.z[hit]
        course = (cut or (lambda x, z: bond(name, x, z)))(x, z)
        self.blend(weight, hit, self.quarry.face(name, course, self.pixel))

    def blend(self, weight, hit, channels):
        w = weight[hit]
        for dst, src in zip((self.colour, self.height, self.rough, self.metal), channels):
            a = w[:, None] if dst.ndim == 3 else w
            dst[hit] += (src - dst[hit]) * a

    def insert(self, weight, rgb, relief, rough, metal=0.0):
        hit = weight > 0.0
        if np.any(hit):
            self.blend(weight, hit, (np.asarray(rgb), relief, rough, metal))

    def bronze(self, line, width):
        self.insert(band(line, width * 0.5, self.pixel), (168, 141, 89), 0.001, 0.29, 0.71)

    def patina(self, weight, depth, polish):
        self.colour -= weight[..., None] * np.array([depth, depth * 0.94, depth * 0.78])
        self.rough = np.clip(self.rough + weight * polish, 0.22, 0.94)

    def images(self, wrap=False):
        if wrap:
            dx = (np.roll(self.height, -1, 1) - np.roll(self.height, 1, 1)) / (2 * self.pixel)
            dz = (np.roll(self.height, -1, 0) - np.roll(self.height, 1, 0)) / (2 * self.pixel)
        else:
            dz, dx = np.gradient(self.height, self.pixel)
        finish = np.stack((0.5 - 0.5 * dx, 0.5 - 0.5 * dz, self.rough, self.metal), axis=-1)
        # Alpha is metallic data. Preserve RGB in the many non-metallic pixels.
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
