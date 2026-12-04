"""Prepare mip-safe botanical cutouts and sunlit civic stock in one 1024-square atlas."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image, ImageFilter, ImageOps
from scipy.ndimage import distance_transform_edt

ROOT = Path(__file__).resolve().parents[4]
GAME = ROOT / "prototypes/airmail/game"
RECORDS = GAME / "records"
SLOTS = {
    "carob": (6, 6, 500, 392), "shoot": (518, 6, 500, 392),
    "jasmine": (6, 410, 500, 392), "fern": (518, 410, 500, 392),
    "bark": (6, 814, 200, 204), "palm": (218, 814, 204, 204),
    "limestone": (434, 814, 150, 204), "bronze": (596, 814, 118, 204),
    "soil": (726, 814, 140, 204), "enamel": (878, 814, 140, 204),
}
LEAF, WOOD, BRONZE, STONE, SOIL, ENAMEL, PALM = range(7)


def uv(tile, u, v):
    x, y, w, h = SLOTS[tile]
    return ((x+.5+u*(w-1))/1024, (y+.5+v*(h-1))/1024)


def remove_backing(photo):
    rgb = np.asarray(photo.convert("RGB"),dtype=float)
    r,g,b = rgb.transpose(2,0,1)
    strength = np.minimum(r,b) - g
    alpha = np.clip(1 - (strength-5)/168,0,1)
    bg = np.median(rgb[alpha<.03],axis=0)
    pigment = np.clip((rgb-bg*(1-alpha[:,:,None])) / np.maximum(alpha[:,:,None],.10),0,255)
    # Fill invisible RGB with the colour of the nearest leaf for a clean mip edge.
    clear = alpha < .4
    nearest = distance_transform_edt(clear,return_distances=False,return_indices=True)
    pigment[clear] = pigment[tuple(nearest[:,clear])]
    out = Image.fromarray(np.dstack((pigment,alpha*255)).astype('uint8'))
    box = out.getchannel('A').point(lambda a:255 if a>96 else 0).getbbox()
    return out.crop(box)


def patch(photo, colour, gain):
    luma = np.asarray(photo.convert("L").resize((256,256)),dtype=float)
    noise = np.clip(1+(luma-luma.mean())*gain,.69,1.27)
    return Image.fromarray(np.clip(noise[:,:,None]*np.array(colour),0,255).astype('uint8')).convert("RGBA")


def clustered_spray(source, hanging=False):
    """Photographic under-sprays fill the heart while the outside leaves stay legible."""
    w,h=source.size
    result=Image.new("RGBA",source.size)
    layers=((.60,.16,.17),(.47,.46,.20)) if hanging else ((.65,.00,.13),(.58,.40,.09))
    for scale,x,y in layers:
        under=ImageOps.mirror(source).resize((round(w*scale),round(h*scale)),Image.Resampling.LANCZOS)
        rgba=np.asarray(under).copy()
        rgba[:,:,:3]=np.clip(rgba[:,:,:3]*np.array([.71,.83,.81]),0,255)
        result.alpha_composite(Image.fromarray(rgba),(round(w*x),round(h*y)))
    result.alpha_composite(source)
    # Edge colours survive downsampling even underneath transparent texels.
    pixels=np.asarray(result).copy()
    clear=pixels[:,:,3]<70
    nearest=distance_transform_edt(clear,return_distances=False,return_indices=True)
    pixels[clear,:3]=pixels[tuple(nearest[:,clear])][:,:3]
    return Image.fromarray(pixels)


def build(source):
    atlas = Image.new("RGBA",(1024,1024))
    plant = Image.open(source/"botanical.png")
    w,h = plant.size
    tiles = {}
    for i,key in enumerate(("carob","shoot","jasmine","fern")):
        x,y=i%2*w//2,i//2*h//2
        tiles[key]=remove_backing(plant.crop((x,y,x+w//2,y+h//2)))
    tiles["carob"]=clustered_spray(tiles["carob"])
    tiles["jasmine"]=clustered_spray(tiles["jasmine"],hanging=True)
    bark=Image.open(source/"bark.png").convert("RGBA")
    tiles["bark"]=bark
    palm=np.asarray(Image.open(GAME/"assets/palm_palm-surface-atlas-v1.png").convert("RGBA")).copy()
    rgb=palm[:,:,:3].astype(float)
    fronds=(rgb[:,:,1]>rgb[:,:,0]*.97)&(rgb[:,:,1]>rgb[:,:,2]*1.25)
    rgb[fronds]=rgb[fronds]*[.83,.92,.92]+[0,2,9]
    palm[:,:,:3]=np.clip(rgb,0,255)
    tiles["palm"]=Image.fromarray(palm)
    stone=Image.open(GAME.parent/"author/cut_stone_source.webp")
    tiles.update(limestone=patch(stone,(189,173,139),.004),bronze=patch(stone,(151,111,54),.0025),
                 enamel=patch(stone,(228,211,171),.0014))
    soil=Image.open(RECORDS/"public_craft.webp").crop((648,160,1016,242))
    tiles["soil"]=soil.filter(ImageFilter.UnsharpMask(radius=1,percent=60))
    for key,(x,y,tw,th) in SLOTS.items():
        tile=tiles[key].convert("RGBA").resize((tw,th),Image.Resampling.LANCZOS)
        pad=5
        padded=np.pad(np.asarray(tile),((pad,pad),(pad,pad),(0,0)),mode='edge')
        atlas.paste(Image.fromarray(padded),(x-pad,y-pad))
    atlas.save(RECORDS/"harbour_botanicals.webp",quality=92,method=6,exact=True)


if __name__ == "__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source",type=Path,nargs="?",default=ROOT/"paid/421-harbour-hanging-gardens/codex")
    build(cli.parse_args().source)
