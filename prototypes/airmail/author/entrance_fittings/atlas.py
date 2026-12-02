"""Print the signs and bake the rolled metal, lettering relief and opal flutes."""
from functools import lru_cache
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

AUTHOR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AUTHOR))
from harbour_stock import cut

RECORDS = AUTHOR.parent / "game/records"
FONTS = AUTHOR.parents[2] / "presentation/assets/fonts"
SIZE = (1024, 512)
# Pixel rectangles include a gutter on all four sides. Geometry maps to the inner print.
RECT = {
    "directory": (0, 0, 320, 320), "department": (0, 320, 320, 414),
    "letters": (0, 414, 320, 462), "waybills": (0, 464, 320, 512),
    "address": (320, 0, 520, 268), "closed": (320, 268, 520, 320),
    "open": (320, 320, 520, 372), "seal": (328, 376, 456, 504),
    "clock_tablet": (528, 0, 872, 106), "gallery_tablet": (528, 106, 872, 212),
    "dispatch_tablet": (528, 212, 872, 318), "parcel_tablet": (528, 318, 872, 424),
    "shadow": (528, 426, 626, 512), "oxide": (628, 426, 740, 512),
    "bronze": (880, 0, 1024, 128), "brass": (880, 128, 1024, 256),
    "lapis": (880, 256, 1024, 384), "opal": (880, 384, 1024, 512),
}
GUTTER = 5
STOCK = {
    "bronze": ((136,106,75), "nickel", .43), "brass": ((197,168,119), "nickel", .265),
    "oxide": ((75,54,38), "nickel", .56), "shadow": ((32,29,29), "enamel", .70),
    "lapis": ((28,54,85), "enamel", .34), "opal": ((235,228,206), "porcelain", .25),
}
TABLETS = {
    "clock_tablet": ("08", "CLOCK HALL", "SKYTRAIN CONCOURSE", (36,59,83)),
    "gallery_tablet": ("04", "EXCHANGE", "PUBLIC GALLERY", (91,55,47)),
    "dispatch_tablet": ("16", "DISPATCH", "RECEIVING OFFICE", (111,51,37)),
    "parcel_tablet": ("02", "PARCEL OFFICE", "ZEPHYR HALL", (54,66,74)),
}


def uv(name, u, v):
    x, y, r, b = RECT[name]
    pad = GUTTER + .5
    return ((x+pad+u*(r-x-2*pad))/SIZE[0], (y+pad+v*(b-y-2*pad))/SIZE[1])


@lru_cache(maxsize=128)
def face(size, style):
    if style == "serif":
        for name in ("/System/Library/Fonts/Supplemental/Baskerville.ttc", "DejaVuSerif.ttf"):
            try:
                return ImageFont.truetype(name, size)
            except OSError:
                continue
    return ImageFont.truetype(str(FONTS / ("Barlow-Regular.ttf" if style == "body" else "Barlow-SemiBold.ttf")), size)


def typeset(name, width, height, base):
    s = 2
    im = Image.new("RGB", (width*s,height*s), base)
    relief = Image.new("L", im.size, 128)
    d, emboss = ImageDraw.Draw(im), ImageDraw.Draw(relief)
    gold, ivory, ink = (224,184,112), (248,230,191), (63,47,37)
    def pt(x,y):
        return (int(x*im.width), int(y*im.height))
    def rule(a,b,colour=gold):
        d.line([pt(*a),pt(*b)], fill=colour, width=s)
    def words(x,y,value,h,colour,style="caps",anchor="mm",raised=False):
        font=face(max(7,round(h*im.height)),style)
        origin=pt(x,y)
        if raised:
            d.text((origin[0]+s,origin[1]+s),value,font=font,anchor=anchor,fill=(70,46,29))
            emboss.text(origin,value,font=font,anchor=anchor,fill=196)
        d.text(origin,value,font=font,anchor=anchor,fill=colour)
    def border(colour):
        d.rounded_rectangle([pt(.024,.035),pt(.976,.965)],radius=6*s,outline=colour,width=s)
    def orbital(x,y,r):
        cx,cy=pt(x,y);size=int(r*min(im.size))
        # Three file dividers repeat the fins on the archive tower's seal.
        for side,length in [(-1,.77),(0,1.0),(1,.83)]:
            dx=side*.24*size
            d.line([(cx+dx*1.65,cy-size*length),(cx+dx*.42,cy+.57*size)],fill=gold,width=2*s)
        d.ellipse([cx-size,cy-.34*size,cx+size,cy+.34*size],outline=gold,width=2*s)
        d.ellipse([cx-.17*size,cy-.17*size,cx+.17*size,cy+.17*size], fill=ivory)

    if name == "address":
        border(gold)
        words(.5,.13,"RECORDS SQUARE",.073,ivory)
        words(.5,.45,"18",.54,ivory,"serif",raised=True)
        rule((.28,.71),(.72,.71)); orbital(.5,.843,.124)
    elif name == "department":
        border(gold)
        words(.5,.37,"PUBLIC",.31,ivory,raised=True)
        words(.5,.68,"RECORDS",.31,ivory,raised=True)
    elif name == "directory":
        words(.5,.12,"CIVIC RECORDS",.106,ink,"serif")
        words(.5,.23,"D I R E C T O R Y",.060,ink)
        rule((.08,.29),(.92,.29),(149,107,66))
        for n,(service,where) in enumerate([("Enquiries","FRONT DESK"),("Reading room","INSIDE"),
                                             ("File requests","AT COUNTER"),("Letters","SLOT BELOW")]):
            y=.39+n*.147
            words(.075,y,service,.071,ink,"serif","lm")
            words(.925,y,where,.052,ink,"caps","rm")
            rule((.075,y+.057),(.925,y+.057),(177,155,119))
    elif name in TABLETS:
        number,title,sub,_=TABLETS[name]
        border(gold);rule((.265,.17),(.265,.83))
        words(.143,.48,number,.66,ivory,"serif",raised=True)
        words(.313,.37,title,.315,ivory,anchor="lm",raised=True)
        words(.315,.70,sub,.17,gold,anchor="lm")
    elif name == "seal":
        orbital(.5,.53,.37)
    elif name in ("closed","open"):
        words(.5,.49,"BY APPOINTMENT" if name=="closed" else "READING ROOM OPEN",.45,ivory)
    elif name in ("letters","waybills"):
        words(.5,.49,"CORRESPONDENCE" if name=="letters" else "W A Y B I L L S",.65,ivory,raised=True)
    if name in TABLETS or name in ("address","department"):
        radius=max(1.5*s,min(im.size)*.017)
        for x in (.061,.939):
            for y in (.075,.925):
                cx,cy=pt(x,y)
                d.ellipse((cx-radius,cy-radius,cx+radius,cy+radius),fill=(113,84,53),outline=gold,width=s)
                d.line((cx-radius*.45,cy+radius*.24,cx+radius*.45,cy-radius*.24),fill=ink,width=s)
    return im.resize((width,height),Image.Resampling.LANCZOS), relief.resize((width,height),Image.Resampling.LANCZOS)


def build():
    ink=Image.new("RGB",SIZE,(65,52,43)); finish=Image.new("RGB",SIZE,(128,128,120))
    for name,(x,y,r,b) in RECT.items():
        w,h=r-x-2*GUTTER,b-y-2*GUTTER
        surface={"address":"lapis","seal":"bronze","closed":"oxide","open":"lapis"}.get(name,name)
        base,stock,rough=STOCK.get(surface,STOCK["bronze"])
        if name in TABLETS: base,stock,rough=TABLETS[name][3],"enamel",.32
        if name=="directory":base,stock,rough=(221,203,163),"porcelain",.51
        art,height=typeset(name,w,h,base)
        yy,xx=np.mgrid[:h,:w]
        pitch=.65/max(w,h)
        grain=cut(stock,xx*pitch,yy*pitch,pitch)
        matte=np.asarray(art,dtype=float)+grain[:,:,None]*(1.9 if name=="directory" else 6.8)
        relief=np.asarray(height.filter(ImageFilter.GaussianBlur(.50)),dtype=float)/255.
        relief=relief*2.4 + grain*.085
        if name=="opal":
            groove=np.cos(2*np.pi*xx/w*21)
            matte+=groove[:,:,None]*np.array([7.,10.,13.])
            relief+=groove*.88
        dy,dx=np.gradient(relief)
        normal=np.dstack((.5-dx*.75,.5+dy*.75,rough-grain*.033+0*dx))
        for sheet,pixels in ((ink,matte),(finish,np.clip(normal,0,1)*255)):
            # Extrude each printed edge into its own gutter before generating mips.
            tile=np.pad(np.uint8(np.clip(pixels,0,255)),((GUTTER,GUTTER),(GUTTER,GUTTER),(0,0)),mode="edge")
            sheet.paste(Image.fromarray(tile),(x,y))
    ink.save(RECORDS/"entrance_print.png",optimize=True)
    finish.resize((512,256),Image.Resampling.LANCZOS).save(RECORDS/"entrance_finish.png",optimize=True)


if __name__=="__main__":
    build()
