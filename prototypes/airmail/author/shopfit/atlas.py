"""Build the Meridian print, finish and relief sheets from the original Harbour artwork."""
import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

from surfaces import GAME, PROJECT, RECT, SIZE
from rail_print import draw_map, station_directory
from clock_dial import dial_face

POSTERS = PROJECT / "tools/decokit/art/posters"
DARK = (57,40,39)
LIGHT = (246,232,195)
GOLD = (201,157,87)
PAPER = (228,215,181)
INK = (48,39,37)
font_dir = Path("/System/Library/Fonts/Supplemental")
def font(size, bold=False):
    choices = [font_dir / ("DIN Alternate Bold.ttf" if bold else "Futura.ttc"),
               "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"]
    for f in choices:
        try: return ImageFont.truetype(str(f),max(7,int(size)))
        except OSError: pass
    return ImageFont.load_default()

def spaced(d, text, centre, face, gap, fill):
    advance = sum(face.getlength(c) for c in text)+gap*(len(text)-1)
    x = centre[0]-advance/2
    for c in text:
        d.text((x,centre[1]),c,font=face,fill=fill,anchor="lm",stroke_width=0)
        x += face.getlength(c)+gap

def crop_ratio(im, ratio, size, centre=(.5,.5)):
    w,h=im.size
    if w/h<ratio:
        cut=w/ratio; y=(h-cut)*centre[1]; box=(0,y,w,y+cut)
    else:
        cut=h*ratio; x=(w-cut)*centre[0]; box=(x,0,x+cut,h)
    return im.resize(size,Image.Resampling.LANCZOS,box=tuple(map(float,box)))

def artwork(name,w,h):
    size=(w,h)
    if name=="clock": return dial_face(w,h,font)
    if name=="walnut": return crop_ratio(Image.open(GAME/'records/cafe_walnut.jpg').convert('RGB'),3.,size)
    if name=="quay_stone":
        scan=ImageOps.grayscale(Image.open(GAME.parent/'art/marble-diff.jpg'))
        grain=np.asarray(crop_ratio(scan,w/h,size),dtype=float)
        grain=np.clip((grain-np.median(grain))*.62,-32,29)
        tint=np.array([225,206,175])+grain[:,:,None]*np.array([.74,.85,1.])
        stone=Image.fromarray(np.uint8(tint))
        joint=ImageDraw.Draw(stone)
        for row in range(1,4):
            y=round(h*row/4)
            joint.line((0,y,w,y),fill=(166,148,127),width=1)
            joint.line((0,y+1,w,y+1),fill=(239,220,188),width=1)
        return stone
    if name=="mast_lens":
        v,u=np.mgrid[0:h,0:w]
        cross=1.-np.abs(u/(w-1)*2.-1.)**2
        bars=np.maximum(0,1-np.abs(np.sin(np.pi*v/(h/5.)))*16)
        rgb=np.array([182,130,74])+cross[:,:,None]*np.array([62,70,78])-bars[:,:,None]*52
        return Image.fromarray(np.uint8(np.clip(rgb,0,255)))
    if name.startswith("poster"):
        return ImageOps.fit(Image.open(POSTERS/("skyport.png" if name=="poster1" else "jupiter.png")).convert("RGB"),size)
    ink=Image.new('RGB',size,DARK if name in ["quay","badge"] else PAPER)
    d=ImageDraw.Draw(ink)
    if name=="name":
        spaced(d,"MERIDIAN TICKETS",(w*.50,h*.47),font(h*.81,True),h*.18,INK)
        for side in [-1,1]:
            mid=w*(.5+side*.398)
            for n in range(3):
                yy=h*(.39+n*.105); span=h*(.68-.12*n)
                d.line((mid-span,yy,mid+span,yy),fill=INK,width=max(2,int(h*.042)))
    elif name in ["tickets","reserve","routes","quay"]:
        word={"tickets":"01   TICKETS","reserve":"02   RESERVATIONS","routes":"03   ENQUIRIES","quay":"FOUNTAIN QUAY"}[name]
        spaced(d,word,(w*.5,h*.48),font(h*.57,True),1,LIGHT if name=="quay" else INK)
    elif name=="ticketslip":
        d.rectangle((6,6,w-7,h-7),outline=(157,89,61),width=4)
        d.text((w*.47,h*.33),"MERIDIAN",font=font(h*.27,True),fill=INK,anchor="mm")
        d.text((w*.47,h*.70),"PASSAGE   0274",font=font(h*.13),fill=INK,anchor="mm")
        d.line((w*.84,8,w*.84,h-8),fill=INK,width=2)
    elif name=="labels":
        for i,n in enumerate(["A–D","E–H","I–M","N–R","S–Z"]):
            x=w*(i+.50)/5
            d.rounded_rectangle((x-w*.079,1,x+w*.079,h-2),radius=2,outline=GOLD,fill=PAPER,width=2)
            d.text((x,h*.47),n,fill=INK,font=font(h*.56,True),anchor="mm")
    elif name=="escutcheon":
        d.rectangle((0,0,w,h),fill=(153,119,73))
        d.rounded_rectangle((w*.035,h*.08,w*.965,h*.92),radius=5,fill=(197,155,92))
        d.rectangle((w*.224,h*.276,w*.776,h*.724),fill=PAPER)
        d.text((w*.50,h*.495),"INDEX",font=font(h*.27,True),fill=INK,anchor="mm")
    elif name in ["fare","dial"]:
        d.rectangle((4,4,w-5,h-5),outline=INK,width=3)
        if name=="fare":
            d.text((w*.5,h*.18),"QUAY  /  TARIFF",font=font(h*.20,True),fill=INK,anchor="mm")
            for i,line in enumerate(["LOCAL     02","RETURN     04","CIRCUIT     06"]):
                d.text((w*.5,h*(.43+.19*i)),line,font=font(h*.15),fill=INK,anchor="mm")
        else:
            d.rectangle((w*.08,h*.18,w*.92,h*.82),fill=INK)
            spaced(d,"0 2 7 4",(w*.5,h*.49),font(h*.42,True),0,LIGHT)
    elif name=="vent":
        ink.paste((57,69,65),(0,0,w,h));d=ImageDraw.Draw(ink)
        for y in range(7,h-2,9):
            d.line((8,y,w-9,y),fill=(132,132,107),width=2);d.line((8,y+2,w-9,y+2),fill=(37,46,45),width=3)
    return ink

BASE={
    "ivory":((225,214,188),.36), "stone":((182,177,157),.59),
    "enamel":((55,54,57),.32), "nickel":((196,193,182),.22),
    "claret":((146,47,39),.20), "vermilion":((196,78,43),.24),
    "fluting":((229,211,178),.36),
    "brass":((223,177,99),.25), "glass":((221,149,63),.19),
    "soffit":((223,201,166),.49), "seal":((53,45,45),.61),
    "shadow":((65,43,30),.46), "opal":((251,221,165),.25),
    "paper":((227,211,169),.74),"oxblood":((125,61,53),.48),"linen":((167,143,110),.63)}

def build(out):
    plan=json.loads((GAME/"records/harbour_plan.json").read_text())
    network=draw_map(plan)
    network.save(out/"meridian_rail_map.png",optimize=True)
    dial_face(512,512,font).save(out/"meridian_dial.jpg",quality=95,subsampling=0,optimize=True)
    rng=np.random.default_rng(2704)
    colour=Image.new("RGB",SIZE,LIGHT)
    response=Image.new("RGBA",SIZE,(128,128,120,255))
    for name,(a,b,c,e) in RECT.items():
        w,h=c-a-10,e-b-10
        if name=="map":
            tile=network.resize((w,h),Image.Resampling.LANCZOS)
            rough=.68
        elif name=="board":
            tile=station_directory(plan["rail"],w,h)
            rough=.39
        elif name in BASE:
            rgb,rough=BASE[name]; tile=Image.new("RGB",(w,h),rgb)
        else:
            tile=artwork(name,w,h);rough=.45
            if name in ['name','badge','tickets','routes','reserve','quay']:rough=.28
        paint=np.asarray(tile).astype(float)
        yy,xx=np.mgrid[:h,:w]
        micro=rng.normal(0,1,(h,w))
        height=micro*.035
        if name in ['nickel','brass']:height=rng.normal(0,.09,(h,1))+.02*micro
        if name=='walnut':height=(paint.mean(axis=2)-85)*.010
        if name=='quay_stone':
            height=(paint.mean(axis=2)-198)*.023
            rough=.46
        if name in ['name','badge','quay','reserve','tickets','routes']:height=(paint[:,:,0]-50)*.012
        if name=='glass':
            crown=np.sin(np.pi*yy/(h-1))
            feet=np.cos(np.pi*yy/(h-1))**8
            paint+=(crown*18-feet*34)[:,:,None]*np.array([.7,1.0,.82])
        if name in ("ivory","claret","vermilion","brass","nickel","soffit"):
            master="stone" if name in ("ivory","soffit") else "metal"
            stone=Image.open(GAME/("assets/finish_"+master+".png")).getchannel("B")
            texture=np.asarray(stone.resize((w,h),Image.Resampling.LANCZOS),dtype=float)/255.-.5
            paint+=texture[:,:,None]*(46. if master=="stone" else 29.)
            height+=texture*(1.6 if master=="stone" else .48)
        if name=="clock":
            height=np.clip((185.-paint.mean(axis=2))*.041,0,3.)
            rough=.27
        if name=='fluting':
            wave=np.cos((xx+.5)/w*math.tau*4)
            height=wave*3.9
            paint+=(wave*4.)[:,:,None]
        if name in ('name','tickets','reserve','routes'):
            # Fired lettering on an opaline fascia, brightest through its middle.
            paint+=((np.sin(np.pi*yy/(h-1))-.3)*12)[:,:,None]
        dy,dx=np.gradient(height)
        n=np.dstack((-dx*.28,dy*.28,np.ones_like(dx)));n/=np.linalg.norm(n,axis=2,keepdims=True)
        xy=(n[:,:,:2]*.5+.5)*255
        ao=np.ones((h,w))*255
        if name=="escutcheon":
            bake=Image.open(Path(__file__).with_name("plate_relief.png")).resize((w,h),Image.Resampling.LANCZOS)
            relief=np.asarray(bake).astype(float)
            xy=relief[:,:,:2]
            ao=np.maximum(125.,relief[:,:,2])
            rough=.31
        packed=np.dstack((xy,rough*255+micro*.9+height,ao))
        col=np.clip(paint+micro[:,:,None]*.42,0,255).astype('uint8')
        for target,arr in [(colour,col),(response,np.clip(packed,0,255).astype('uint8'))]:
            target.paste(Image.fromarray(np.pad(arr,((5,5),(5,5),(0,0)),mode='edge')),(a,b))
    colour.save(out/'ticket_office_colour.jpg',quality=90,subsampling=0,optimize=True)
    # Filter each data channel independently. AO is unrelated to colour opacity.
    bands=[ch.resize((512,512),Image.Resampling.LANCZOS) for ch in response.split()]
    Image.merge("RGBA",bands).save(out/'ticket_office_surface.png',optimize=True)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out",type=Path,nargs="?",default=GAME/"records")
    parser.add_argument("--plate-bake",type=Path,help="Update the packed drawer relief from the master normal and AO bake")
    args=parser.parse_args()
    if args.plate_bake:
        n=Image.open(args.plate_bake/"normal.png").convert("RGB")
        ao=Image.open(args.plate_bake/"ao.png").convert("RGB")
        Image.merge("RGB",(n.getchannel("R"),n.getchannel("G"),ao.getchannel("R"))).save(
            Path(__file__).with_name("plate_relief.png"),optimize=True)
    build(args.out)
