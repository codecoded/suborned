"""Bake three two-bay Crown Arcade shop interiors. Rows alternate displays within each shop."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
RECORDS = HERE.parents[1] / 'game/records'
TILE, PAD = 256, 8
N = TILE - PAD * 2
FILTER = Image.Resampling.LANCZOS
WALL = [(135, 100, 68), (174, 120, 108), (65, 108, 113)]


def swatch(page, col, row):
    w, h = page.size
    return page.crop((col*w//3+2, row*h//2+2, (col+1)*w//3-2, (row+1)*h//2-2))


def keyed_object(tile):
    rgb = np.asarray(tile.convert('RGB'), dtype=float)
    spill = np.minimum(rgb[:,:,0], rgb[:,:,2]) - rgb[:,:,1]
    alpha = np.clip((80-spill)/62, 0, 1)
    # Remove chroma spill from the fine brass legs before antialiasing onto the plate.
    rgb[:,:,2] -= np.minimum(np.maximum(0, spill-6), rgb[:,:,2])
    rgb[:,:,0] -= np.minimum(np.maximum(0, spill-12), rgb[:,:,0])*.48
    rgba = np.dstack((rgb, alpha*255)).clip(0,255).astype('uint8')
    part = Image.fromarray(rgba)
    return part.crop(part.getchannel('A').getbbox())


def display(tile, shop, variant):
    part = keyed_object(tile)
    height = ((.68,.44),(.73,.68),(.57,.60))[shop][variant]
    size = (round(N*.84), round(N*height))
    part = ImageOps.contain(part, size, FILTER)
    out = Image.new('RGBA', (N,N))
    x = round((N-part.width) * (.39 if variant==0 else .64))
    out.paste(part, (x, N-part.height-1))
    return out


def interior_face(shop, variant, face, rear, plaster, walnut):
    if face == 0:
        return rear.resize((N,N), FILTER).convert('RGBA')
    y, x = np.mgrid[:N,:N]/(N-1)
    if face in (1,2):
        depth = x if face==1 else 1-x
        light = 1.12-.22*depth-.08*np.exp(-y*14)-.18*np.exp(-(1-y)*12)
        pattern = np.asarray(plaster).astype(float)/218
        panel = Image.fromarray(np.uint8(np.clip(pattern*WALL[shop]*light[:,:,None],0,255)))
        dado = ImageOps.fit(walnut,(N,round(.28*N)),FILTER)
        panel.paste(dado,(0,N-dado.height))
        d=ImageDraw.Draw(panel)
        d.line((0,.72*N,N,.72*N),fill=(149,123,82),width=2)
        # One secondary wall display, surrounded by plaster at oblique viewing angles.
        framed=rear.crop((rear.width*.12,rear.height*.09,rear.width*.88,rear.height*.56))
        framed=ImageOps.contain(framed,(int(N*.60),int(N*.43)),FILTER)
        left=(N-framed.width)//2
        top=int(N*.18)
        d.rectangle((left-3,top-3,left+framed.width+2,top+framed.height+2),fill=(75,54,38))
        d.rectangle((left-1,top-1,left+framed.width,top+framed.height),fill=(175,139,85))
        panel.paste(framed,(left,top))
    else:
        light = 1.06-.30*y-.10*(np.exp(-x*11)+np.exp(-(1-x)*11))
        if face==3:
            paper=np.asarray(plaster).astype(float)
            panel=Image.fromarray(np.uint8(np.clip(paper*np.array([1.03,.97,.85])*light[:,:,None],0,255)))
            d=ImageDraw.Draw(panel)
            d.rounded_rectangle((N*.30,N*.54,N*.70,N*.63),radius=6,fill=(144,112,75))
            d.rounded_rectangle((N*.315,N*.554,N*.685,N*.615),radius=5,fill=(243,217,174))
        else:
            # Contact beneath the foreground furniture is registered to its half-depth position.
            contact=np.exp(-((x-(.46 if variant==0 else .55))/.27)**2-((y-.42)/.125)**2)
            wood=np.asarray(walnut).astype(float)
            panel=Image.fromarray(np.uint8(np.clip(wood*(light-.31*contact)[:,:,None],0,255)))
    return panel.convert('RGBA')


def build():
    rear_page=Image.open(HERE/'retail_backwalls.webp')
    objects=Image.open(HERE/'retail_displays.webp')
    stone=Image.open(HERE.parent/'civic_facing_source.webp').convert('RGB')
    plaster=stone.crop((32,1056,992,2016)).resize((N,N),FILTER)
    walnut=ImageOps.fit(Image.open(RECORDS/'cafe_walnut.jpg').convert('RGB'),(N,N),FILTER)
    atlas=Image.new('RGBA',(6*TILE,6*TILE))
    for shop in range(3):
        for variant in range(2):
            rear=swatch(rear_page,shop,variant)
            for face in range(6):
                tile=(display(swatch(objects,shop,variant),shop,variant) if face==5 else
                      interior_face(shop,variant,face,rear,plaster,walnut))
                padded=np.pad(np.asarray(tile),((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
                atlas.paste(Image.fromarray(padded),(face*TILE,(shop*2+variant)*TILE))
    atlas.save(RECORDS/'crown_shop_rooms.png',optimize=True)


if __name__=='__main__':
    build()
