"""Pack the Unity street faces and enamel instruments, and draw the surveyed street scope."""
import json
from pathlib import Path

from PIL import Image, ImageDraw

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

fittings = Image.new("RGBA", (512, 128))
for i, name in enumerate(("portrait_ring_selected", "portrait_ring_inner")):
    art = Image.open(KIT / f"portraits/{name}@2x.png").convert("RGBA")
    fittings.paste(art.resize((128,128), Image.Resampling.LANCZOS), (128*i,0))
marks = ("s_moving", "s_listening", "fire", "s_inside", "s_downed", "s_ready", "s_looping", "turn_view")
for i, name in enumerate(marks):
    art = Image.open(KIT / f"icons/singles/{name}@2x.png").convert("RGBA")
    fittings.paste(art.resize((48,48), Image.Resampling.LANCZOS), (256 + 64*(i%4) + 8, 64*(i//4) + 8))
fittings.save(UI / "face-fittings.webp", lossless=True, method=6)
Image.open(KIT / "panels/pill_status@2x.png").resize((278,44), Image.Resampling.LANCZOS).save(UI / "field-enamel.webp", quality=93, method=6)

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
