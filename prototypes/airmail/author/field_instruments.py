"""Pack the Unity operative faces, print the Handover contact tickets and draw the surveyed street scope."""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

HERE = Path(__file__).resolve()
KIT = HERE.parents[3] / "unity/Assets/Suborned/UI/Resources/Kit"
RECORDS = HERE.parents[1] / "game/records"
UI = RECORDS / "ui"

faces = Image.new("RGBA", (512, 768))
for x, role in enumerate(("scout", "fixer", "tech", "enforcer")):
    for y, expression in enumerate(("calm", "focused", "firing", "hurt", "badly_hurt", "downed")):
        portrait = Image.open(KIT / f"portraits/live/{role}_{expression}@2x.png").convert("RGBA")
        faces.paste(portrait, (128*x, 128*y))
faces.save(UI / "street-faces.webp", quality=92, method=6)

fittings = Image.new("RGBA", (256, 128))
marks = ("s_moving", "s_listening", "fire", "s_inside", "s_downed", "s_ready", "s_looping", "turn_view")
for i, name in enumerate(marks):
    art = Image.open(KIT / f"icons/singles/{name}@2x.png").convert("RGBA")
    fittings.paste(art.resize((48,48), Image.Resampling.LANCZOS), (64*(i%4) + 8, 64*(i//4) + 8))
fittings.save(UI / "face-fittings.webp", lossless=True, method=6)

# The ImageGen cotton stock carries a faint engraved orbit at either end. The
# portraits come from the journal. Godot sets the title and order at play time.
grain = Image.open(HERE.with_name("field-paper.webp")).convert("RGB")
stock = Image.new("RGBA", (784, 168))
cut = Image.new("L", stock.size)
die = ImageDraw.Draw(cut)
die.polygon([(20,5),(750,5),(779,33),(779,119),(750,153),(20,153),
             (5,137),(5,21)],fill=255)
for p in range(33,139,16):
    die.ellipse((0,p-4,9,p+4),fill=0)
shadow = Image.new("L",stock.size)
shadow.paste(cut,(0,5))
stock.paste((15,28,27,205),(0,0,*stock.size),shadow.filter(ImageFilter.GaussianBlur(2)))
stock.paste((37,48,43,255),(0,0,*stock.size),cut)
face = cut.filter(ImageFilter.MinFilter(5))
stock.paste(grain.resize(stock.size,Image.Resampling.LANCZOS),(0,0),face)
stock.resize((588,126),Image.Resampling.LANCZOS).save(UI/"ticket-stock.webp",quality=92,method=6)

originals = Image.open(UI/"handover-faces.jpg")
contact_prints = Image.new("RGBA",(6*120,120))
circle = Image.new("L",(480,480))
ImageDraw.Draw(circle).ellipse((3,3,476,476),fill=255)
circle = circle.resize((120,120),Image.Resampling.LANCZOS)
for i in range(6):
    source = originals.crop((148*i,0,148*i+148,148)).resize((120,120),Image.Resampling.LANCZOS)
    tones = ImageOps.autocontrast(source.convert("L"),cutoff=.5)
    photo = ImageOps.colorize(tones,"#20302c","#f1dfbc").convert("RGBA")
    photo.putalpha(circle)
    contact_prints.paste(photo,(i*120,0))
contact_prints.save(UI/"ticket-portraits.webp",quality=90,method=6)

plan = json.loads((RECORDS / "harbour_plan.json").read_text())
x0,z0,x1,z1 = plan["surveyBounds"]
scale = 2
chart = Image.new("RGB", ((x1-x0)*scale,(z1-z0)*scale), "#102c32")
draw = ImageDraw.Draw(chart)
def point(x,z):
    return (round((x-x0)*scale),round((z-z0)*scale))

for region in plan["regions"]:
    x,z = region["bounds"][:2]
    floor = region["floors"][0]
    step = floor["step"]
    for row, runs in enumerate(floor["rows"]):
        for a,b in zip(runs[::2],runs[1::2]):
            draw.rectangle((point(x+a*step,z+row*step),point(x+b*step,z+(row+1)*step)),fill="#486460")
for block in plan["masses"]:
    x,z,w,d = block["rect"]
    draw.rectangle((point(x,z), point(x+w,z+d)),fill="#223e46",outline="#73867a",width=1)
for track in plan["rail"]:
    draw.line([point(p[0],p[1]) for p in track["shape"]],fill="#827955",width=1)
for crossing in plan["crossings"]:
    x,z = crossing["at"]
    dx,dz = (crossing["span"]/2,0) if crossing["axis"]=="x" else (0,crossing["span"]/2)
    draw.line((point(x-dx,z-dz),point(x+dx,z+dz)),fill="#a0a38a",width=2)
chart.save(UI / "scope-chart.png",optimize=True)
