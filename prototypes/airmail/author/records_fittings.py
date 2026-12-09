"""Pack the ImageGen fittings master and letter the six departments on the drawer slips."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
DEFAULT = ROOT / "game/records/archive_fittings.webp"
BORDER = 4


def mount(page, art, x, y, width, height):
    """Clamp the edges through the gutter so mips sample their own fitting."""
    w, h = width - BORDER * 2, height - BORDER * 2
    image = art.resize((w, h), Image.Resampling.LANCZOS)
    tile = ImageOps.expand(image, BORDER)
    for dst, src in [
        ((0, BORDER, BORDER, h + BORDER), (0, 0, 1, h)),
        ((w + BORDER, BORDER, width, h + BORDER), (w - 1, 0, w, h)),
    ]:
        tile.paste(image.crop(src).resize((BORDER, h)), dst)
    for row, dest in [(BORDER, 0), (h + BORDER - 1, h + BORDER)]:
        tile.paste(tile.crop((0, row, width, row + 1)).resize((width, BORDER)), (0, dest))
    page.paste(tile, (x, y))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("master", type=Path)
    parser.add_argument("--output", type=Path, default=DEFAULT)
    args = parser.parse_args()
    with Image.open(args.master) as src:
        master = src.convert("RGB")
    w, h = master.width // 2, master.height // 2
    tiles = [master.crop((i % 2 * w + 2, i // 2 * h + 2,
                          (i % 2 + 1) * w - 2, (i // 2 + 1) * h - 2)) for i in range(4)]
    drawer = tiles[0]
    dw, dh = drawer.size
    # This is the paper slip inside the brass frame. Its neighbouring
    # unlettered stock keeps the fibres and age tint around the new typesetting.
    slip = (round(dw * .470), round(dh * .325), round(dw * .549), round(dh * .418))
    blank = drawer.crop(tuple(a - round(dw * .074) if i % 2 == 0 else a for i, a in enumerate(slip)))
    font = ImageFont.truetype(str(ROOT / "game/records/ui/jost-semibold.ttf"), round(dh * .059))
    page = Image.new("RGB", (1024, 1024))
    for i, label in enumerate(("A–C", "D–H", "I–M", "N–R", "S–V", "W–Z")):
        card = drawer.copy()
        card.paste(blank, slip)
        ImageDraw.Draw(card).text((dw * .504, dh * .371), label, font=font, fill="#32241e", anchor="mm")
        mount(page, card, (i % 2) * 256, (i // 2) * 170, 256, 170)
    mount(page, tiles[1], 512, 0, 512, 512)
    mount(page, tiles[2], 0, 512, 512, 512)
    mount(page, tiles[3], 512, 512, 512, 512)
    page.save(args.output, "WEBP", quality=95, method=6)


if __name__ == "__main__":
    main()
