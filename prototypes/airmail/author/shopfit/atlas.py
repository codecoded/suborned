"""Build the Meridian print, finish and relief sheets from the original Harbour artwork."""
import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

from surfaces import GAME, PROJECT, RECT, SIZE

POSTERS = PROJECT / "tools/decokit/art/posters"
DARK = (19,62,62)
LIGHT = (246,232,195)
GOLD = (201,157,87)
PAPER = (228,215,181)
INK = (39,58,57)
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
    if name=="walnut": return crop_ratio(Image.open(GAME/'records/cafe_walnut.jpg').convert('RGB'),3.,size)
    if name.startswith("poster"):
        return ImageOps.fit(Image.open(POSTERS/("skyport.png" if name=="poster1" else "jupiter.png")).convert("RGB"),size)
    ink=Image.new('RGB',size,DARK if name in ["name","tickets","reserve","routes","quay","badge"] else PAPER)
    d=ImageDraw.Draw(ink)
    if name=="name":
        spaced(d,"MERIDIAN TICKETS",(w*.50,h*.48),font(h*.76,True),h*.105,LIGHT)
        for side in [-1,1]:
            mid=w*(.5+side*.398)
            for n in range(3):
                yy=h*(.39+n*.105); span=h*(.68-.12*n)
                d.line((mid-span,yy,mid+span,yy),fill=GOLD,width=max(2,int(h*.045)))
    elif name in ["tickets","reserve","routes","quay"]:
        word={"tickets":"01   TICKETS","reserve":"02   RESERVATIONS","routes":"03   ENQUIRIES","quay":"FOUNTAIN QUAY"}[name]
        spaced(d,word,(w*.5,h*.50),font(h*.52,True),1,LIGHT)
    elif name=="badge":
        for rim,color in [(0,GOLD),(.032,INK),(.054,LIGHT),(.070,DARK)]:
            d.ellipse((w*rim,h*rim,w*(1-rim)-1,h*(1-rim)-1),fill=color)
        d.text((w*.50,h*.49),'M',font=font(h*.69),fill=LIGHT,anchor="mm")
    elif name=="clock":
        mid=w*.5; radius=w*.47
        d.ellipse((w*.025,h*.025,w*.975,h*.975),fill=PAPER,outline=INK,width=6)
        for k in range(60):
            a=math.tau*k/60; depth=.12 if k%5==0 else .045
            def pt(r):return mid+math.sin(a)*r,h*.5-math.cos(a)*r
            d.line((*pt(radius*(1-depth)),*pt(radius*.97)),fill=INK,width=4 if k%5==0 else 1)
        d.line((w*.28,h*.35,w*.5,h*.5,w*.68,h*.23),fill=INK,width=5)
        d.ellipse((w*.48,h*.48,w*.52,h*.52),fill=GOLD)
    elif name in ["board","map"]:
        d.rectangle((3,3,w-4,h-4),outline=(152,135,101),width=3)
        d.rectangle((8,8,w-9,int(h*.18)),fill=DARK)
        d.text((w*.5,h*.093),'MERIDIAN ROUTES' if name=='map' else 'CITY SERVICES',
               font=font(w*.085,True),anchor='mm',fill=LIGHT)
        if name=='map':
            for t in range(6):
                x=w*(.08+t*.17);d.line((x,h*.23,x,h*.83),fill=(203,197,173),width=1)
            for y in [.3,.42,.54,.66,.78]:d.line((w*.05,h*y,w*.95,h*y),fill=(203,197,173),width=1)
            for pts,col in [
                ([(.09,.47),(.27,.47),(.39,.59),(.72,.59),(.87,.43)],(140,67,46)),
                ([(.10,.76),(.23,.76),(.39,.59),(.52,.46),(.84,.46)],(32,110,109)),
                ([(.25,.29),(.35,.29),(.52,.46),(.64,.34),(.90,.34)],(159,121,43))]:
                scaled=[(int(w*x),int(h*y)) for x,y in pts]
                d.line(scaled,fill=col,width=6)
                for x,y in scaled:
                    d.ellipse((x-4,y-4,x+4,y+4),fill=LIGHT,outline=INK,width=2)
            d.text((w*.08,h*.35),"CROWN",font=font(w*.038,True),fill=INK)
            d.text((w*.47,h*.65),"CLOCK HALL",font=font(w*.041,True),fill=INK)
            d.text((w*.5,h*.90),"CIVIC   /   SPHERE   /   SUNSET",font=font(w*.044,True),fill=INK,anchor='mm')
        else:
            for i,s in enumerate(["CLOCK HALL","ROCKET MARKET","CROWN CIRCUS","SUNSET PROMENADE","WESTERN PARK"]):
                y=int(h*(.27+.133*i));d.text((w*.07,y),s,font=font(w*.078,True),fill=INK,anchor="lm")
                d.line((w*.07,y+h*.066,w*.92,y+h*.066),fill=(157,146,121),width=2)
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
    "enamel":((18,76,76),.24), "nickel":((177,181,170),.25),
    "brass":((201,160,99),.29), "glass":((64,107,115),.18),
    "soffit":((201,187,156),.49), "seal":((40,51,50),.61),
    "shadow":((65,43,30),.46), "opal":((251,221,165),.25),
    "paper":((227,211,169),.74),"oxblood":((133,65,47),.48),"linen":((95,117,109),.63)}

def build(out):
    rng=np.random.default_rng(2704)
    colour=Image.new("RGB",SIZE,LIGHT)
    response=Image.new("RGBA",SIZE,(128,128,120,255))
    for name,(a,b,c,e) in RECT.items():
        w,h=c-a-10,e-b-10
        if name in BASE:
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
        if name in ['name','badge','quay','reserve','tickets','routes']:height=(paint[:,:,0]-50)*.012
        if name=='glass':
            # A pale inner rib and the dark glazing gaskets seen through each wired pane.
            inner_rib=(.5+.5*np.cos(xx/(w-1)*math.tau*8))**13
            edge=np.abs(2*yy/(h-1)-1)
            paint+=(inner_rib*7-edge**3*14)[:,:,None]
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
