"""Passenger print from the same tracks, platforms and transfers that run the Godot trains."""
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SIZE = (1500, 670)
PAPER = "#f0e4c9"
INK = "#302d33"
RULE = "#a49273"
MAROON = "#823e38"
FONTS = Path("/System/Library/Fonts/Supplemental")


def face(size, serif=False):
    choices = [FONTS/("Baskerville.ttc" if serif else "DIN Alternate Bold.ttf"),
               "DejaVuSerif.ttf" if serif else "DejaVuSans.ttf"]
    for path in choices:
        try:
            return ImageFont.truetype(str(path), size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def services_by_station(lines):
    result = defaultdict(list)
    for line in lines:
        for stop in line["stops"]:
            result[stop["name"]].append(line)
    return result


def draw_map(plan):
    lines = plan["rail"]
    paper = Image.new("RGB", SIZE, PAPER)
    draw = ImageDraw.Draw(paper)
    draw.rectangle((10,10,SIZE[0]-11,SIZE[1]-11), outline=RULE, width=3)
    draw.text((52,69),"Harbour Skytrain",font=face(70,True),fill=INK,anchor="lm")
    draw.text((1446,53),"MERIDIAN TICKETS",font=face(31),fill=MAROON,anchor="rm")
    draw.text((1446,91),"FOUNTAIN QUAY",font=face(20),fill=INK,anchor="rm")
    draw.line((51,121,1449,121),fill=INK,width=3)
    draw.line((825,149,825,594),fill=RULE,width=2)

    points = [p for line in lines for p in line["shape"]]
    west,east = min(p[0] for p in points),max(p[0] for p in points)
    north,south = min(p[1] for p in points),max(p[1] for p in points)
    scale = min(665/(east-west),375/(south-north))

    def on_paper(x,z):
        return (round(428+(x-(east+west)/2)*scale),round(368+(z-(north+south)/2)*scale))

    locations = {}
    groups = defaultdict(list)
    for line in lines:
        shape = line["shape"]
        traced = [on_paper(p[0],p[1]) for p in shape]
        start,end = 0,len(shape)-1
        if not line["closed"]:
            # Track continues past the last passenger stops into the turnbacks.
            def nearest(stop):
                x,z = stop["track"]
                return min(range(len(shape)),key=lambda i:(x-shape[i][0])**2+(z-shape[i][1])**2)
            start,end = sorted((nearest(line["stops"][0]),nearest(line["stops"][-1])))
            draw.line(traced,fill="#cbbda5",width=3,joint="curve")
        draw.line(traced[start:end+1],fill=line["color"],width=7,joint="curve")
        for stop in line["stops"]:
            at = on_paper(*stop["track"])
            locations[(line["id"],stop["name"])] = at
            groups[stop["name"]].append(at)

    for a,b in plan["railTransfers"]:
        link = [locations[(stop["line"],stop["stop"])] for stop in (a,b)]
        draw.line(link,fill=INK,width=13)
        draw.line(link,fill=PAPER,width=7)

    def dot(x,y):
        draw.ellipse((x-6,y-6,x+6,y+6),fill=PAPER,outline=INK,width=3)

    # Only the label offsets are authored. All of the ink under them comes from the railway.
    offsets = {"Clock Hall":(13,-24,"lm"), "Rocket Market":(-13,23,"rm"),
               "Western Park":(0,22,"mm"), "Sunset Promenade":(0,22,"mm")}
    for name, group in groups.items():
        for x,y in group:
            dot(x,y)
        dx,dy,anchor = offsets.get(name,(0,-23,"mm"))
        x = sum(p[0] for p in group)/len(group)
        y = min(p[1] for p in group) if dy<0 else max(p[1] for p in group)
        draw.text((x+dx,y+dy),name,font=face(24),fill=INK,anchor=anchor,
                  stroke_width=3,stroke_fill=PAPER)

    x,z,width,depth = plan["ticketHall"]["rect"]
    x,y = on_paper(x+width/2,z+depth/2)
    draw.polygon([(x,y-8),(x+8,y),(x,y+8),(x-8,y)],fill=MAROON,outline=PAPER,width=2)
    draw.line((x-8,y,x-72,y,x-89,y-10),fill=MAROON,width=2)
    draw.text((x-94,y-10),"Meridian Tickets",font=face(21),fill=MAROON,anchor="rm")
    draw.text((81,171),"N",font=face(21),fill=INK,anchor="mm")
    draw.polygon([(81,187),(75,202),(81,199),(87,202)],fill=INK)

    for i,line in enumerate(lines):
        y=165+i*145
        draw.line((865,y+14,916,y+14),fill=line["color"],width=9)
        draw.text((934,y+13),line["name"],font=face(36,True),fill=INK,anchor="lm")
        legend=f'{line["height"]} m' + ("  /  circuit" if line["closed"] else "")
        draw.text((1447,y+14),legend,font=face(20),fill=INK,anchor="rm")
        words=[stop["name"] for stop in line["stops"]]
        font=face(24)
        rows=[""]
        for word in words:
            extended=rows[-1]+"  /  "+word if rows[-1] else word
            if rows[-1] and draw.textlength(extended,font=font)>580:
                rows.append(word)
            else:
                rows[-1]=extended
        for row, words in enumerate(rows):
            draw.text((866,y+50+row*30),words,font=font,fill=INK,anchor="lt")
        if i<len(lines)-1:
            draw.line((866,y+116,1448,y+116),fill=RULE,width=1)
    draw.line((51,605,1449,605),fill=RULE,width=2)
    dot(68,631)
    draw.text((88,631),"Station",font=face(20),fill=INK,anchor="lm")
    draw.line((226,631,248,631),fill=INK,width=8)
    draw.line((226,631,248,631),fill=PAPER,width=3)
    dot(226,631)
    dot(248,631)
    draw.text((270,631),"Walk between platforms",font=face(20),fill=INK,anchor="lm")
    draw.text((1447,631),"Fountain Quay booking office",font=face(21,True),fill=INK,anchor="rm")
    return paper


def station_directory(lines, w, h):
    """A letterpress service index for the smaller panel adjoining the map."""
    paper=Image.new("RGB",(w,h),INK)
    draw=ImageDraw.Draw(paper)
    draw.rectangle((3,3,w-4,h-4),outline=RULE,width=2)
    draw.text((w*.5,h*.095),"CITY SERVICES",font=face(round(w*.09)),fill=PAPER,anchor="mm")
    stations=services_by_station(lines)
    height=h*.72/len(stations)
    for i,(name,serving) in enumerate(sorted(stations.items())):
        y=h*.24+i*height
        draw.text((w*.07,y),name.upper(),font=face(round(w*.066)),fill=PAPER,anchor="lm")
        for j,line in enumerate(serving):
            x=w*.87-j*w*.065
            draw.rectangle((x,y-h*.016,x+w*.047,y+h*.016),fill=line["color"])
        draw.line((w*.07,y+height*.47,w*.94,y+height*.47),fill=RULE,width=1)
    return paper
