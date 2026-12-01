"""Bake the Harbour display grade as a lossless 33³ Godot colour cube."""

from pathlib import Path
import numpy as np
from PIL import Image

# Linear sRGB to the cone responses used by OKLab, then to perceptual lightness and chroma.
LMS = np.array(
    [
        [0.4122214708, 0.5363325363, 0.0514459929],
        [0.2119034982, 0.6806995451, 0.1073969566],
        [0.0883024619, 0.2817188376, 0.6299787005],
    ]
)
LAB = np.array(
    [
        [0.2104542553, 0.7936177850, -0.0040720468],
        [1.9779984951, -2.4285922050, 0.4505937099],
        [0.0259040371, 0.7827717662, -0.8086757660],
    ]
)
INV_LAB = np.linalg.inv(LAB)
INV_LMS = np.linalg.inv(LMS)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def linear_rgb(light, a, b, scale):
    lab = np.stack((light, a * scale, b * scale), axis=-1)
    return (lab @ INV_LAB.T) ** 3 @ INV_LMS.T


def bake(dest):
    n = 33
    blue, green, red = np.indices((n, n, n), dtype=float) / (n - 1)
    rgb = np.stack((red, green, blue), axis=-1)
    linear_input = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    lab = np.cbrt(linear_input @ LMS.T) @ LAB.T
    light, a, b = lab.transpose(3, 0, 1, 2)
    chroma = np.hypot(a, b)
    out = np.interp(
        light,
        [0, 0.14, 0.28, 0.44, 0.62, 0.80, 0.92, 1.0],
        [0.008, 0.122, 0.274, 0.455, 0.642, 0.858, 0.958, 0.995],
    )
    # Bring enamel, fabric and pale stone pigments apart in the middle of their range.
    # Saturated sky, pool blue and bright faces retain highlight latitude.
    mid = smooth(0.12, 0.37, light) * (1 - smooth(0.78, 0.975, light))
    vibrance = 1 + (0.055 + 0.37 * (1 - smooth(0.085, 0.215, chroma))) * mid
    a = a * vibrance
    b = b * vibrance
    warm = smooth(0.31, 0.57, light) * (1 - smooth(0.84, 0.98, light))
    shade = smooth(0.07, 0.20, light) * (1 - smooth(0.30, 0.47, light))
    a += 0.009 * warm - 0.0015 * shade
    b += 0.015 * warm - 0.010 * shade
    # Bring out-of-gamut accents back along their original hue at the graded lightness.
    # Clipping channels independently would flatten brass and porcelain edges.
    lo = np.zeros_like(out)
    hi = np.ones_like(out)
    for _ in range(12):
        scale = (lo + hi) / 2
        candidate = linear_rgb(out, a, b, scale)
        fits = np.all((candidate >= 0) & (candidate <= 1), axis=-1)
        lo = np.where(fits, scale, lo)
        hi = np.where(fits, hi, scale)
    linear = linear_rgb(out, a, b, lo)
    srgb = np.where(linear <= 0.0031308, 12.92 * linear, 1.055 * np.maximum(0, linear) ** (1 / 2.4) - 0.055)
    strip = np.moveaxis(srgb, 1, 0).reshape(n, n * n, 3)
    Image.fromarray(np.rint(255 * np.clip(strip, 0, 1)).astype("uint8")).save(dest, optimize=True)


if __name__ == "__main__":
    bake(Path(__file__).resolve().parents[1] / "game/records/harbour_daylight.png")
