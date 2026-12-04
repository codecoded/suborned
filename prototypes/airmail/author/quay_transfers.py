"""Pack the measured Quay Exchange fittings and material samples for Godot.

First run quay_face_bake.py inside the Blender master. The results use the same
atlas coordinates for print, normals, roughness, metallic, cavity and lamp masks.
"""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, minimum_filter

# Content rectangles in a 1024 x 512 sheet, with separate gutters at each cut.
RECTS = {
    "control": (248, 6, 576, 302), "patchboard": (6, 148, 228, 122), "name": (6, 444, 478, 60),
    "intake": (666, 320, 96, 186), "low_intake": (774, 320, 108, 126), "dial": (6, 6, 184, 130),
    "directory": (6, 282, 186, 134), "hatch": (572, 320, 82, 122), "signal": (204, 282, 32, 150),
    "phone": (836, 6, 174, 232), "livery": (248, 320, 312, 110),
}
SPANS = {"control": 4.25, "intake": 1.503, "dial": 1.98, "directory": 1.497,
         "hatch": 1.05, "signal": .34, "low_intake": 1.33, "patchboard": 2.62}
LUMA = [.2126, .7152, .0722]


def generated_finish(art, key, w, h):
    # Original ImageGen masters. Surface classifications follow this particular
    # artwork: polished Bakelite, the spun nickel dial, warm ivory and gilding.
    src = Image.open(art / f"quay-exchange-{key}.png").convert("RGB")
    colour = np.asarray(src.resize((w, h), Image.Resampling.LANCZOS), dtype=float) / 255
    r, g, b = colour.transpose((2, 0, 1))
    y, x = np.mgrid[:h, :w]
    if key == "livery":
        coverage = np.clip((colour.max(axis=2) - .025) / .50, 0, 1)
        near = tuple(distance_transform_edt(coverage < .97, return_distances=False, return_indices=True))
        colour = np.where((coverage < .97)[:, :, None], colour[near], colour)
        height = gaussian_filter(coverage, .65) * .27
        rough = .29 + .09 * (1 - colour.mean(axis=2))
        metal = np.full_like(coverage, .88)
    else:
        coverage = np.ones((h, w))
        dial = ((x / w - .638) / .271)**2 + ((y / h - .486) / .216)**2
        hub = ((x / w - .641) / .145)**2 + ((y / h - .49) / .113)**2 < 1
        grip = (x < w * .37) & (y > h * .145) & (r > 1.5*g) & (r > 1.3*b)
        polished = (r > b * 1.20) & (g > b * 1.08) & (g > .17) & (dial > 1) & (y > h*.14)
        # The handset has a convex face, while the printed numbers share the
        # enamel dial's surface. No relief is generated from letter strokes.
        grip_depth = distance_transform_edt(grip) / (w * .085)
        height = gaussian_filter(np.minimum(grip_depth, 1.)**.64 * w*.059 + (dial < 1)*1.6 + hub*.65, .8)
        metal = np.where(hub | polished, .78, .10)
        rough = np.where(grip, .22, np.where(hub | polished, .29, .33))
    sy, sx = np.gradient(height)
    magnitude = np.sqrt(1 + sx*sx + sy*sy)
    props = np.dstack((.5 - .5*sx/magnitude, .5 + .5*sy/magnitude, rough, metal))
    contact = np.dstack((np.ones((h,w)), np.zeros((h,w)), np.zeros((h,w))))
    return tuple(np.uint8(np.clip(arr*255, 0, 255)) for arr in (np.dstack((colour, coverage)), props, contact))


def transfer(folder, art, key, w, h):
    if key in ("phone", "livery"):
        return generated_finish(art, key, w, h)
    if key == "name":
        name = Image.open(folder / "signs.png").convert("RGB").crop((0, 0, 1024, 126))
        return (np.asarray(name.resize((w, h), Image.Resampling.LANCZOS).convert("RGBA")),
                np.full((h, w, 4), [128, 128, 77, 46], dtype=np.uint8),
                np.full((h, w, 3), [255, 0, 0], dtype=np.uint8))
    colour, normal, props = [np.array(Image.open(folder / f"{key}_{k}.png").convert("RGBA")) for k in ("colour", "normal", "properties")]
    mask = colour[:, :, 3] > 127
    if mask.mean() < .36:
        raise ValueError(f"{key} has only {mask.mean():.1%} coverage; check its capture plane")
    near = tuple(distance_transform_edt(~mask, return_distances=False, return_indices=True))
    for field in (colour, normal, props):
        field[:, :, :3] = field[near][:, :, :3]
    # Ambient contact depends on recessed depth on both sides of the relief.
    # An opening under a lip is darker than a flush enamel patch. No sun is baked.
    depth = props[:, :, 0].astype(np.float32) / 255
    pitch = SPANS[key] / depth.shape[1]
    cavity = np.zeros_like(depth)
    for radius, weight in ((.012, .13), (.041, .19), (.093, .14)):
        close = minimum_filter(depth, size=max(3, 2 * round(radius / pitch) + 1), mode="nearest")
        cavity += weight * np.clip((depth - close) / radius, 0, 1)
    light = np.zeros_like(depth)
    if key in ("control", "patchboard"):
        light = np.asarray(Image.open(folder / f"{key}_irradiance.png").convert("RGB")) @ LUMA
    routing = np.dstack((255 * (1 - gaussian_filter(cavity, max(.6, .006 / pitch))), props[:, :, 2], light))
    finish = np.dstack((normal[:, :, :3], props[:, :, 1]))
    def shrink(data):
        # Packed channels are independent. RGBA image resize would premultiply by metallic.
        return np.stack([np.asarray(Image.fromarray(c.astype("uint8")).resize((w,h), Image.Resampling.LANCZOS))
                         for c in data.transpose((2, 0, 1))], axis=2)
    return tuple(shrink(v) for v in (colour, finish, routing))


def grain(folder, clay, out):
    def luma(name):
        return np.asarray(Image.open(folder / f"{name}.png").convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)) @ LUMA
    lacquer = luma("enamel")
    metal = luma("nickel")
    # Scale around the median of each photographed stock. Preserve the enamel mottling
    # and the directional draw marks in the metal as separate repeatable fields.
    brick = np.asarray(Image.open(clay).convert("RGB"), dtype=float) @ LUMA
    z = gaussian_filter(brick, 1.15, mode="wrap")
    dx = np.roll(z, -1, axis=1) - np.roll(z, 1, axis=1)
    dy = np.roll(z, -1, axis=0) - np.roll(z, 1, axis=0)
    pages = np.dstack((128 * lacquer / np.median(lacquer), 128 * metal / np.median(metal), 128 - 3 * dx, 128 - 3 * dy))
    Image.fromarray(np.uint8(np.clip(pages, 0, 255))).save(out, lossless=True, method=6, exact=True)


def pack_finishes(folder, dest, art):
    size = (512, 1024)
    rgba = np.full((*size, 4), [31, 53, 69, 0], dtype=np.uint8)
    packed = np.full((*size, 4), [128, 128, 115, 0], dtype=np.uint8)
    room = np.full((*size, 3), [255, 0, 0], dtype=np.uint8)
    for name, (x, y, w, h) in RECTS.items():
        for atlas, patch in zip((rgba, packed, room), transfer(folder, art, name, w, h)):
            atlas[y-5:y+h+5, x-5:x+w+5] = np.pad(patch, ((5,5),(5,5),(0,0)), mode="edge")
    Image.fromarray(rgba).save(dest / "quay_transfers.webp", lossless=True, method=6, exact=True)
    Image.fromarray(packed).save(dest / "quay_fitting_finish.webp", lossless=True, method=6, exact=True)
    Image.fromarray(room).resize((512,256), Image.Resampling.BOX).save(dest / "quay_fitting_light.webp", lossless=True, method=6)
    # Both the mesh prints and wall fittings address this same sheet.
    rectangles = ["// Atlas content rectangles in pixels, generated by quay_transfers.py."]
    for key, rect in RECTS.items():
        region = ", ".join(f"{v}." for v in rect)
        rectangles.append(f"const vec4 Q_{key.upper()} = vec4({region});")
    (dest / "quay_print_layout.gdshaderinc").write_text("\n".join(rectangles) + "\n")
    grain(folder, dest / "quay_ironspot.webp", dest / "quay_enamel_nickel.webp")


def bake(lettering, instruments, output):
    """Produce the original two-print atlas for earlier harbour exports."""
    atlas = Image.new("RGB", (512, 256), "#183353")
    for path, bounds, target in ((lettering, (0, 0, 1024, 126), (0, 0, 512, 64)),
                                 (instruments, (0, 0, 649, 318), (0, 66, 330, 256)),
                                 (instruments, (0, 328, 344, 512), (338, 69, 508, 252))):
        x, y, right, bottom = target
        with Image.open(path) as source:
            stock = source.convert("RGB").crop(bounds)
            atlas.paste(stock.resize((right-x, bottom-y), Image.Resampling.LANCZOS), (x, y))
    atlas.save(output, lossless=True, method=6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baked", type=Path)
    parser.add_argument("destination", type=Path, nargs="?", default=Path(__file__).resolve().parents[1] / "game/records")
    parser.add_argument("legacy_output", type=Path, nargs="?", help="With two source PNGs, write the former two-print atlas here.")
    parser.add_argument("--art", type=Path, default=Path(__file__).resolve().parents[3] / "paid/419-quay-house-concepts/codex",
                        help="Folder with the original telephone and gilt livery artwork.")
    args = parser.parse_args()
    if args.legacy_output:
        bake(args.baked, args.destination, args.legacy_output)
    else:
        pack_finishes(args.baked, args.destination, args.art)
