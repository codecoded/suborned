"""Lay the Harbour floor modules onto the playable massing plan. Run from any directory."""

import json
from pathlib import Path

import numpy as np
from court_masonry import along_return, courses
from harbour_stock import linoleum
from harbour_weather import CivicWear
from harbour_stone import PERIOD, Quarry, Surface, band, inside, radial_blocks, rect
from public_paving import public_charts
from PIL import Image

GAME = Path(__file__).resolve().parents[1] / "game"
DENSITY = 20  # address map pixels/m; the shared mineral tile supplies close detail


def rect_mask(s, bounds, radius=0.0):
    return inside(rect(s.x, s.z, bounds, radius), s.pixel)


def basin(s, centre):
    x, z = s.x - centre[0], s.z - centre[1]
    radius = np.hypot(x, z)
    inner, width = 3.62, 0.58
    s.place(
        inside(radius - inner - width * 2, s.pixel),
        "rim",
        lambda x, z: radial_blocks(x, z, centre, inner, width, 32),
    )
    s.bronze(radius - inner - width * 2 + 0.035, 0.055)
    # Spray soaks the inner course and catches on the downwind flags. The outer stones stay dry.
    angle = np.arctan2(z,x)
    reach = 4.20 + .18*np.sin(3.*angle+.6) + .12*np.sin(7.*angle-1.) + .28*np.cos(angle-.8)
    splash = inside(radius-reach, .38) * (1.-s.metal)
    s.colour *= 1.-splash[...,None]*.21
    s.rough += splash*(.095-s.rough)
    s.seal = np.maximum(s.seal,splash)


def kerbs(s, plots):
    for bounds in plots:
        left, top, w, h = bounds
        if not (s.x.max() >= left and s.x.min() <= left + w and s.z.max() >= top and s.z.min() <= top + h):
            continue
        edge = -rect(s.x, s.z, bounds, 1.30)
        border = inside(-edge, s.pixel) * inside(edge - 0.49, s.pixel)
        if not np.any(border):
            continue

        def curb_cut(x, z, plot=bounds):
            left, top, w, h = plot
            u = along_return(x - left - w * 0.5, z - top - h * 0.5, w * 0.5, h * 0.5, 1.30)
            return courses(u, np.full_like(z, 0.24), 1.05, 0.50)

        s.place(border, "rim", curb_cut)
        s.patina(band(edge - 0.53, 0.034, s.pixel), 27.0, 0.17)
        s.patina(np.exp(-(((edge - 0.70) / 0.24) ** 2)) * inside(-edge, s.pixel), 7.0, 0.045)


def steps(s, terraces):
    for i, t in enumerate(terraces):
        bounds = t["rect"]
        mat = ("rim", "rim", "porphyry", "rim")[i]
        s.place(rect_mask(s, bounds), mat)
        lip = rect(s.x, s.z, bounds)
        s.bronze(lip + 0.34, 0.043)
        for f in t["flights"]:
            tread = 0.43 if i == 1 else 0.36
            cross_x = f["crossX"]

            # The real treads determine the direction and the terminal nosing.
            def cut(xx, zz, flight=f, spacing=tread):
                across, along = (xx, zz) if flight["crossX"] else (zz, xx)
                return courses(
                    across - flight["at"], (along - flight["foot"]) * -flight["sign"], 1.42, spacing, 0.0
                )

            s.place(rect_mask(s, f["area"]), "rim", cut)
            along = (s.z if cross_x else s.x) - f["foot"]
            across = (s.x if cross_x else s.z) - f["at"]
            inside_width = inside(abs(across) - f["span"] * 0.5 + 0.11, s.pixel)
            for offset in (0.13, 0.24):
                strip = band(along - f["sign"] * offset, 0.026, s.pixel) * inside_width
                s.insert(strip, (155, 130, 87), 0.001, 0.46, 0.45)
            if i == 0:
                # A paired terrazzo return opens out from the Records stair, stopping before the kerb.
                travel = along * f["sign"]
                t = np.clip(travel / 2.65, 0.0, 1.0)
                sweep = abs(across) - (1.48 + 0.88 * t * t * (3.0 - 2.0 * t))
                ends = inside(np.maximum(-travel, travel - 2.65), s.pixel)
                s.insert(band(sweep, 0.105, s.pixel) * ends, (124, 149, 133), 0.0, 0.38)
                s.insert(band(sweep - 0.17, 0.026, s.pixel) * ends, (169, 144, 96), 0.001, 0.33, 0.58)


def garden_walk(s, aisle):
    # Match the existing bronze rails and growing bays in the Palm House nave.
    left, centre, length = aisle
    span = rect_mask(s, (left, centre - 2.40, length, 4.80))
    s.place(span, "rim", lambda x, z: courses(x - left, z - centre, 3.06, 1.20, 0.0))
    margin = band(abs(s.z - centre) - 2.16, 0.20, s.pixel) * span
    s.place(margin, "jade", lambda x, z: courses(x - left, z - centre, 0.51, 0.60, 0.0))


def build_tram_inlet(dest):
    # Only ship the channel from the Parcel Court casting kit. One local tile
    # repeats on the two removable covers, independent of the city sheet's scale.
    from paving_cast import Casting, PARTS

    _, _, size, width, depth = PARTS["Channel"]
    casting = Casting(size, width, depth, 814)
    casting.channel()
    colour, normal, orm = casting.images()
    for image, name in [(colour, "tram_inlet.jpg"), (normal, "tram_inlet_normal.png"),
                        (orm.convert("RGB"), "tram_inlet_orm.png")]:
        tile = image.resize((512, 128), Image.Resampling.LANCZOS)
        if name.endswith(".jpg"):
            tile.save(dest / name, quality=93, subsampling=0, optimize=True)
        else:
            tile.save(dest / name, optimize=True)


def service(s, dispatch):
    # Rolled carts use tightly laid setts around Dispatch. The inspection lid serves its feed.
    left, back, width, depth = dispatch
    east = left + width
    bound = (east - 0.70, back - 3.1, 5.55, depth + 5.7)
    edge = rect(s.x, s.z, bound, 0.76)
    s.place(inside(edge, s.pixel), "setts")
    s.place(band(edge - 0.11, 0.115, s.pixel), "rim")
    channel_x = east + 0.38
    spill = np.exp(-(((s.x - channel_x) / 0.45) ** 2)) * rect_mask(s, bound, 0.7)
    s.patina(spill, 19.0, 0.10)


def crossings(s, office):
    for x, z in office["crossings"]:
        sign = -1 if x == -33 else 1
        into = (s.x - x) * sign
        width = 3.8
        landing = inside(np.maximum.reduce((abs(s.z - z) - width / 2, 0.47 - into, into - 1.30)), s.pixel)
        s.place(landing, "rim", lambda x, z: courses(x, z, 0.55, 0.55, 0.0))


def relaid_flags(s, plan, office):
    """Repairs to the lighting and drain runs reuse entire stones on the original 1.2 m grid."""
    cafe=plan["cafe"]
    x,z,w,d=office["plots"]["square"]
    tx,tz,tw,td=plan["ticketHall"]["rect"]
    runs=[
        ((cafe["doorX"]+2.3,cafe["doorZ"]+.70), ((0,0),(1,0),(2,0),(2,1))),
        ((x+.22*w+1.38,z+d-1.50), ((0,0),(1,0),(1,-1),(-1,0))),
        ((tx+tw*.5,tz+td+1.44), ((0,0),(-1,0),(-2,0))),
        ((office["getaway"][0]-1.4,office["getaway"][1]+.6), ((0,0),(0,1),(1,1))),
    ]
    for start,patch in runs:
        origin=np.floor(np.array(start)/1.2)*1.2
        for i,(col,row) in enumerate(patch):
            x,z=origin+1.2*np.array([col,row])
            keep=(s.x>=x)&(s.x<x+1.2)&(s.z>=z)&(s.z<z+1.2)
            if not np.any(keep):
                continue
            u,v=(s.x[keep]-x)/1.2,(s.z[keep]-z)/1.2
            # Cooler reclaimed limestone in the trench, with a split corner re-pointed by hand.
            old=s.colour[keep]
            lot=np.array([(102,100,89),(132,127,110),(112,108,96),(122,112,101)])[i]
            pigment=old*.57+lot*.43
            rough=s.rough[keep]+.114
            if i in (0,2):
                fracture=v+.69*u-.38+.032*np.sin(12.*u)+.016*np.sin(33.*u)
                seam=np.maximum(0.,1.-abs(fracture)/.044)
                pigment+=(fracture<0.)[:,None]*np.array([8.,6.,3.])-seam[:,None]*55.
                rough+=.14*seam
                s.height[keep]-=.0034*seam
            s.colour[keep]=pigment
            s.rough[keep]=rough
            s.seal[keep]*=.68


def build_city(quarry, plan, office, dest):
    x0, z0, w, h = plan["paving"]["bounds"]
    width, height = int(w * DENSITY), int(h * DENSITY)
    colour = Image.new("RGB", (width, height))
    finish = Image.new("RGBA", (width, height))
    u = x0 + (np.arange(width, dtype="f") + 0.5) / DENSITY
    zs = z0 + (np.arange(height, dtype="f") + .5) / DENSITY
    wear = CivicWear(u, zs, plan, office)
    dispatch = next(m["rect"] for m in plan["masses"] if m["id"] == "dispatch")
    # One row of overlap gives both sides of each strip the same normal derivative.
    for row in range(0, height, 96):
        end = min(row + 96, height)
        start0, end0 = max(row - 1, 0), min(end + 1, height)
        v = zs[start0:end0]
        x, z = np.meshgrid(u, v)
        s = Surface(quarry, x, z, 1.0 / DENSITY)
        relaid_flags(s, plan, office)
        basin(s, office["fountain"])
        steps(s, plan["terraces"])
        garden_walk(s, plan["paving"]["cropAisle"])
        service(s, dispatch)
        kerbs(s, plan["paving"]["plots"])
        crossings(s, office)
        # Two replacement stones where the dispatch trolley turns onto the yard.
        for bx, bz in [(-12.4, -24.8), (-11.54, -24.8)]:
            patch = (bx, bz, 0.84, 0.62)
            s.place(
                rect_mask(s, patch), "rim", lambda x, z, ox=bx, oz=bz: courses(x - ox, z - oz, 0.84, 0.62, 0.0)
            )
        wear.apply(s, slice(start0,end0))
        for out, part in zip((colour, finish), s.images()):
            out.paste(part.crop((0, row - start0, width, end - start0)), (0, row))
    colour.save(dest / "civic_paving.jpg", quality=92, subsampling=0, optimize=True)
    # Downsample the finish channels independently; alpha carries the material response.
    planes = [p.resize((width // 2, height // 2), Image.Resampling.BOX) for p in finish.split()]
    Image.merge("RGBA", planes).save(dest / "terrace_finish.png", optimize=True)


def district_module(s, index):
    x,z = s.x,s.z
    if index == 4:  # Travertine cladding is sawn into long courses along the broadcast arcade.
        s.place(np.ones_like(x),"travertine",lambda x,z:courses(x,z,2.40,.72,period=PERIOD))
    elif index == 5:  # Sandblasted tiles retain their grip on the dry deck surrounding the pool mosaics.
        s.place(np.ones_like(x),"pool_rose",lambda x,z:courses(x,z,1.20,.90,.5,period=PERIOD))
        # The Lido deck is a buff rose limestone. Hold its ochre component in daylight.
        s.colour *= [.962,.946,.797]
        s.seal *= .55
        s.rough += .10
    elif index == 6:  # Large honed basalt flags in the terminal. Its aisle is in the district plan.
        s.place(np.ones_like(x),"basalt",lambda x,z:courses(x,z,2.4,1.20,.5,period=PERIOD))
    elif index == 7:
        s.place(np.ones_like(x),"rose",lambda x,z:courses(x,z,1.44,.9,period=PERIOD))
    elif index == 3:  # Raised concourses. Polished dark aggregate and visible brass movement joints.
        s.place(inside(abs(z-3.6)-.43,s.pixel),"verde",lambda x,z:courses(x,z,1.8,.6,0.,period=PERIOD))
        s.bronze(abs(z-3.6)-.49,.055)


def build_repeat(quarry, dest):
    # Eight repeating 7.2 m modules; all use the same pair of textures and wrap gutters.
    dim, guard = 512, 12
    n = dim - 2 * guard
    u = (np.arange(n, dtype="f") + 0.5) * (PERIOD / n)
    x, z = np.meshgrid(u, u)
    sheets = [Image.new("RGB", (dim * 4, dim * 2)), Image.new("RGBA", (dim * 4, dim * 2))]
    for i, mat in enumerate(("field","porphyry","setts","gallery","travertine","pool_rose","basalt","rose")):
        if i in (1,2):
            continue  # These registered courts replace the two unreferenced repeating swatches.
        s = Surface(quarry, x, z, PERIOD / n, mat)
        district_module(s,i)
        for dst, tile in zip(sheets, s.images(wrap=True)):
            wrapped = np.pad(np.asarray(tile), ((guard, guard), (guard, guard), (0, 0)), mode="wrap")
            dst.paste(Image.fromarray(wrapped), ((i % 4) * dim, (i // 4) * dim))
    public_charts(sheets,dest,json.loads((dest/"harbour_plan.json").read_text()))
    sheets[0].save(dest / "harbour_courses.jpg", quality=93, subsampling=0, optimize=True)
    sheets[1].save(dest / "harbour_course_finish.png", optimize=True)


if __name__ == "__main__":
    target = GAME / "records"
    quarry = Quarry(GAME.parent / "art")
    build_city(
        quarry,
        json.loads((target / "harbour_plan.json").read_text()),
        json.loads((target / "office_precinct.json").read_text()),
        target,
    )
    build_repeat(quarry, target)
    build_tram_inlet(target)
    linoleum(target / "civic_linoleum.png")
