"""Show a matched game detail and its concept in a single phone-readable PNG.

Crop coordinates are left, top, width, height in the previous screenshot's pixels.
The two screenshots should show the same camera. A concept with different framing
can supply its own crop, or be passed as an already-cropped image.
"""
import argparse
from io import BytesIO
from math import isclose
from pathlib import Path

from PIL import Image, ImageCms, ImageDraw, ImageOps


def read_srgb(path):
    with Image.open(path) as source:
        image = ImageOps.exif_transpose(source).convert("RGB")
        profile = source.info.get("icc_profile")
        if profile:
            return ImageCms.profileToProfile(image, BytesIO(profile), ImageCms.createProfile("sRGB"))
        return image


def same_aspect(a, b):
    # Allow a one-pixel rounding difference between exported resolutions.
    return isclose(a.width / a.height, b.width / b.height, abs_tol=1 / min(a.height, b.height))


def crop_box(rect, original, target):
    left, top, width, height = rect
    if min(left, top) < 0 or min(width, height) <= 0 or left+width > original.width or top+height > original.height:
        raise ValueError(f"Crop {rect} falls outside {original.size}")
    sx, sy = target.width / original.width, target.height / original.height
    box = round(left*sx), round(top*sy), round((left+width)*sx), round((top+height)*sy)
    if box[0] == box[2] or box[1] == box[3]:
        raise ValueError(f"Crop {rect} is smaller than a pixel at {target.size}")
    return box


def compare(args):
    before, after = read_srgb(args.before), read_srgb(args.after)
    if not same_aspect(before, after):
        raise ValueError("Use before and after screenshots with matching framing and aspect ratio")
    rect = args.crop or (0, 0, before.width, before.height)
    panels = [(label, image.crop(crop_box(rect, before, image)))
              for label, image in [("In game", after), ("Previous build", before)]]
    if args.concept:
        art = read_srgb(args.concept)
        if args.concept_crop:
            art = art.crop(crop_box(args.concept_crop, art, art))
        elif same_aspect(before, art):
            art = art.crop(crop_box(rect, before, art))
        panels.append(("Concept", art))
    # Stack at the narrower game crop's native width. Keep small references at native size.
    width = min(image.width for _, image in panels[:2])
    for _, image in panels:
        if image.width > width:
            image.thumbnail((width, max(1, round(image.height*width/image.width))), Image.Resampling.LANCZOS)
    label_height = 26
    sheet = Image.new("RGB", (width, sum(im.height+label_height for _, im in panels)), "#202427")
    ink = ImageDraw.Draw(sheet)
    y = 0
    for label, image in panels:
        ink.text((7, y+6), label, fill="#f5f1e6")
        y += label_height
        sheet.paste(image, ((width-image.width)//2, y))
        y += image.height
    sheet.save(args.output, format="PNG")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    coordinates = dict(nargs=4, type=int, metavar=("LEFT", "TOP", "WIDTH", "HEIGHT"))
    parser.add_argument("--crop", **coordinates)
    parser.add_argument("--concept", type=Path)
    parser.add_argument("--concept-crop", **coordinates)
    parser.add_argument("--output", required=True, type=Path, help="Output PNG path")
    args = parser.parse_args()
    if args.concept_crop and not args.concept:
        parser.error("--concept-crop needs a concept image")
    if args.output.resolve() in {p.resolve() for p in (args.before, args.after, args.concept) if p}:
        parser.error("Choose an output path distinct from the input images")
    try:
        compare(args)
    except (OSError, ValueError, ImageCms.PyCMSError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
