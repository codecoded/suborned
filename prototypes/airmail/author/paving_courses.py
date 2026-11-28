"""Bake four 2.4 m interchangeable stone modules with matching ribbon sockets."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter
from court_masonry import quarry_uv

N = 512
SIZE = 2.4
PIXEL = SIZE / N
COURSES = ("FieldStone", "RibbonStraight", "RibbonReturn", "DoorFan")


def bake(art, out):
    photo = ImageOps.grayscale(Image.open(art / "marble-diff.jpg")).resize((N, N), Image.Resampling.LANCZOS)
    photo = np.asarray(photo, dtype="f")
    grain = (photo - np.median(photo)) / max(photo.std(),1.)
    coord = (np.arange(N, dtype="f") + .5) * PIXEL
    x, y = np.meshgrid(coord, coord)
    row = np.floor(y / .6)
    joint_x = (x + (row % 2) * .60) / 1.2
    distance = np.minimum(abs(joint_x - np.round(joint_x)) * 1.2, abs(y / .6 - np.round(y / .6)) * .6)
    # The stones on the module edges meet on a 3 mm bed, like the internal courses.
    perimeter = np.minimum.reduce((x, y, SIZE - x, SIZE - y))
    distance = np.minimum(distance, perimeter)
    joints = np.exp(-(distance / .011) ** 2)
    sheets = [Image.new("RGB", (N*2, N*2)) for _ in range(3)]
    for i, name in enumerate(COURSES):
        rng = np.random.default_rng(1249 + i)
        keys = np.floor(joint_x).astype('i')*317 + row.astype('i')*941 + i*11
        iz, ix = quarry_uv(joint_x%1., (y/.6)%1., keys, grain.shape)
        g = np.clip(grain[iz,ix],-2.8,2.8)
        mottling = gaussian_filter(rng.normal(size=x.shape), 7, mode="wrap")
        mottling /= mottling.std()
        fleck = rng.normal(0., 1.3, x.shape)
        slab = 3.8 * np.sin(np.floor(joint_x) * 52.1 + row * 8.7 + i * 33.)
        colour = np.array([186., 174., 151.]) + (g*5.1 + mottling*1.4 + fleck + slab)[:, :, None]
        rough = np.clip(.62 + g*.023 + mottling*.013, .44, .72)
        metal = np.zeros_like(x)
        # The straight ribbon exits at each edge midpoint. The quarter-circle
        # turns from the left midpoint to the bottom midpoint at the same width.
        if name == "RibbonStraight":
            d = abs(x - SIZE / 2)
        elif name == "RibbonReturn":
            d = abs(np.hypot(x, SIZE-y) - SIZE / 2)
        elif name == "DoorFan":
            radius = np.hypot(x-SIZE/2, y+SIZE*.09)
            d = abs(radius - 1.35)
        else:
            d = np.full_like(x, 10.)
        body = np.clip((.139 - d) / PIXEL, 0, 1)
        line = np.clip((.019 - abs(d - .205)) / PIXEL, 0, 1)
        for mask, tint, finish in [(body, [98,133,119], .46), (line, [166,147,109], .38)]:
            colour += (np.array(tint) + (g*2.2 + fleck)[:, :, None] - colour) * mask[:, :, None]
            rough += (finish-rough)*mask
        metal += .34*line
        if name == "DoorFan":
            theta = np.arctan2(x-SIZE/2, y+SIZE*.09) / (np.pi / 9)
            cut = np.exp(-(abs(theta-np.round(theta))*radius/.027)**2) * (radius < 1.19)
            colour *= (1.-.19*cut)[:, :, None]
        colour *= (1.-.23*joints)[:, :, None]
        relief = -.0035*joints + .0004*g + .0009*line
        dy, dx = np.gradient(relief, PIXEL)
        normal = np.dstack((-dx, dy, np.ones_like(y)))
        normal /= np.linalg.norm(normal, axis=2, keepdims=True)
        maps = (colour, (normal*.5+.5)*255, np.dstack((1.-.21*joints, rough+.07*joints, metal))*255)
        for target, data in zip(sheets, maps):
            target.paste(Image.fromarray(np.uint8(np.clip(data,0,255))), ((i%2)*N,(i//2)*N))
    sheets[0].save(out/'paving_course.jpg', quality=94, subsampling=0)
    sheets[1].save(out/'paving_course_n.png', optimize=True)
    sheets[2].save(out/'paving_course_orm.png', optimize=True)


if __name__ == "__main__":
    bake(*map(Path, sys.argv[1:]))
