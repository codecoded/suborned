"""Pack the maquette's enamel nameplate and line diagram for the street model.

The two input PNGs are packed into the Quay Exchange Blender source.
"""
import argparse
from PIL import Image


def bake(lettering, instruments, output):
    atlas = Image.new("RGB", (512, 256), "#183353")
    for source, bounds, rect in [
        (lettering, (0, 0, 1024, 126), (0, 0, 512, 64)),
        (instruments, (0, 0, 649, 318), (0, 66, 330, 256)),
        (instruments, (0, 328, 344, 512), (338, 69, 508, 252)),
    ]:
        x, y, right, bottom = rect
        with Image.open(source) as sheet:
            print_stock = sheet.convert("RGB").crop(bounds)
            atlas.paste(print_stock.resize((right-x, bottom-y), Image.Resampling.LANCZOS), (x, y))
    atlas.save(output, lossless=True, method=6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("lettering")
    parser.add_argument("instruments")
    parser.add_argument("output")
    args = parser.parse_args()
    bake(args.lettering, args.instruments, args.output)
