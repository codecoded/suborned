"""Bake Civic Records' stationary light pools and two reflection lobes into one 256 px sheet."""
import math
from pathlib import Path
from PIL import Image, ImageFilter

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"game/records/records_room_light.png"
# Measured emitters: public door, reader, eastern sconces, index lamps, stair window and passage.
LAMPS=[(-.92,1.98,-12.5,.64,.78),(3.05,3.24,-14.36,.91,1.3),(3.05,3.24,-11.61,.91,1.3),
       (-2.48,3.88,-12.4,1.1,1.5),(1.22,3.88,-12.4,1.1,1.5),(.24,6.67,-14.33,.72,.73),
       (-5.06,5.2,-18.8,1.1,1.6),(-7.72,8.45,-15.3,.91,1.6),(-1.64,7.55,-14.9,.75,.9)]
LAMPS += [(-2.39,11.20,z,.86,1.38) for z in (-15.9,-19.8,-23.07)]

def light_at(x,y,z):
    window=math.exp(-.20*abs(x+8.1)-.42*abs(z+18.65)-.08*abs(y-5.6))
    door=math.exp(-.16*abs(x)-.32*abs(z+6.25)-.26*abs(y-2.))
    glow=sum(power/(1+((x-a)**2+(y-b)**2+(z-c)**2)/(radius*radius))**1.48 for a,b,c,power,radius in LAMPS)
    return tuple(min(255,round(255*v)) for v in (.16+.32*door+.19*window+.65*glow,.14+.27*door+.21*window+.39*glow,.13+.21*door+.27*window+.20*glow))

def probe(u,v):
    phi=(u-.5)*math.tau
    elevation=(.5-v)*math.pi
    x=math.sin(phi)*math.cos(elevation); y=math.sin(elevation); z=math.cos(phi)*math.cos(elevation)
    base=(.19,.13,.086) if y<-.1 else (.15,.112,.085)
    if y>.44: base=(.32,.23,.145)
    window=(max(0.,-x)**9+max(0.,z)**13)*math.exp(-((y-.13)/.46)**4)
    frame=1-.76*math.exp(-((math.sin(phi*15)/.18)**2))
    cove=math.exp(-((y-.61)/.047)**2)*(.47+.53*math.cos(phi*2)**2)
    lamp=sum(max(0.,x*math.sin(a)*.82+y*.57+z*math.cos(a)*.82)**160 for a in (.24,1.9,3.5,5.2))
    return tuple(round(255*math.sqrt(min(2.4,max(0.,b+w*window*frame+c*cove+l*lamp))/2.4)) for b,w,c,l in zip(base,(.94,1.03,1.15),(1.12,.75,.39),(1.9,1.43,.84)))

def main():
    atlas=Image.new("RGB",(256,256))
    for height in range(16):
        for j in range(64):
            z=-24.6+min(1,max(0,(j-1)/61))*21.2
            for i in range(32):
                x=-8.55+min(1,max(0,(i-1)/29))*17.1
                atlas.putpixel((height%4*32+i,height//4*64+j),light_at(x,height,z))
    reflection=Image.new("RGB",(128,128))
    for j in range(128):
        for i in range(128):
            reflection.putpixel((i,j),probe((i+.5)/128,(j+.5)/128))
    atlas.paste(reflection,(128,0))
    atlas.paste(reflection.filter(ImageFilter.GaussianBlur(3.8)),(128,128))
    atlas.save(OUT,optimize=True)

if __name__=="__main__":
    main()
