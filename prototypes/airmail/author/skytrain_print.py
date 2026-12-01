"""Print the rolling stock transfer and platform blades from the running Harbour routes."""
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw
from shopfit.rail_print import face

def build(plan, target):
    # Row zero is the vitreous railway transfer. Each subsequent row serves one platform.
    width, height = 768, 96
    sheet = Image.new("RGB", (1024, 1024), "#202f4e")
    brush = ImageDraw.Draw(sheet)
    cream, ink, brass = "#f4e3c4", "#233651", "#b88e4c"
    brush.rectangle((0, 0, width-1, height-1), fill=cream)
    brush.text((width*.52, 47), "H A R B O U R   R A I L", font=face(49), anchor="mm", fill=ink)
    for mirror in [False, True]:
        for i in range(3):
            points = [(20+i*11,28+i*12),(135,28+i*12),(126,35+i*12),(42+i*11,35+i*12)]
            brush.polygon([(width-x if mirror else x,y) for x,y in points], fill=brass)
    row = 0
    for line in plan["rail"]:
        stops=line["stops"]
        for i, stop in enumerate(stops):
            row += 1
            y = row*height
            brush.rounded_rectangle((2,y+3,width-3,y+height-4), radius=19, fill="#1c315b", outline=brass, width=3)
            brush.rounded_rectangle((15,y+14,115,y+height-15), radius=12, fill=line["color"], outline=cream, width=2)
            brush.text((65,y+46),line["name"].upper(),font=face(20),fill=cream,anchor="mm")
            brush.text((141,y+38),stop["name"].upper(),font=face(47),fill=cream,anchor="lm")
            ends=[s["name"] for s in (stops[0],stops[-1]) if s["name"] != stop["name"]]
            brush.text((145,y+76),"SERVICES TO   "+"   /   ".join(ends).upper(),font=face(17),fill="#f2c887",anchor="lm")
    if (row+1)*height > sheet.height:
        raise ValueError("The skytrain print needs space for the new boarding blades")
    cx,cy=896,128
    brush.ellipse((cx-113,cy-113,cx+113,cy+113),fill="#f3e4bf",outline=ink,width=3)
    for i in range(60):
        a=i*math.tau/60; r=89 if i%5==0 else 97
        brush.line((cx+r*math.sin(a),cy-r*math.cos(a),cx+102*math.sin(a),cy-102*math.cos(a)),fill=ink,width=4 if i%5==0 else 2)
    for i,value in enumerate(["12","3","6","9"]):
        a=i*math.pi/2
        brush.text((cx+75*math.sin(a),cy-73*math.cos(a)),value,font=face(27),anchor="mm",fill=ink)
    brush.text((cx,cy+43),"HARBOUR",font=face(13),anchor="mm",fill=ink)
    sheet.save(target, optimize=True)

if __name__=="__main__":
    records=Path(__file__).resolve().parents[1]/"game"/"records"
    build(json.loads((records/"harbour_plan.json").read_text()), records/"skytrain_print.png")
