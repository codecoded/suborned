"""Pack the original Service Cabinet C finishes and the two Orbit Walk enamel transfers."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps
from cuts import CUTS

ROOT = Path(__file__).resolve().parents[4]
ART = ROOT / "tools/decokit/art/cabinet"
OUT = ROOT / "prototypes/airmail/game/records"
FONT = ROOT / "presentation/assets/fonts/Barlow-SemiBold.ttf"


def load(name):
    return Image.open(ART / (name + ".png")).convert("RGB")


def sample(img, patch):
    return img.crop(tuple(round(p * img.size[i % 2]) for i, p in enumerate(patch)))


def tinted(img, shadow, light):
    grey = ImageOps.grayscale(img)
    return ImageOps.colorize(ImageOps.autocontrast(grey, cutoff=1), shadow, light)


def transfer(size, small=False):
    pic = Image.new("RGB", size, "#173848")
    d = ImageDraw.Draw(pic)
    w, h = size
    d.rounded_rectangle((4, 4, w-5, h-5), radius=10, outline="#d2ae71", width=3)
    d.rounded_rectangle((10, 10, w-11, h-11), radius=7, outline="#68848a", width=1)
    def label(x, y, t, pt, colour="#fff1cb"):
        d.text((x, y), t, font=ImageFont.truetype(str(FONT), pt), fill=colour, anchor="lm")
    if small:
        label(25, 34, "RECORDS", 28)
        label(24, 92, "04", 75)
        label(111, 117, "ORBIT", 24, "#d1b173")
        label(111, 144, "WALK", 24, "#d1b173")
    else:
        label(36, 52, "CIVIC CONTROL", 59)
        d.line((35, 96, w-34, 96), fill="#bf9c63", width=2)
        # A miniature wiring diagram makes each legend part of an actual circuit.
        for x, text in [(43, "CAMERA"), (292, "LAMPS")]:
            d.ellipse((x, 129, x+17, 146), fill="#d6b87b")
            d.line((x+18, 137, x+36, 137, x+47, 125), fill="#d6b87b", width=2)
            label(x+58, 133, text, 32)
        label(558, 135, "ORBIT  /  04", 23, "#c7bc93")
    return pic


def service_plate(legend, stock):
    plate=tinted(stock.resize((250,72),Image.Resampling.LANCZOS),"#292528","#433a32")
    d=ImageDraw.Draw(plate)
    ink="#e1c79d"
    def label(x,y,text,pt):
        d.text((x,y),text,font=ImageFont.truetype(str(FONT),pt),anchor="lm",fill=ink)
    d.rounded_rectangle((3,3,246,68),4,outline="#807361",width=2)
    if legend=="ORBIT 04":
        label(14,16,"ORBIT 04   /   RELAY CONNECTIONS",14)
        for row in range(3):
            y=34+row*10
            d.line((15,y,65,y,72,y-4,100,y-4,106,y,217,y),fill=ink,width=1)
            for x in [45,122,184]:d.ellipse((x-2,y-2,x+2,y+2),fill=ink)
    else:
        d.rounded_rectangle((14,8,118,39),3,outline="#a28d6f",width=1)
        label(23,24,legend,23)
        label(126,14,"0    1    2    3" if legend=="CAMERA" else ("A     B     C" if legend=="LAMPS" else "LOCAL    SEND"),11)
        label(122,59,"MERIDIAN   •   CIVIC ELECTRIC",9)
    return plate

def main():
    colour, normal, orm = (load("atlas_" + str(i)) for i in (0, 2, 1))
    gold, relief, gold_orm = (load(n) for n in ("gold_base", "gold_normal", "gold_orm"))
    albedo = Image.new("RGB", (1024, 1024))
    surface = Image.new("RGB", albedo.size, (128, 128, 134))
    blue = (.1855, .1709, .2881, .2637)
    pearl = (.8838, .2686, .9302, .3125)
    stone = Image.open(ROOT / "prototypes/airmail/author/civic_facing_source.webp").convert("RGB")
    stone = stone.crop((0, 0, stone.width//3, stone.height//3))
    sources = [
        (colour, normal, orm.getchannel("G")),
        (tinted(sample(colour,blue),"#1c495b","#366879"), sample(normal,blue), 103),
        (tinted(sample(colour,pearl),"#bab4a4","#e3dec9"), sample(normal,pearl), 111),
        (gold, relief, gold_orm.getchannel("G")),
        (tinted(sample(colour,blue),"#1c2325","#373f42"), sample(normal,blue), 181),
        (tinted(stone,"#8d806c","#c9bca6"), None, 191),
        (transfer((768,184)), None, 101), (transfer((256,184),True), None, 99),
        (Image.new("RGB",(12,8),"#f8e1af"), None, 68)]
    wear=sample(colour,blue)
    for text in ["CAMERA","LAMPS","DISPATCH","ORBIT 04"]:
        sources.append((service_plate(text,wear),sample(normal,blue),149))
    sources.append((tinted(wear,"#642d27","#954937"),sample(normal,blue),115))
    for i, (paint, grain, rough) in enumerate(sources):
        x,y,X,Y = CUTS[i]
        dim=(X-x,Y-y)
        albedo.paste(paint.resize(dim, Image.Resampling.LANCZOS), (x,y))
        n = grain.resize(dim, Image.Resampling.LANCZOS) if grain else Image.new("RGB", dim,(128,128,255))
        r = rough.resize(dim, Image.Resampling.LANCZOS) if isinstance(rough,Image.Image) else Image.new("L",dim,rough)
        surface.paste(Image.merge("RGB", (n.getchannel("R"), n.getchannel("G"), r)), (x,y))
    albedo.save(OUT/"records_control_colour.jpg", quality=94, subsampling=0, optimize=True)
    surface.save(OUT/"records_control_surface.png", optimize=True)


if __name__ == "__main__":
    main()
