"""Reusable floor stamps. Static pigment, wear and roughness are printed into the court master."""
from math import cos, sin, radians
from pathlib import Path
import json
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates

N = 256
NAMES = ("HeelTurn", "BootPolish", "RubberDrag", "CrateFeet", "Silt", "WaterTide",
         "SoilSpill", "RustWeep", "PressInk", "BagChalk", "Dock02", "StoneSpall")
# Pigment, roughness, relief in metres. Wear blends into the existing stone colour and finish.
FINISH = (
    ((62,62,53),.48,-.0002), ((150,140,122),.28,-.0002), ((53,56,50),.46,0),
    ((92,83,62),.62,-.0006), ((105,97,74),.75,.0001), ((100,119,108),.21,0),
    ((89,80,50),.83,.0005), ((132,78,41),.74,.0003), ((49,47,49),.40,.0002),
    ((217,203,167),.77,.0001), ((212,183,126),.67,.0002), ((125,121,104),.78,-.0025)
)


def font(size, bold=True):
    candidates = (('/System/Library/Fonts/Supplemental/Arial Bold.ttf','/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf')
                  if bold else ('/System/Library/Fonts/Supplemental/Arial.ttf','/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
    return ImageFont.truetype(next(str(p) for p in map(Path,candidates) if p.is_file()),size)


def atlas():
    y,x = (np.mgrid[:N,:N]+.5-N/2)/(N/2)
    result = {}
    for i,name in enumerate(NAMES):
        rng = np.random.default_rng(19821+i)
        fine = rng.normal(size=(N,N))
        cloud = gaussian_filter(fine,5.6); cloud /= cloud.std()
        medium = gaussian_filter(fine,1.4); medium /= medium.std()
        imprint = Image.new('L',(N,N))
        d = ImageDraw.Draw(imprint)
        if name == "HeelTurn":
            for j in range(9):
                ox,oy=rng.integers(-37,37,2); a=int(rng.integers(-20,80))
                d.arc((59+ox,71+oy,164+ox,168+oy),a,a+int(rng.integers(39,104)),fill=int(rng.integers(82,190)),width=int(rng.integers(2,7)))
        elif name == "BootPolish":
            for j in range(34):
                ox,oy=rng.integers(40,214,2)
                d.line([(ox,oy),(ox+int(rng.integers(2,11)),oy-int(rng.integers(10,34)))],fill=int(rng.integers(45,110)),width=int(rng.integers(3,9)))
        elif name == "RubberDrag":
            ry=(y+.28*x*x-.49)
            mask=np.exp(-((abs(ry+.53)-.33)/.056)**2)*np.exp(-abs(x*1.22)**4)
            imprint=Image.fromarray(np.uint8(210*mask))
        elif name=="CrateFeet":
            for px,py in [(50,56),(185,54),(48,174),(181,175)]:
                d.polygon([(px,py),(px+23,py-2),(px+28,py+8),(px+4,py+12)],fill=160)
                for j in range(5):
                    ox=int(rng.integers(1,23))
                    d.line((px+ox,py,px+ox-10,py+int(rng.integers(12,32))),fill=127,width=2)
        elif name in ("Silt","WaterTide","SoilSpill"):
            pool=np.sqrt((x+.12*np.sin(y*5))**2+(y-.04*np.cos(x*8))**2)+cloud*.054
            if name=="WaterTide":
                mask=.54*np.clip((.74-pool)*5,0,1)+.4*np.exp(-((pool-.76)/.042)**2)
            elif name=="Silt":
                trail=y+.31*x*x+.056*cloud
                mask=np.exp(-abs(trail)/.16)*np.exp(-abs(x*1.16)**4)*(.71+.17*medium)
            else:
                mask=np.clip((.68-pool)*2.5,0,1)*np.clip(.36+.33*cloud+.38*medium,0,1)
            imprint=Image.fromarray(np.uint8(255*mask.clip(0,1)))
        elif name=="RustWeep":
            for j in range(28):
                px=round(rng.normal(128,27));start=int(rng.integers(23,60))
                length=int(rng.integers(23,156))
                d.line([(px,start),(px+2,start+length//2),(px-4,start+length)],fill=int(rng.integers(50,160)),width=int(rng.integers(1,7)))
        elif name=="PressInk":
            for j in range(90):
                px,py=rng.normal((117,125),(33,32))
                sz=float(rng.lognormal(1.02,.79))
                d.ellipse((px-sz*1.4,py-sz,px+sz*1.4,py+sz),fill=int(rng.integers(75,225)))
            # The tipped tin leaves one pooled edge, a short swipe and satellite drops.
            angle=np.arctan2(y+.04,x+.11)
            rim=np.hypot((x+.11)*.82,y+.04)-(.31+.050*np.sin(angle*5)+.026*np.sin(angle*9))
            pool=np.uint8(212*np.clip((-rim+.032*cloud)/.07+.25,0,1))
            imprint=Image.fromarray(np.maximum(np.asarray(imprint),pool))
            d=ImageDraw.Draw(imprint)
            d.arc((87,95,206,171),-8,125,fill=175,width=11)
            for j in range(4):
                d.line((129,126+j*2,193-j*6,143+j*3),fill=165-j*16,width=3)
        elif name=="BagChalk":
            d.text((126,125),"7 / 12",font=font(58, False),anchor='mm',fill=196)
            d.line((49,158,188,151),fill=112,width=2)
        elif name=="Dock02":
            d.text((128,121),"02",font=font(148),anchor='mm',fill=233)
            d.rectangle((34,46,46,70),fill=170);d.rectangle((210,170,223,197),fill=160)
            for pos in [85,137,168]:d.rectangle((pos,38,pos+4,197),fill=0)
        else:
            for j in range(6):
                p=np.array((rng.integers(40,96),rng.integers(85,171)))
                line=[tuple(p)]
                for _ in range(9):
                    p=p+rng.integers((4,-10),(15,10));line.append(tuple(p))
                d.line(line,fill=166,width=int(rng.integers(1,4)))
                if j<3:d.polygon([line[1],(line[2][0],line[2][1]+5),line[4]],fill=150)
        mask=np.asarray(imprint,dtype='f')/255.
        erode=np.clip(.78+.22*cloud+.23*medium+.09*fine,.04,1.)
        edge=np.clip((1.-np.maximum(abs(x),abs(y)))*9,0,1)
        result[name]=(mask*erode*edge,FINISH[i])
    return result


# Anchors refer to the door, drain, pile or wheel which creates the mark.
# Width and length are metres. Positive rotation is clockwise on the X/Z survey.
# The game uses this same survey to place the tube and removable iron lids.
SERVICES = json.loads((Path(__file__).resolve().parents[1] / "game" / "court_services.json").read_text())
POST_X, POST_Z = SERVICES["post"]["pedestal"]
LID_X, LID_Z = SERVICES["post"]["cover"]

GROUPS = {
    'Evening Post counter and queue': [
        ('BootPolish',-11.80,-21.70,2.50,1.05,-6,.94),('HeelTurn',-12.2,-20.96,1.30,1.04,16,.83),
        ('HeelTurn',-10.82,-21.50,.97,.83,70,.66),('BootPolish',-9.3,-17.45,1.73,.96,22,.68),
        ('HeelTurn',-9.0,-17.14,.89,.82,-24,.78),('StoneSpall',-10.21,-17.81,1.29,.73,78,.84),
        ('RustWeep',POST_X+.04,POST_Z+.34,.46,.65,0,.59),('Silt',POST_X,POST_Z-.34,.80,.38,2,.65),
        ('RustWeep',LID_X-.44,LID_Z+.18,.40,.67,31,.63),('StoneSpall',LID_X+.46,LID_Z+.22,.66,.39,3,.75),
        ('BootPolish',-11.28,-16.85,1.69,1.13,-19,.71)],
    'Florist barrow and drain': [
        ('WaterTide',-8.30,-21.01,2.35,1.22,21,.98),('SoilSpill',-7.94,-20.74,1.31,.97,-12,.98),
        ('SoilSpill',-9.10,-21.49,.60,.63,25,.81),('Silt',-7.37,-20.98,2.54,.77,-11,.95),
        ('WaterTide',-6.37,-20.98,1.27,.58,36,.76),('Silt',-5.82,-21.24,1.60,.38,-1,.92),
        ('BootPolish',-5.90,-21.67,1.79,.87,-22,.69),('HeelTurn',-6.06,-20.66,.88,.73,-62,.73)],
    'Bindery, handtruck and shutter': [
        ('PressInk',-5.71,-16.97,1.60,1.18,-28,.98),('PressInk',-5.58,-17.67,.65,.51,16,.88),
        ('BootPolish',-5.61,-17.24,1.22,.91,50,.80),('RubberDrag',-5.43,-15.48,2.18,.85,-34,.85),
        ('CrateFeet',4.95,-17.38,1.45,.87,6,.91),('PressInk',5.48,-17.46,1.04,.70,113,.89),
        ('HeelTurn',4.04,-14.15,1.01,.72,48,.80),('RubberDrag',4.74,-14.65,2.36,1.12,-7,.75),
        ('RubberDrag',7.24,-15.21,2.61,.94,-28,.89),('CrateFeet',6.98,-19.32,1.90,1.08,-5,.89),
        ('RubberDrag',8.69,-19.05,2.39,1.15,85,.87),('Dock02',9.59,-20.52,1.32,1.04,-1,.94),
        ('BagChalk',9.73,-20.12,.67,.46,-9,.88),('BootPolish',8.72,-21.45,2.10,1.13,6,.90),
        ('RustWeep',3.01,-20.47,.37,1.33,77,.84),('Silt',13.56,-18.97,2.17,.45,89,.87),
        ('CrateFeet',12.15,-20.86,1.51,.97,18,.88),('StoneSpall',10.67,-19.43,1.36,.80,78,.79)],
    'Returns window and awning': [
        ('BagChalk',12.73,-12.27,.86,.53,17,.85),('CrateFeet',11.45,-12.61,1.53,.94,3,.88),
        ('BootPolish',11.92,-13.14,2.16,.86,-4,.84),('SoilSpill',12.63,-12.45,.61,.53,9,.80),
        ('WaterTide',11.08,-12.19,1.11,.71,33,.79),('HeelTurn',9.96,-12.8,.91,.75,-18,.75),
        ('StoneSpall',13.93,-16.05,.84,.41,78,.82)],
    'West goods entrance and news cart': [
        ('RubberDrag',-8.88,-12.32,1.63,1.06,12,.90),('CrateFeet',-8.04,-11.81,1.55,.85,3,.84),
        ('Silt',-8.13,-11.58,1.74,.55,-2,.71),('HeelTurn',-10.05,-11.81,.75,.66,25,.70),
        ('Silt',-8.92,-11.66,1.38,.36,2,.61)],
    'Booking platform, bench and municipal barrow': [
        ('BootPolish',3.70,4.29,2.04,.79,-3,.92),('HeelTurn',4.66,4.32,.79,.67,-12,.76),
        ('RustWeep',9.24,3.18,.40,.57,7,.64),('RubberDrag',13.88,5.16,1.55,.71,12,.82),
        ('WaterTide',13.00,6.12,2.20,.50,0,.87),('Silt',-5.77,6.28,1.93,.44,-3,.90),
        ('BootPolish',5.97,1.75,1.50,.71,80,.86)]
}


def apply(colour, rough, heights, x0, z0, unit):
    catalogue=atlas()
    for group in GROUPS.values():
        for name,x,z,w,h,degrees,strength in group:
            r=np.hypot(w,h)*.5
            x1=max(0,int((x-r-x0)/unit));x2=min(rough.shape[1],int((x+r-x0)/unit)+1)
            y1=max(0,int((z-r-z0)/unit));y2=min(rough.shape[0],int((z+r-z0)/unit)+1)
            iz,ix=np.mgrid[y1:y2,x1:x2];dx=x0+(ix+.5)*unit-x;dz=z0+(iz+.5)*unit-z
            a=radians(degrees);u=(dx*cos(a)+dz*sin(a))/w+.5;v=(-dx*sin(a)+dz*cos(a))/h+.5
            mask,(pigment,finish,relief)=catalogue[name]
            alpha=strength*map_coordinates(mask,[(N-1)*v,(N-1)*u],order=1,mode='constant')
            region=colour[y1:y2,x1:x2]
            region+=(np.array(pigment)-region)*alpha[:,:,None]
            gloss=rough[y1:y2,x1:x2];gloss+=(finish-gloss)*alpha
            heights[y1:y2,x1:x2]+=relief*alpha


def export(out):
    sheet=Image.new('RGBA',(4*N,3*N));values=Image.new('RGBA',sheet.size)
    for i,(name,(mask,(colour,rough,relief))) in enumerate(atlas().items()):
        tile=Image.new('RGBA',(N,N),colour+(255,));alpha=Image.fromarray(np.uint8(mask*255));tile.putalpha(alpha)
        area=((i%4)*N,(i//4)*N)
        sheet.paste(tile,area)
        packed=Image.new('RGBA',(N,N),(255,round(rough*255),0,255));packed.putalpha(alpha);values.paste(packed,area)
    sheet.save(out/'Meridian street wear.png');values.save(out/'Meridian street wear ORM.png')


if __name__=='__main__':
    export(Path(sys.argv[1]))
