"""The Lyric's baked print, enamel and nickel stock. Run build.py to make the player assets."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
from scipy.ndimage import gaussian_filter

AUTHOR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AUTHOR))
from harbour_stock import field

GAME = AUTHOR.parent / "game/records"
POSTERS = AUTHOR.parents[2] / "tools/decokit/art/posters"
CLARET, RED, BRASS, NICKEL, IVORY, JET, GLASS, WALNUT, BULBS, BLADE, FEATURE, TICKETS, REVUE, JUPITER, NAME, GRILLE = range(16)
SIZE = 1024
# The first eight are all-over stock, the others are fitted, guttered transfers.
RECTS = {i: (i%4*256, i//4*256, (i%4+1)*256, (i//4+1)*256) for i in range(8)}
RECTS.update({BULBS:(0,512,256,624), BLADE:(810,512,1024,1024), FEATURE:(0,630,805,752),
              TICKETS:(270,512,565,624), REVUE:(0,756,182,1024), JUPITER:(186,756,368,1024),
              NAME:(375,756,805,930), GRILLE:(572,512,805,624)})
INSET = 5
PAL = [(133,30,21), (181,48,26), (152,139,114), (167,175,181),
       (215,197,157), (47,39,45), (47,65,74), (91,55,36)]
ROUGH = [.28,.31,.27,.22,.42,.39,.22,.46]
MATERIAL = ['enamel','enamel','nickel','nickel','porcelain','basalt','enamel','travertine']

def dimensions(slot):
    x,y,r,b=RECTS[slot]
    return r-x-2*INSET,b-y-2*INSET

def address(slot,u,v):
    x,y,r,b=RECTS[slot]
    return ((x+INSET+.5+(r-x-2*INSET-1)*u)/SIZE, (y+INSET+.5+(b-y-2*INSET-1)*v)/SIZE)

def extend(atlas,patch,slot):
    x,y,r,b=RECTS[slot]
    border=np.pad(np.asarray(patch),((INSET,INSET),(INSET,INSET),(0,0)),mode='edge')
    atlas.paste(Image.fromarray(border),(x,y))

def text_mark(im, label, box, ink, outline=None):
    """Draw at high source resolution then fit optical width and height to the metalwork."""
    face=ImageFont.truetype(str(AUTHOR.parents[2]/'briefs/011/ui/kit/fonts/Jost-Bold.ttf'),240)
    bounds=face.getbbox(label,stroke_width=1)
    mask=Image.new('L',(bounds[2]-bounds[0]+8,bounds[3]-bounds[1]+8))
    ImageDraw.Draw(mask).text((4-bounds[0],4-bounds[1]),label,font=face,fill=255)
    x,y,r,b=box
    mask=mask.resize((r-x,b-y),Image.Resampling.LANCZOS)
    if outline: im.paste(outline,(x+1,y+2,r+1,b+2),mask)
    im.paste(ink,(x,y,r,b),mask)

def sunburst(d,x,y,m,colour):
    for dx,dy in [(m,0),(0,m),(int(m*.53),int(m*.53)),(int(m*.53),-int(m*.53))]:
        d.line((x-dx,y-dy,x+dx,y+dy),fill=colour,width=2)
    d.ellipse((x-3,y-3,x+3,y+3),fill=colour)

def panel(slot):
    w,h=dimensions(slot)
    opal=(251,224,167); dark=(92,28,39); gold=(233,184,105)
    image=Image.new('RGB',(w,h),(105,32,44))
    d=ImageDraw.Draw(image)
    if slot in (REVUE,JUPITER):
        poster='revue' if slot==REVUE else 'jupiter'
        with Image.open(POSTERS/(poster+'.png')) as art:
            image=ImageOps.fit(art.convert('RGB'),(w,h),method=Image.Resampling.LANCZOS)
        return image
    if slot in (BLADE,FEATURE):
        image.paste((247,222,174),(0,0,w,h))
        if slot==BLADE:
            image.paste((108,18,32),(0,0,w,h))
            for x,c in [(0,'#a66938'),(2,'#f8d598'),(5,'#b88954'),(w-6,'#b88954'),(w-3,'#f8d598')]:
                d.line((x,0,x,h),fill=c,width=2)
            # Equal visual weight in five individually set opal cassettes.
            for i,ch in enumerate('LYRIC'):
                top=round(i*h/5); end=round((i+1)*h/5)
                d.line((7,top,w-8,top),fill='#832434',width=1)
                inset={'I':.36,'Y':.16,'L':.22}.get(ch,.17)
                text_mark(image,ch,(round(w*inset),top+7,round(w*(1-inset)),end-7),(255,222,143),(113,60,24))
        else:
            for y in range(8,h,12):d.line((0,y,w,y),fill='#dcc8a4',width=1)
            for y in [1,3,h-4,h-2]:d.line((0,y,w,y),fill='#b0834e',width=1)
            text_mark(image,'ROBOT REVUE',(int(w*.14),int(h*.18),int(w*.86),int(h*.82)),dark)
            for x in [int(w*.07),int(w*.93)]:sunburst(d,x,h//2,13,'#c58b42')
    elif slot==NAME:
        for n in range(3):
            offset=n*7
            for a,b in [(0,.19),(.81,1)]:
                d.line((int(w*a)+offset,h//2-8+n*8,int(w*b)-offset,h//2-8+n*8),fill=gold,width=2)
        text_mark(image,'LYRIC',(int(w*.20),int(h*.14),int(w*.80),int(h*.83)),opal,(80,25,30))
    elif slot==TICKETS:
        image.paste((42,37,41),(0,0,w,h))
        for y in [4,h-5]:d.line((3,y,w-4,y),fill=gold,width=2)
        text_mark(image,'BOX OFFICE',(10,int(h*.20),w-10,int(h*.79)),opal)
    elif slot==GRILLE:
        for i in range(-h,w+h,14):
            for s in [-1,1]:
                d.line((i,0,i+s*h,h),fill='#b0824b',width=3)
                d.line((i-2,0,i-2+s*h,h),fill='#56372b',width=2)
    elif slot==BULBS:
        # The recessed reflector, porcelain socket and milk-glass dome. Relief is baked separately.
        y,x=np.mgrid[0:h,0:w].astype(float)
        xx=((x+.5)/(w/4)%1-.5)*2; yy=((y+.5)/h-.5)*1.18
        r=np.sqrt((xx*1.48)**2+yy**2)*2.8
        reflection=np.exp(-((r-.85)/.115)**2)
        dome=np.clip(1-r**2,0,1)
        rgb=np.empty((h,w,3))
        for c,(base,shine,edge) in enumerate(zip((118,38,40),(255,239,188),(133,93,34))):
            rgb[:,:,c]=base+edge*reflection+(shine-base)*np.clip(dome*5,0,1)
        return Image.fromarray(np.uint8(np.clip(rgb,0,255)))
    return image

def make():
    atlas=Image.new('RGB',(SIZE,SIZE),(93,49,43))
    finish=Image.new('RGB',(SIZE,SIZE),(128,128,108))
    for slot in RECTS:
        w,h=dimensions(slot); base=(MATERIAL[slot] if slot<8 else 'enamel')
        grain=np.asarray(Image.fromarray(field(base)).resize((w,h),Image.Resampling.BILINEAR))
        if slot<8:
            raw=np.array(PAL[slot])+grain[:,:,None]*([12,10,8] if slot==WALNUT else [8,8,8])
            image=Image.fromarray(np.uint8(np.clip(raw,0,255)))
        else:
            image=panel(slot)
            raw=np.asarray(image,dtype=float)+grain[:,:,None]*3.
            image=Image.fromarray(np.uint8(np.clip(raw,0,255)))
        if slot==WALNUT:
            with Image.open(GAME/'cafe_walnut.jpg') as walnut:
                # The cropped leaf is 6:1. The shader restores this physical aspect and lays its grain vertically.
                veneer=walnut.crop((4,128,764,255)).resize((w,h),Image.Resampling.LANCZOS)
                sample=np.asarray(veneer,dtype=float)
                mean=sample.mean(axis=(0,1))
                image=Image.fromarray(np.uint8(np.clip([91,65,48]+(sample-mean)*.58,0,255)))
            grain=(np.asarray(image.convert('L'),dtype=float)-54.)/38.
        relief=gaussian_filter(grain,.75)*(.65 if slot<8 else .24)
        if slot==BULBS:
            y,x=np.mgrid[0:h,0:w]
            r2=(((x+.5)/(w/4)%1-.5)*2*1.48*2.8)**2+(((y+.5)/h-.5)*1.18*2.8)**2
            relief+=np.sqrt(np.clip(1-r2,0,1))*8
        elif slot in (NAME,BLADE):
            relief+=gaussian_filter(np.asarray(image.convert('L'),dtype=float)/255.,1.4)*(3 if slot==NAME else -2)
        gy,gx=np.gradient(relief)
        rough=ROUGH[slot] if slot<8 else (.27 if slot in (BLADE,BULBS,NAME) else .46)
        surface=np.stack([128-gx*16,128+gy*16,rough*255+grain*11],axis=-1)
        extend(atlas,image,slot)
        extend(finish,Image.fromarray(np.uint8(np.clip(surface,0,255))),slot)
    atlas.save(GAME/'lyric_print.jpg',quality=92,subsampling=0,optimize=True)
    # Print needs the full resolution. The gradual relief and roughness survive a half-size mip.
    finish.resize((512,512),Image.Resampling.LANCZOS).save(GAME/'lyric_finish.png',optimize=True)
