"""Assemble the ImageGen material stock and local baked wear into a single opaque finish."""
import math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageOps
from scipy.ndimage import gaussian_filter
from stock import HERE,GAME,SIZE,RECT,source,pixels,paste_padded
from weather import array,image,cloud,wall,apron

def lettering(draw,box,words,colour,face="DIN Condensed Bold.ttf"):
    l,t,r,b=box;size=b-t
    fonts=[Path('/System/Library/Fonts/Supplemental')/face,Path('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf')]
    file=next((str(p) for p in fonts if p.is_file()),"DejaVuSans.ttf")
    while size>6:
        font=ImageFont.truetype(file,int(size));bounds=draw.textbbox((0,0),words,font=font)
        if bounds[2]-bounds[0]<=r-l and bounds[3]-bounds[1]<=b-t: break
        size-=2
    draw.text(((l+r-bounds[2]-bounds[0])/2,(t+b-bounds[3]-bounds[1])/2),words,font=font,fill=colour)

def swatch(raw,name):
    return source(raw).resize(pixels(name),Image.Resampling.LANCZOS)

def shutter():
    im=swatch('red','red')
    mask=Image.new('L',im.size)
    lettering(ImageDraw.Draw(mask),(49,128,160,220),'03',255)
    # The stencil follows the pressed laths. Missing paint and horizontal scratches cut the marking too.
    dye=array(im);wear=np.clip((dye[:,:,0]-dye[:,:,2]-13)/86.,0,1)
    rub=cloud(im.size,406,3)*.58+.34
    a=(array(mask)/255.*wear*rub)[...,None]
    return image(dye*(1.-a)+np.array([216,179,101])*a)

def sign():
    im=swatch('red','sign');d=ImageDraw.Draw(im);ivory=(246,220,153)
    for y in [13,184]:d.line((8,y,1279,y),fill=(201,153,96),width=3)
    for y in [57,84,110,136]:
        d.rounded_rectangle((18,y,144+(y==84)*23,y+5),radius=2,fill=ivory)
    lettering(d,(166,26,1034,172),'TRAMWORKS',ivory,'Futura.ttc')
    # Cast roundel with a rail wheel carried on streamlined wings.
    for hand in (-1,1):
        for i in range(3):
            d.line((1141+hand*42,75+i*14,1141+hand*(117-i*20),68+i*14),fill=ivory,width=6)
    d.ellipse((1088,46,1194,152),fill=(91,37,24),outline=ivory,width=7)
    d.ellipse((1109,66,1173,131),outline=ivory,width=4)
    for a in np.arange(0,2*math.pi,math.pi/3):
        d.line((1141,98,1141+29*math.cos(a),98+29*math.sin(a)),fill=ivory,width=4)
    return im

def gauge():
    w,h=pixels('dial');im=Image.new('RGB',(w,h),(199,176,124));d=ImageDraw.Draw(im)
    cx=w/2;cy=h/2;r=w*.43
    d.ellipse((cx-r,cy-r,cx+r,cy+r),outline=(70,61,49),width=5)
    for i in range(39):
        a=math.radians(139+i*6.9);extent=21 if i%5==0 else 9
        d.line((cx+(r-6)*math.cos(a),cy+(r-6)*math.sin(a),cx+(r-6-extent)*math.cos(a),cy+(r-6-extent)*math.sin(a)),fill=(58,55,45),width=4)
    lettering(d,(74,92,260,131),"H.T.  LINE",(65,56,42))
    lettering(d,(84,211,251,244),"PRESSURE",(68,58,43))
    d.line((cx+18,cy+22,cx-65,cy-73),fill=(121,44,27),width=7)
    d.ellipse((cx-10,cy-10,cx+10,cy+10),fill=(65,61,48))
    return im

def printed(name):
    w,h=pixels(name);im=swatch('metal',name)
    if name=='bay':
        im=image(array(swatch('blue',name))*.62+np.array([9,11,10]));d=ImageDraw.Draw(im)
        d.rounded_rectangle((6,6,w-7,h-7),radius=9,outline=(201,171,115),width=4)
        lettering(d,(14,19,w-14,58),'ROCKET LANE',(238,219,177))
        lettering(d,(10,62,w-10,146),'TRAMWORKS',(239,216,161))
        d.line((28,159,w-28,159),fill=(195,164,110),width=2)
        lettering(d,(20,169,w-20,h-28),'No. 3 BAY',(237,210,145))
    elif name=='plate':
        im=image(array(im)*.32+np.array([125,100,58]));d=ImageDraw.Draw(im)
        d.rectangle((4,4,w-5,h-5),outline=(69,49,31),width=4)
        lettering(d,(8,9,w-8,61),'RECEIVING',(54,49,41))
        lettering(d,(12,71,w-12,h-15),'RING FOR PORTER',(69,52,37))
    elif name=='news':
        im=image(array(im)*.24+np.array([159,148,122]));d=ImageDraw.Draw(im)
        lettering(d,(6,3,w-6,34),'THE ATLAS DAILY',(55,49,40),'Rockwell.ttc')
        d.line((9,36,w-9,36),fill=(84,70,51),width=2)
        lettering(d,(8,42,w-8,62),'TRAMS RUN ALL NIGHT',(53,48,37))
        plate=Image.open(HERE.parent/'street_machines/harbour_print.webp').convert('L').crop((0,0,382,382))
        photo=ImageOps.colorize(plate,'#454237','#d6c9a9').resize((85,73))
        im.paste(photo,(9,71))
        for col in range(4):
            for line in range(17):
                if col<2 and line<12:continue
                left=9+col*(w-15)//4;yy=73+6*line
                d.line((left,yy,left+38+(col+line*7)%11,yy),fill=(100,90,73),width=1)
    elif name=='ticket':
        im=image(array(im)*.30+np.array([161,144,106]));d=ImageDraw.Draw(im)
        d.rectangle((7,7,w-8,h-8),outline=(126,58,39),width=3)
        lettering(d,(10,13,w-10,59),'H.T. RETURN',(132,56,40))
        d.line((10,72,w-10,72),fill=(83,76,63),width=2)
        lettering(d,(8,80,w-9,169),'03',(74,73,60))
        lettering(d,(10,184,w-10,235),'ROCKET LANE',(97,81,59))
        for i in range(8):d.ellipse((24+i*21,264,29+i*21,268),fill=(120,105,82))
    return im

def finish(name,im,rough):
    # Shallow local slopes. Printed ink and old plating are smoother than chips in concrete.
    col=array(im)/255.;luma=col@np.array([.23,.64,.13])
    relief={"wall":1.15,"apron":1.25,"red":.56,"blue":.85,"metal":.40,"notices":.53,"kraft":.31}.get(name,.14)
    dy,dx=np.gradient(gaussian_filter(luma,.62));n=np.stack((-dx*relief,dy*relief,np.ones_like(dx)),axis=2)
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    bump=np.maximum(gaussian_filter(luma,2.6)-luma,0)
    return Image.fromarray(np.uint8(np.stack((n[:,:,0]*.5+.5,n[:,:,1]*.5+.5,np.clip(rough+bump*.16,.16,.98),1.-np.minimum(.35,bump*.82)),axis=2)*255.))

def build():
    colour=Image.new('RGB',(SIZE,SIZE));surface=Image.new('RGBA',(SIZE,SIZE),(128,128,180,255))
    stone,rr=wall();floor,fr=apron()
    glass=Image.new('RGB',pixels('glass'))
    g=array(glass);h,w=g.shape[:2];yv,xv=np.mgrid[:h,:w];dust=cloud((w,h),96,20)
    g[:]=np.array([40,57,64])+(1-yv/h)[...,None]*np.array([50,38,21])+dust[...,None]*np.array([14,12,9])
    wire=(np.minimum((xv+yv)%26,26-(xv+yv)%26)<1.1)| (np.minimum((xv-yv)%26,26-(xv-yv)%26)<1.1)
    g[wire]*=.66
    # Refraction through dirty wired glass leaves the elevated workshop lamps indistinct.
    # This greyscale field is used only by the warm panes in the installed clerestory.
    suspended=np.exp(-((xv/w-.56)/.41)**6-((yv/h-.32)/.045)**2)
    g+=suspended[...,None]*np.array([59,48,25])
    casing=array(swatch('metal','kraft'));kraft=image(casing*.36+np.array([102,70,39]))
    fin=array(swatch('metal','dark'));dark=image(fin*.22+np.array([13,17,17]))
    opal=image(array(swatch('metal','opal'))*.19+np.array([209,177,125]))
    samples={'wall':(stone,rr),'apron':(floor,fr),'red':(shutter(),.55),'oxide':(swatch('red','oxide'),.54),
        'blue':(swatch('blue','blue'),.63),'metal':(swatch('metal','metal'),.43),'glass':(image(g),.32),
        'sign':(sign(),.41),'notices':(swatch('paper','notices'),.91),'dial':(gauge(),.37),
        'dark':(dark,.82),'kraft':(kraft,.93),'opal':(opal,.32)}
    samples.update({name:(printed(name),.84 if name=="ticket" else .52) for name in ['bay','ticket','plate','news']})
    for name,(im,rough) in samples.items():
        paste_padded(colour,im,RECT[name]);paste_padded(surface,finish(name,im,rough),RECT[name])
    colour.save(GAME/'tramworks_colour.jpg',quality=91,subsampling=0,optimize=True)
    surface.resize((1024,1024),Image.Resampling.LANCZOS).save(GAME/'tramworks_finish.png',optimize=True)

if __name__=='__main__':build()
