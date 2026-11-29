"""Lay terrazzo bands into the existing stone courses and bake their local surface response."""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def finish_stone(image, game, plan, px):
    width, height = image.size
    teal = Image.new("L", image.size)
    brass = Image.new("L", image.size)
    stone = ImageDraw.Draw(teal)
    metal = ImageDraw.Draw(brass)
    x0, z0 = plan["fountain"]

    def arc(brush, x, z, radius, a, b, thickness):
        points = [px(x + radius * math.cos(math.radians(i)),
                     z + radius * math.sin(math.radians(i))) for i in range(a, b + 1)]
        brush.line(points, fill=255, width=thickness, joint="curve")

    # Four fan courses between the fountain basin and the curved flower beds.
    for middle in (0, 90, 180, 270):
        arc(stone, x0, z0, 4.55, middle - 27, middle + 27, 8)
        for radius in (4.33, 4.77):
            arc(metal, x0, z0, radius, middle - 27, middle + 27, 2)
        for angle in range(middle - 27, middle + 28, 9):
            a = math.radians(angle)
            metal.line([px(x0 + r * math.cos(a), z0 + r * math.sin(a)) for r in (4.34, 4.76)], fill=255, width=2)
    # The Records threshold ends at the lowest riser. Leave the accessible landing clear.
    for sign in (-1, 1):
        for offset, brush, line_width in ((0.,stone,10), (.29,metal,2)):
            points = [(sign*(v+offset),z) for v,z in [(1.34,-.16),(1.34,.84),(1.45,1.22),
                       (1.70,1.54),(2.26,1.86),(2.82,2.23),(3.05,2.62),(3.05,3.64)]]
            brush.line([px(x,z) for x,z in points], fill=255, width=line_width, joint="curve")

    original = np.asarray(image, dtype=np.float32)
    for mask, tint, amount in [(teal, (.39,.69,.66), .73), (brass, (.96,.74,.42), .74)]:
        weight = np.asarray(mask, dtype=np.float32)[:, :, None] * (amount/255.)
        original *= 1. - weight*(1.-np.asarray(tint, dtype=np.float32))
    image = Image.fromarray(original.astype("uint8"))
    image.save(game/"records/civic_paving.jpg", quality=88, optimize=True)

    size = (width//2,height//2)
    def sample(mask):
        return np.asarray(mask.resize(size, Image.Resampling.LANCZOS), dtype=np.float32)/255.

    # Actual stone joints supply the normal relief. Low-frequency changes in stone colour
    # are neither bumps nor black grout. Recess only the narrow courses and their arrises.
    grey = image.convert("L").resize(size, Image.Resampling.LANCZOS)
    value = np.asarray(grey, dtype=np.float32)/255.
    local = np.asarray(grey.filter(ImageFilter.GaussianBlur(1.5)), dtype=np.float32)/255.
    recess = np.minimum(value-local,0.)
    dz, dx = np.gradient(recess)
    walk = Image.new("L",image.size)
    paths = ImageDraw.Draw(walk)
    for points, span in [([(-74.3,-15),(-68,-15),(-62,-11),(-58,-8.9),(-53,-10.8),(-48,-14),(-34,-14)],32),
                         ([(-19,-14),(-14,-13),(-12,-6),(-9,-.5),(-4,1.5),(0,.68),(0,-3.)],38)]:
        paths.line([px(x,z) for x,z in points], fill=220, width=span, joint="curve")
    polish = sample(walk.filter(ImageFilter.GaussianBlur(19)))
    inlay = sample(teal)
    edge = sample(brass)
    rough = np.clip(.67 + np.minimum(-recess*2.8,.21) - .17*polish - .18*inlay - .28*edge,.30,.92)

    contact = Image.new("L",image.size)
    shade = ImageDraw.Draw(contact)
    for bed in plan["beds"]:
        shade.polygon([px(*p) for p in bed], fill=240)
    def foot(x,z,rx,rz,intensity):
        shade.ellipse([px(x-rx,z-rz),px(x+rx,z+rz)], fill=intensity)
    foot(x0,z0,3.36,3.36,225)
    for x,z in plan["tables"]:
        if x > -74 and z > -12: x += 5.2
        foot(x,z,.64,.59,170)
    for x,z in plan["lamps"]:
        foot(x,z,.25,.25,200)
    for rect in [(-8.5,-24.5,8.5,-3.5),(-18.5,-33.6,-13.6,-25.3)]:
        shade.rectangle([px(*rect[:2]),px(*rect[2:])], fill=220)
    ao = 1. - .20*sample(contact.filter(ImageFilter.GaussianBlur(8))) - .13*sample(contact.filter(ImageFilter.GaussianBlur(24)))
    packed = np.stack((.5-2.2*dx,.5-2.2*dz,rough,ao),axis=-1)
    Image.fromarray(np.rint(np.clip(packed,0.,1.)*255).astype("uint8")).save(game/"records/terrace_finish.png",optimize=True)
