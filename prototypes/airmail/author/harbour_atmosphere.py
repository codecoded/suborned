"""Bake Harbour's static daylight from the source HDR and the street lighting recipe."""

import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image


GAME = Path(__file__).resolve().parents[1] / "game"
UNITY_SKY = GAME.parents[2] / "unity/Assets/Suborned/OldTownArt/DecoKit/Textures/Sky"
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

def cirrus(bearing, altitude):
    # Same rotated cloud plane and noise channels as Unity's DK_SpaceSky.
    # Filtering this once on the Studio leaves the browser one panorama lookup.
    src = np.asarray(Image.open(UNITY_SKY / "DK_Sky_Noise.png").convert("RGBA"))
    def channel(x,z,ch):
        xx,zz=(x%1)*src.shape[1],(z%1)*src.shape[0]
        ix,iz=xx.astype(int),zz.astype(int)
        a,b=xx-ix,zz-iz
        jx,jz=(ix+1)%src.shape[1],(iz+1)%src.shape[0]
        return ((1-b)*(src[iz,ix,ch]*(1-a)+src[iz,jx,ch]*a)+
                b*(src[jz,ix,ch]*(1-a)+src[jz,jx,ch]*a))/255
    y=np.sin(altitude)
    scale=.80*np.cos(altitude)/(.12+np.maximum(y,0))
    x,z=scale*np.sin(bearing),-scale*np.cos(bearing)
    u=(np.cos(.6)*x-np.sin(.6)*z)/2.5
    v=np.sin(.6)*x+np.cos(.6)*z
    lo=channel(u*.35,v*.35,0)
    warp_u=(channel(u*.9,v*.9,1)-.5)*1.8
    warp_v=(channel(u*.9,v*.9,2)-.5)*1.8
    streak=channel(.6*u+.35*warp_u,2.4*v+.35*warp_v,3)
    fine=channel(2*u+warp_u,7*v+warp_v,2)
    return np.clip((lo-.58)*3,0,1)*streak*(.6+.8*fine)*smoothstep(.015,.2,y)*(1-smoothstep(.75,1,y))


def daylight_panorama(photo, sun):
    source_h, source_w = photo.shape[:2]
    height, width = 1024, 2048
    rows, cols = np.indices((height, width))
    bearing = (cols + 0.5) * (2 * np.pi / width)
    altitude = np.pi * (0.5 - (rows + 0.5) / height)
    sun_bearing = np.pi - np.deg2rad(sun["heading"])
    sun_altitude = np.deg2rad(sun["elevation"])
    y = np.sin(altitude)
    to_sun = np.cos(altitude) * np.cos(sun_altitude) * np.cos(bearing - sun_bearing)
    sunward = np.maximum(0, to_sun + y * np.sin(sun_altitude))[..., None]
    horizon = np.array([.877, .891, .897]) + sunward**3 * [.064,.032,-.010]
    zenith = np.array([.25,.53,.83])
    air = zenith + (horizon - zenith) * np.exp2(-6.6 * np.maximum(y, 0))[..., None]

    # Sample the photographed clouds with the solar disc on the same bearing and
    # elevation as the light that casts the shadows. Preserve the horizon and poles.
    source_altitude = np.arctan2(np.sin(altitude) * np.tan(SOURCE_SUN[1]),
                                 np.cos(altitude) * np.tan(sun_altitude))
    u = ((cols+.5)/width+(SOURCE_SUN[0]-sun_bearing)/(2*np.pi))*source_w-.5
    v = np.clip((0.5-source_altitude/np.pi)*source_h-.5,0,source_h-1)
    left, top = np.floor(u).astype(int), np.floor(v).astype(int)
    s, t = (u - left)[..., None], (v - top)[..., None]
    right = (left + 1) % source_w
    left %= source_w
    bottom = np.minimum(top + 1, source_h - 1)
    upper = photo[top, left] * (1 - s) + photo[top, right] * s
    lower = photo[bottom, left] * (1 - s) + photo[bottom, right] * s
    cloud = upper * (1 - t) + lower * t
    red, blue = cloud[..., 0], cloud[..., 2]
    coverage = smoothstep(0.36, 0.84, red / np.maximum(blue, 0.08))
    coverage *= smoothstep(0.05, 0.55, red) * smoothstep(0.008, 0.08, y)
    coverage *= .66
    veil = cirrus(bearing,altitude)*.68
    coverage += (1-coverage)*veil
    pearl = np.array([.77, .83, .92]) + (red / (red + .58))[..., None] * [.42, .33, .15]
    sky = air + (pearl - air) * coverage[..., None] + sunward**18 * [0.29, 0.19, 0.10]
    # The Unity horizon painting encodes its own feathered base. Resample it
    # directly into the daylight on both sides of the world seam, in the colour
    # of the air at its longitude. This costs no extra sky sample at runtime.
    strip = Image.open(UNITY_SKY / "DK_Skyline_Far.png").convert("RGBA")
    band_height = (np.rad2deg(altitude)+.75)/9.4
    for row in np.flatnonzero((band_height[:,0]>=0) & (band_height[:,0]<=1)):
        sy = int((1-band_height[row,0])*(strip.height-1))
        samples = strip.crop((0,sy,strip.width,sy+1)).resize((width,1),Image.Resampling.LANCZOS)
        ink = np.roll(np.asarray(samples,dtype=float)[0]/255, width//4,axis=0)
        silhouette = horizon[row]*((.87*ink[:,:3]+.055)*[.91,.96,1.015])
        # The bottom rows in the Unity texture are one continuous grey strip.
        # Let the low buildings disappear into the marine air below the spires.
        footing = smoothstep(.003,.033,y[row,0])
        sky[row] += (silhouette-sky[row])*ink[:,3:4]*(.72*footing)
    # Dither by half a code value to avoid visible 8-bit steps across clear sky.
    noise = np.random.default_rng(398).uniform(-0.5, 0.5, (height, width, 1))
    rgb = np.uint8(np.rint(np.clip(255 * sky / ENCODING_RANGE + noise, 0, 255)))
    # Air and clouds occupy different depths. An opaque foreground cloud should
    # cover the distant planet even where the two have similar brightness.
    return np.dstack((rgb, np.uint8(np.rint(255*coverage))))


if __name__ == "__main__":
    records = GAME / "records"
    recipe = json.loads((records / "harbour_floor_light.json").read_text())
    sky = daylight_panorama(read_sky(GAME / "assets/sky.hdr"), recipe["sun"])
    Image.fromarray(sky).save(records / "harbour_atmosphere.png", optimize=True)
