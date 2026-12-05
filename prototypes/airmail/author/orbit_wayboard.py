"""Print the Records Annex footway directions on the Tramworks enamel stock."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

HERE = Path(__file__).resolve().parent
FONT = HERE.parents[2] / "presentation/assets/fonts/Barlow-SemiBold.ttf"
DEST = HERE.parent / "game/records/orbit_wayboard.jpg"


def build():
    size = (768, 256)
    with Image.open(HERE / "tramworks/works_stock.webp") as sheet:
        enamel = ImageOps.fit(sheet.crop((1027, 3, 1533, 509)), size)
    plate = ImageOps.colorize(enamel.convert("L"), "#192c3b", "#507181")
    pen = ImageDraw.Draw(plate)
    ivory, metal = "#f4e6c5", "#d3b37b"
    pen.rounded_rectangle((6, 6, 761, 249), radius=11, outline=metal, width=3)
    pen.rounded_rectangle((14, 14, 753, 241), radius=6, outline="#95a499", width=1)
    small = ImageFont.truetype(str(FONT), 36)
    names = ImageFont.truetype(str(FONT), 56)
    pen.text((384, 48), "O R B I T   W A L K", font=small, anchor="mm", fill=ivory)
    pen.line((40, 82, 728, 82), fill=metal, width=2)
    pen.line((384, 105, 384, 218), fill="#9c986f", width=2)
    for centre, name, direction in [(203, "DISPATCH", -1), (566, "RECORDS", 1)]:
        pen.text((centre, 177), name, font=names, anchor="mm", fill=ivory, stroke_width=0)
        pen.line((centre-36, 124, centre+36, 124), fill=ivory, width=5)
        nose = centre + direction*43
        pen.polygon([(nose,124),(nose-direction*17,113),(nose-direction*17,135)], fill=ivory)
    for x in (22, 745):
        for y in (23, 232):
            pen.ellipse((x-4,y-4,x+4,y+4), fill="#192329")
            pen.line((x-2,y+1,x+2,y-1), fill=metal, width=2)
    plate.save(DEST, quality=92, subsampling=0, optimize=True)


if __name__ == "__main__":
    build()
