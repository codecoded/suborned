"""Bake Harbour's static daylight from the source HDR and the street lighting recipe."""

import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image


GAME = Path(__file__).resolve().parents[1] / "game"
SOURCE_SUN = np.deg2rad([214.28, 47.99])
# Store display-referred sky values above white in a lossless RGB8 texture.
# The Compatibility sky shader restores this range before Godot applies exposure.
ENCODING_RANGE = 1.6


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def read_sky(path):
    probe = subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
        "stream=width,height", "-of", "json", str(path),
    ])
    dimensions = json.loads(probe)["streams"][0]
    raw = subprocess.check_output([
        "ffmpeg", "-loglevel", "error", "-i", str(path), "-frames:v", "1",
        "-f", "rawvideo", "-pix_fmt", "gbrpf32le", "pipe:1",
    ])
    planes = np.frombuffer(raw, dtype="<f4").reshape(3, dimensions["height"], dimensions["width"])
    return planes[[2, 0, 1]].transpose(1, 2, 0)


def daylight_panorama(photo, sun):
    height, width = photo.shape[:2]
    rows, cols = np.indices((height, width))
    bearing = (cols + 0.5) * (2 * np.pi / width)
    altitude = np.pi * (0.5 - (rows + 0.5) / height)
    sun_bearing = np.pi - np.deg2rad(sun["heading"])
    sun_altitude = np.deg2rad(sun["elevation"])
    y = np.sin(altitude)
    to_sun = np.cos(altitude) * np.cos(sun_altitude) * np.cos(bearing - sun_bearing)
    sunward = np.maximum(0, to_sun + y * np.sin(sun_altitude))[..., None]
    horizon = np.array([1.00, 1.045, 1.225]) + sunward**2 * [0.23, 0.115, -0.125]
    zenith = np.array([0.285, 0.552, 0.920])
    air = zenith + (horizon - zenith) * np.exp2(-6.6 * np.maximum(y, 0))[..., None]

    # Sample the photographed clouds with the solar disc on the same bearing and
    # elevation as the light that casts the shadows. Preserve the horizon and poles.
    source_altitude = np.arctan2(np.sin(altitude) * np.tan(SOURCE_SUN[1]),
                                 np.cos(altitude) * np.tan(sun_altitude))
    u = cols + (SOURCE_SUN[0] - sun_bearing) * width / (2 * np.pi)
    v = np.clip((0.5 - source_altitude / np.pi) * height - 0.5, 0, height - 1)
    left, top = np.floor(u).astype(int), np.floor(v).astype(int)
    s, t = (u - left)[..., None], (v - top)[..., None]
    right = (left + 1) % width
    left %= width
    bottom = np.minimum(top + 1, height - 1)
    upper = photo[top, left] * (1 - s) + photo[top, right] * s
    lower = photo[bottom, left] * (1 - s) + photo[bottom, right] * s
    cloud = upper * (1 - t) + lower * t
    red, blue = cloud[..., 0], cloud[..., 2]
    coverage = smoothstep(0.36, 0.84, red / np.maximum(blue, 0.08))
    coverage *= smoothstep(0.05, 0.55, red) * smoothstep(0.008, 0.08, y)
    pearl = np.array([0.79, 0.84, 0.98]) + (red / (red + 0.58))[..., None] * [0.52, 0.43, 0.25]
    sky = air + (pearl - air) * coverage[..., None] + sunward**18 * [0.29, 0.19, 0.10]
    # Dither by half a code value to avoid visible 8-bit steps across clear sky.
    noise = np.random.default_rng(398).uniform(-0.5, 0.5, (height, width, 1))
    return np.uint8(np.rint(np.clip(255 * sky / ENCODING_RANGE + noise, 0, 255)))


if __name__ == "__main__":
    records = GAME / "records"
    recipe = json.loads((records / "harbour_floor_light.json").read_text())
    sky = daylight_panorama(read_sky(GAME / "assets/sky.hdr"), recipe["sun"])
    Image.fromarray(sky).save(records / "harbour_atmosphere.png", optimize=True)
