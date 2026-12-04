"""Pack the Harbour's enamel, ceramic, carved stone and myrtle artwork for the street."""
from pathlib import Path
import argparse

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
from scipy.ndimage import gaussian_filter
from layout import COMPASS_AT, LEGS, RECTS, RECORDS, ROOT


def fit(image, size):
    return np.asarray(ImageOps.fit(image, size, Image.Resampling.LANCZOS), dtype=float) / 255.


def pavement_compass(size, grain):
    w, h = size
    image = Image.new("RGB", size, (128,104,70))
    metal = Image.new("L", size, 213)
    paint, mask = ImageDraw.Draw(image), ImageDraw.Draw(metal)
    def ring(inset, colour, alloy):
        bounds = (inset,inset,w-1-inset,h-1-inset)
        paint.ellipse(bounds,fill=colour)
        mask.ellipse(bounds,fill=alloy)
    ring(3,(199,169,107),192)
    ring(7,(93,70,48),159)
    ring(10,(202,184,149),13)
    ring(18,(109,89,62),148)
    ring(20,(213,193,159),12)
    face = ImageFont.truetype(str(ROOT/"presentation/assets/fonts/Barlow-SemiBold.ttf"),33)
    for i,(label, target) in enumerate(LEGS):
        y = h*(.335+.165*i)
        dx, dz = np.subtract(target,COMPASS_AT)
        dx, dz = np.array((dx,dz))/np.hypot(dx,dz)
        arrow = [(69+dx*a-dz*b,y+dz*a+dx*b) for a,b in ((15,0),(-9,8),(-4,0),(-9,-8))]
        paint.polygon(arrow,fill=(95,55,37))
        mask.polygon(arrow,fill=132)
        paint.text((95,y),label,anchor="lm",font=face,fill=(59,57,54))
        mask.text((95,y),label,anchor="lm",font=face,fill=95)
    for angle in np.arange(0.,2.*np.pi,np.pi/6.):
        # Small enamel cuts index the direction ring, like the dial on the ticket pavilion.
        x0,y0=w/2,h/2
        line=[(x0+r*np.sin(angle),y0+r*np.cos(angle)) for r in (w*.451,w*.463)]
        paint.line(line,fill=(115,86,54),width=2)
    dye=np.asarray(image,dtype=float)/255.
    return dye*(1.+.23*grain[...,None]),np.asarray(metal,dtype=float)/255.


def leaf_stock(master, which, size):
    pixels = np.asarray(master, dtype=float)
    green = (pixels[...,1]-pixels[...,2]>16) & (pixels[...,1]>=pixels[...,0]*.94)
    y0, y1 = round(master.height*.38), round(master.height*.72)
    rows = green[y0:y1].sum(axis=1)
    cut = y0+round(np.where(rows==rows.min())[0].mean())
    region = slice(None,cut) if which==0 else slice(cut,None)
    pixels, green = pixels[region], green[region]
    ys,xs = np.where(green)
    if len(xs)<1000: raise ValueError("Expected two isolated myrtle leaves on a neutral ground")
    # Unroll each real blade between its own two margins. Geometry supplies the outline in play.
    left,right=np.quantile(xs,[.017,.983])
    mapped=np.zeros((size[1],size[0],3))
    for i,x in enumerate(np.linspace(left,right,size[0]).astype(int)):
        edge=np.where(green[:,x])[0]
        if edge.size<2: raise ValueError("Myrtle specimen has an interrupted outline")
        top,bottom=np.quantile(edge,[.045,.955])
        y=np.linspace(top,bottom,size[1]).astype(int)
        mapped[:,i]=pixels[y,x]/255.
    return mapped


def stock(name, arts):
    _, _, w, h = RECTS[name]
    size = (w, h)
    # Grain for exposed hardware comes from the actual shell limestone scan's finest frequencies.
    rail, cafe, stone, foliage = arts
    mineral = fit(stone.crop((20, 6, 410, 99)), size).mean(axis=2)
    grain = mineral - gaussian_filter(mineral, 3.)
    x, y = np.meshgrid(np.arange(w)+.5, np.arange(h)+.5)
    if name in ("train", "harbour", "lido"):
        i = ("train", "harbour", "lido").index(name)
        a, b = round(rail.height*i/3), round(rail.height*(i+1)/3)
        dye = fit(rail.crop((0, a+2, rail.width, b-2)), size)
        # Only the narrow cloisonné wires have appreciable relief. Enamel pigment can be any colour.
        value = dye.mean(axis=2)
        wire = np.clip((gaussian_filter(value, 2.2)-value-.08)*3., 0., 1.)
        edge = np.minimum.reduce([x, w-x, y, h-y])
        rim = np.clip(2.2-np.abs(edge-6.5), 0., 1.)
        dye = dye*(1.-rim[..., None]) + np.array([.72,.55,.32])*rim[..., None]
        wood = fit(Image.open(RECORDS/"cafe_walnut.jpg").convert("RGB"), size)
        dye = np.where((edge<5.)[...,None], wood, dye)
        height = .52*wire + .055*grain
        rough, metal = .30+.095*wire, .035+.42*rim
    elif name == "blossom":
        dye = fit(cafe, size)
        # Eight tile joints across a full painted run. The first and last form one whole joint together.
        dist = np.abs((x+w/16) % (w/8)-w/16)
        joint = np.clip((3.2-dist)/2.5, 0., 1.)
        end = np.clip((3.3-np.minimum(x, w-x))/2.8, 0., 1.)
        joint = np.maximum(joint, end)
        dye = dye*(1.-joint[..., None]) + np.array([.59,.52,.41])*joint[..., None]
        height = -.92*joint + .08*grain
        rough, metal = .295+.36*joint+.12*grain, .012
    elif name in ("register", "reel"):
        i = int(name == "reel")
        panel = stone.crop((0, round(stone.height*i/2), stone.width, round(stone.height*(i+1)/2)))
        # A carved scene has the proportions of the stone master. Dress the two
        # ends with narrow channels to finish the long block without stretching the relief.
        scan = fit(stone.crop((15, 8, stone.width-15, 95)), size).copy()
        field = round(h*3.23)
        start = (w-field)//2
        centre = fit(panel, (field,h))
        feather = np.clip(np.minimum(np.arange(field)+.5, field-np.arange(field)-.5)/9., 0., 1.)
        scan[:,start:start+field] += (centre-scan[:,start:start+field])*feather[None,:,None]
        value = scan @ [.24,.65,.11]
        # Remove the large camera-light gradient. Preserve tool marks and model the carved lips.
        fine = value-gaussian_filter(value, 4.)
        neutral = value-.39*(gaussian_filter(value, 44.)-np.mean(value))
        bust = np.clip(.61+.80*(neutral-np.mean(neutral)), .21,.88)
        dye = (bust[...,None]*np.array([1.25,1.11,.92]) + .12*(scan-scan.mean(axis=(0,1))))
        end = np.clip((np.abs(x-w*.5)-field*.5+8.)/14., 0., 1.)
        ends = np.clip((np.minimum(x,w-x)-10.)/8., 0., 1.)
        cuts = sum(np.exp(-((y-h*d)/1.4)**2) for d in (.39,.50,.61))*end*ends
        dye *= 1.-cuts[...,None]*.16
        dye += (gaussian_filter(dye,(2.,2.,0.))-dye)*(.46*end[...,None])
        height = 2.75*gaussian_filter(neutral, 1.25) + .43*fine - .85*cuts
        rough, metal = np.clip(.67-.75*fine,.46,.82), .015
    elif name == "soil":
        earth = fit(Image.open(RECORDS/"park_turf.jpg").convert("RGB"), size)
        damp = 1.-.26*np.exp(-((y-h*.5)/(h*.28))**2)
        dye = (earth.mean(axis=2)*damp)[...,None]*np.array([.52,.43,.35])
        height, rough, metal = earth.mean(axis=2)*1.2, .93, 0.
    elif name in ("myrtle","new_leaf"):
        dye=leaf_stock(foliage,int(name=="new_leaf"),size)
        dye*=np.array([.81,.84,.82])
        value=dye.mean(axis=2)
        height=.38*(value-gaussian_filter(value,3.))+.24*np.exp(-((y-h/2)/2.)**2)
        rough, metal=.40+.27*(1.-value), .01
    elif name in ("stem","petal"):
        tone = [.32,.30,.18] if name=="stem" else [.92,.84,.66]
        dye = np.array(tone)*(1.+grain[...,None]*.25)
        height, rough, metal=grain*.15,.62,.01
    else:
        dye, metal = pavement_compass(size, grain)
        value = dye.mean(axis=2)
        height = gaussian_filter(value, .7)*1.25+grain*.13
        rough = .60-.26*metal
    # Data channels are linear. Positive green points toward the top of the physical panel.
    dy, dx = np.gradient(height)
    normal = np.dstack((-dx, dy, np.ones_like(dx)))
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    channels = np.empty((h, w, 4))
    channels[..., :2] = .5+.5*normal[..., :2]
    channels[..., 2], channels[..., 3] = rough, metal
    return [np.uint8(np.round(np.clip(a,0.,1.)*255)) for a in (dye, channels)]


def build(sources, out):
    arts = [Image.open(sources/(n+".png")).convert("RGB") for n in ("rail","cafe","records","myrtle")]
    pigment = Image.new("RGB", (1024,1024), (119,103,84))
    finish = Image.new("RGBA", (1024,1024), (128,128,146,0))
    for name, (x,y,_,_) in RECTS.items():
        for sheet, data in zip((pigment,finish), stock(name, arts)):
            padded = np.pad(data, ((7,7),(7,7),(0,0)), mode="edge")
            sheet.paste(Image.fromarray(padded), (x-7,y-7))
    pigment.save(out/"public_craft.webp", quality=94, method=6)
    finish.save(out/"public_craft_response.png", optimize=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("sources", nargs="?", type=Path, default=ROOT/"paid/420-harbour-public-craft/codex")
    cli.add_argument("--out", type=Path, default=RECORDS)
    args = cli.parse_args()
    build(args.sources, args.out)
