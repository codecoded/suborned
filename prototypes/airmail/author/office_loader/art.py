"""Prepare the Unity front end's artwork and Jost wordmark for both Harbour launchers."""
from pathlib import Path
import shutil

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[4]
UNITY = ROOT / "unity/Assets/Suborned"
FONTS = UNITY / "UI/Resources/Kit/fonts"
OUT = ROOT / "prototypes/airmail/game/arrival"


def wordmark(settings):
    # Render the two tracked lines at 3x. The wordmark stays sharp on Retina
    # while the photograph and its crop can move independently behind it.
    scale = 3
    artwork = Image.new("RGBA", (1800, 420))
    draw = ImageDraw.Draw(artwork)
    baseline = 0
    for line in settings["lines"]:
        font_name = "Jost-Regular-Tab" if line["font"]=="Jost-Regular" else line["font"]
        font = ImageFont.truetype(str(FONTS / (font_name + ".ttf")), round(scale*line["sizeRef"]))
        baseline += round(scale*line.get("gapAboveRef", 0))
        x = 0.
        for ch in line["text"]:
            draw.text((round(x),baseline),ch,font=font,fill=line["color"],anchor="lt",
                      stroke_width=0)
            x += font.getlength(ch) + scale*line["sizeRef"]*line["trackingEm"]
        baseline += font.getbbox(line["text"],anchor="lt")[3]
    ink = artwork.getbbox()
    rule_y = ink[3] + round(scale*settings["rule"]["gapAboveRef"])
    draw.rectangle((0,rule_y,ink[2]-1,rule_y+scale-1),fill=settings["rule"]["color"])
    return artwork.crop(artwork.getbbox())


def make_art(master, destination):
    destination.mkdir(parents=True,exist_ok=True)
    with Image.open(master) as src:
        photo = src.convert("RGB")
    photo.thumbnail((2400,1600),Image.Resampling.LANCZOS)
    photo.save(destination/"harbour-wide.webp",quality=84,method=6)
    # The stage holds all four agents. The phone sets this crop between its
    # upper title and lower progress line, without enlarging a face to fill it.
    w,h=photo.size
    portrait=photo.crop((round(w*.205),0,round(w*.765),h))
    portrait.thumbnail((1000,1120),Image.Resampling.LANCZOS)
    # An ink-to-sky fade lets the portrait sit on the tall poster ground.
    alpha = Image.new("L",(1,portrait.height))
    def ease(v):
        v = min(1.,max(0.,v))
        return v*v*(3.-2.*v)
    alpha.putdata([round(255*ease(y/(.078*portrait.height))*ease((1-y/portrait.height)/.15))
                   for y in range(portrait.height)])
    portrait.putalpha(alpha.resize(portrait.size))
    portrait.save(destination/"cell-portrait.webp",quality=86,method=6)


if __name__=="__main__":
    import json
    settings=json.loads((UNITY/"Resources/Loading/loading.json").read_text())
    make_art(UNITY/"Resources/Loading"/(settings["image"]["name"]+".png"),OUT)
    wordmark(settings["title"]).save(OUT/"wordmark.png",optimize=True)
    shutil.copyfile(FONTS/"Jost-Regular-Tab.ttf", OUT/"jost.ttf")
    license_lines = (FONTS/"OFL-Jost.txt").read_text().splitlines()
    (OUT/"OFL-Jost.txt").write_text("\n".join(line.rstrip() for line in license_lines)+"\n")
