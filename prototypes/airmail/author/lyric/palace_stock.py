"""Bake the Lyric's pressed glass, rolled metal, moulded relief and programme bills from their image sources."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from stock import GAME, field, text_mark
from joinery_stock import KICK, PULL, BAKELITE, INTARSIA, sample_joinery

HERE = Path(__file__).resolve().parent
GOLD, STONE, RUBY, TAR, BRONZE, OPAL, PLASTER, TIMBER = range(8)
MUSE, MATINEE, LAST_TRAIN, STAGE, REHEARSAL, DELIVERIES, GALLERY, SHUTTER = range(8,16)
PLAYBILL = 20  # The large outdoor print has its own sheet in the shared palace material.
# All gutters are padded. Give metre-high walnut more vertical texels and the kick sheet a wide horizontal cut.
RECTS = {i:(i%4*256,i//4*256,(i%4+1)*256,(i//4+1)*256) for i in range(8)}
RECTS.update({TIMBER:(768,0,1024,512), TAR:(512,256,640,384), OPAL:(640,256,768,384),
              PLASTER:(512,384,640,512), KICK:(256,256,512,384), PULL:(416,384,512,512),
              BAKELITE:(640,384,768,512), INTARSIA:(256,384,416,512)})
RECTS.update({MUSE:(0,512,424,1024),MATINEE:(424,512,688,888),LAST_TRAIN:(688,512,952,888),
              STAGE:(424,888,718,950),REHEARSAL:(718,888,1024,950),DELIVERIES:(424,950,718,1024),
              GALLERY:(718,950,1024,1024),SHUTTER:(952,512,1024,888)})
PAD=6

def uv(slot,u,v):
    if slot == PLAYBILL:
        return u,v
    x,y,r,b=RECTS[slot]
    return ((x+PAD+.5+u*(r-x-2*PAD-1))/1024,(y+PAD+.5+v*(b-y-2*PAD-1))/1024)

def rgb(a):
    return Image.fromarray(np.uint8(np.clip(a,0,255)))

def lightness(image):
    return np.asarray(image.convert('L'),dtype=float)/255.

def sample(src,rect,shape):
    return src.crop(rect).resize(shape,Image.Resampling.LANCZOS)

def glass_stock(master):
    # RG is the slope of rolled plate glass. B carries the ridged cross section of moulded glass.
    # A is local roughness variation. Low mip levels average the reeds to a smooth pane.
    clear=lightness(sample(master,(519,8,1012,502),(256,256)))
    reeded=lightness(sample(master,(8,518,505,1014),(256,256)))
    # Join the plate edges by reflecting an interior sample instead of interpolating a black seam.
    def mirror(data):
        a=data[:128,:128]
        return np.block([[a,a[:,::-1]],[a[::-1,:],a[::-1,::-1]]])
    clear=mirror(clear)
    gy,gx=np.gradient(gaussian_filter(clear,1.5,mode='wrap'))
    reed=mirror(reeded)
    reed=(reed-np.percentile(reed,3))/max(.01,np.percentile(reed,97)-np.percentile(reed,3))
    return rgb(np.stack((127.5+gx*4100,127.5+gy*4100,reed*225+12,60+(clear-clear.mean())*500),axis=-1))

def make_palace():
    master=Image.open(HERE/'palace_stock.webp').convert('RGB')
    joinery=Image.open(HERE/'joinery_stock.webp').convert('RGB')
    fan=Image.open(HERE/'joinery_fan.webp').convert('RGB')
    bills=Image.open(HERE/'palace_bills.webp').convert('RGB')
    w0,h0=bills.size
    atlas=Image.new('RGB',(1024,1024)); data=Image.new('RGB',(1024,1024))
    for slot,(x,y,r,b) in RECTS.items():
        w,h=r-x-2*PAD,b-y-2*PAD
        tone=.42
        packed=None
        if slot in (TIMBER,KICK,PULL,BAKELITE,INTARSIA):
            image,packed=sample_joinery(slot,(w,h),joinery,fan)
        elif slot<8:
            name=('nickel','limestone','enamel','basalt','nickel','porcelain','travertine','travertine')[slot]
            grain=np.asarray(Image.fromarray(field(name)).resize((w,h),Image.Resampling.BILINEAR))
            bases=[(189,155,105),(215,191,159),(142,32,39),(91,82,77),(81,62,49),(244,219,171),(163,123,81),(97,61,43)]
            if slot in (GOLD,BRONZE):
                metal=lightness(sample(master,(520,523,1012,1008),(w,h)))
                grain=grain*.18+(metal-metal.mean())*8.
            image=rgb(np.array(bases[slot])+grain[:,:,None]*[16,14,11])
            height=gaussian_filter(grain,.85)*.20
            tone=(.29,.48,.24,.71,.32,.36,.53,.46)[slot]
        elif slot in (MATINEE,LAST_TRAIN):
            cut=(0,0,w0//2,h0) if slot==MATINEE else (w0//2,0,w0,h0)
            image=sample(bills,cut,(w,h))
            height=gaussian_filter(lightness(image),1.)*.10;tone=.51
        elif slot==MUSE:
            image=sample(master,(3,3,510,510),(w,h))
            relief=lightness(image)
            image=rgb(np.array([191,156,118])+(relief-relief.mean())[:,:,None]*[188,174,153])
            height=gaussian_filter(relief,.8)*9.;tone=.48
        elif slot==SHUTTER:
            rows=np.arange(h)[:,None]
            ridge=np.broadcast_to(.5+.5*np.cos(rows*.56),(h,w))
            image=rgb(np.array([86,70,62])+ridge[:,:,None]*[20,18,15]);height=ridge;tone=.51
        else:
            wording={STAGE:'STAGE DOOR',REHEARSAL:'REHEARSAL ROOMS',DELIVERIES:'SCENERY  /  DOCK 02',GALLERY:'LYRIC   /   BALCONY'}[slot]
            image=Image.new('RGB',(w,h),(70,46,40))
            d=ImageDraw.Draw(image);d.rounded_rectangle((2,2,w-3,h-3),radius=5,outline=(189,153,99),width=2)
            text_mark(image,wording,(13,int(h*.30),w-13,int(h*.74)),(245,214,152))
            height=gaussian_filter(lightness(image),.7)*1.3;tone=.32
        if packed is None:
            gy,gx=np.gradient(height)
            rough=np.clip(tone*255+(lightness(image)-lightness(image).mean())*32,26,224)
            packed=rgb(np.stack([128-gx*100,128+gy*100,rough],axis=-1))
        for sheet,patch in ((atlas,image),(data,packed)):
            sheet.paste(Image.fromarray(np.pad(np.array(patch),((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')),(x,y))
    atlas.save(GAME/'lyric_palace.jpg',quality=91,subsampling=0,optimize=True)
    data.resize((512,512),Image.Resampling.LANCZOS).save(GAME/'lyric_palace_finish.png',optimize=True)
    glass_stock(master).save(GAME/'rolled_glass.png',optimize=True)

if __name__=='__main__': make_palace()
