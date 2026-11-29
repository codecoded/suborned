"""Records forecourt paving master. Coordinates match office_layout.gd, in metres."""
from pathlib import Path
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

game = Path(__file__).resolve().parents[1] / "game"
rng = random.Random(1947)
size = (2304, 2048)
def px(x, z):
    return (round((x+29)*size[0]/58), round((z+34)*size[1]/51))
def line(points, colour, width):
    draw.line([px(x,z) for x,z in points], fill=colour, width=max(1,round(width*size[0]/58)),joint="curve")
def rect(x,z,w,h,color):
    draw.rectangle([px(x,z),px(x+w,z+h)],fill=color)
def arc(x,z,rx,rz,lo,hi,colour,width):
    points = [(x+rx*math.cos(math.radians(i)),z+rz*math.sin(math.radians(i))) for i in range(lo,hi+1)]
    line(points,colour,width)

# The same stone and scale as the street kit. Alternate courses hide tile phase
# repetition. Exposed kerbs, archive delivery scars and the counter queue get local wear.
base = Image.open(game/"assets/pavement.jpg").convert("RGB").resize((300,300),Image.Resampling.LANCZOS)
image = Image.new("RGB",size)
for row in range(math.ceil(size[1]/300)):
    for col in range(-1,math.ceil(size[0]/300)+1):
        image.paste(base,(col*300+(row%2)*95,row*300))
draw = ImageDraw.Draw(image,"RGBA")
# Public walk and curved limestone margin return around the fountain.
for dz in (0,.18):
    line([(-15,6.5+dz),(-5.3,6.5+dz),(-1.5,4.4+dz),(4,4.4+dz),(8.1,.4+dz),(13,.4+dz)],(47,99,91,185),.095)
for radius in (2.75,2.9,3.3):
    arc(-1.0,1.78,radius,2.35*radius/3,-8,217,(62,104,89,162),.085)
for i in range(-5,6):
    a=math.radians(i*8)
    line([(math.sin(a)*r,-3.65+math.cos(a)*r*.63) for r in (.6,3.05)],(127,116,92,125),.048)
for r in (2.72,2.88):
    arc(0,-3.65,r,r*.63,20,160,(45,103,92,205),.11)
# Setts at the loading wicket, laid perpendicular to the handcart's turning circle.
patch = Image.open(game/"assets/paving_course.jpg").convert("RGB")
patch = patch.crop((0,0,patch.width//2,patch.height//2)).resize((146,146),Image.Resampling.LANCZOS)
for z in (-15.5,-12,-8.5):
    for x in (10.4,13.9):
        image.paste(patch,px(x,z))
draw = ImageDraw.Draw(image,"RGBA")
for x in (11.7,12.85):
    arc(9,-9,x-7.5,x-7.5,5,84,(91,78,66,50),.15)
# A single dry joint is patched at the dispatch sill. Small brass studs mark the queue.
line([(-17,-9.3),(-15.4,-9.3),(-14.35,-8.5)],(85,80,68,125),.095)
for z in (-1.85,-1.1,-.35):
    for x in (-1.15,1.15):
        draw.ellipse([px(x-.057,z-.057),px(x+.057,z+.057)], fill=(139,110,65,235))
# Road shoulders, transit joints, patched tarmac and flush crossing lights.
for z0,h in ((12.0,5.0),(-34,3.1)):
    rect(-29,z0,58,h,(77,81,78,255))
    for i in range(12500):
        x,z = rng.uniform(-29,29), rng.uniform(z0,z0+h)
        c = rng.choice([(39,44,42,36),(184,177,153,35)])
        line([(x,z),(x+rng.uniform(.01,.07),z+.012)],c,.024)
    line([(-29,z0+.10),(29,z0+.10)],(165,158,137,255),.13)
for z in (13.2,14.7):
    line([(-29,z),(29,z)],(33,40,40,255),.16)
    line([(-29,z-.03),(29,z-.03)],(181,182,163,245),.045)
for x in range(-29,29,5):
    line([(x,16),(x+1.7,16)],(199,184,151,145),.10)
for x in (-5.1,-4.5):
    for z in (12.5,13.7,14.9,16.1):
        draw.ellipse([px(x-.07,z-.07),px(x+.07,z+.07)],fill=(241,214,135,225))
# Soft baked contact at the walls and fountain plinth; no cast shadows painted onto actors.
contact = Image.new("L",size,0)
ink = ImageDraw.Draw(contact)
for x,z,w,h in [(-8.5,-24.5,17,21),(-30.38,-3.04,18.47,10.48),(-23.65,-22.2,6.5,19),(18.85,-22.2,6.5,19)]:
    ink.rounded_rectangle([px(x-.13,z-.13),px(x+w+.13,z+h+.13)],radius=12,fill=210)
ink.ellipse([px(-2.76,.07),px(.66,3.49)],fill=210)
shadow = np.asarray(contact.filter(ImageFilter.GaussianBlur(16)),dtype=float)/255
rgb = np.asarray(image,dtype=float) * (1 - shadow[:,:,None]*np.array([.24,.23,.18]))
Image.fromarray(np.uint8(rgb)).save(game/"records/civic_paving.jpg",quality=89,optimize=True)
