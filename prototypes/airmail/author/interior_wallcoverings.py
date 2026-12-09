"""Pack the eggshell paint and half-drop civic block print for the interior kit."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

from interior_stock import CELL, FACE, GUTTER, OVERLAP, join_edges, response, rgb


def repeat_patch(image):
    size = FACE + OVERLAP
    a = np.asarray(image.resize((size, size), Image.Resampling.LANCZOS), dtype=np.float32) / 255.
    return join_edges(join_edges(a, 0), 1)


def printed_paper(source):
    # Use the blank paper beside the emblem as the continuous field, then
    # overprint the inks from the source plate. The sheet's paper edges do not tile.
    w, h = source.size
    edge = source.crop((int(.07*w), int(.04*h), int(.91*w), int(.19*h)))
    # A square crop preserves the shape of the fibres.
    edge = edge.crop((0, 0, edge.height, edge.height))
    paper = repeat_patch(edge)
    scale = np.array([.92, .887, .82], dtype=np.float32) / paper.mean(axis=(0, 1))
    paper = np.clip(paper*scale, 0, 1)
    # At a metre per tile the sheet's macro photograph would magnify the
    # paper fibres. A sized ground keeps the printed wall smooth at play scale.
    ground = paper.mean(axis=(0, 1))
    paper = ground + (paper-ground)*.30
    scan = np.asarray(source, dtype=np.float32) / 255.
    blank = np.median(scan[:max(1, h//6)], axis=(0, 1))
    # A clean edge outside the printed unit allows a true half-drop repeat.
    ink = np.maximum(0., (blank-scan).mean(axis=2))
    yy, xx = np.where(ink > .27)
    if not xx.size:
        raise ValueError("The wallpaper source needs a dark printed device on a light paper field")
    bounds = (max(0, xx.min()-7), max(0, yy.min()-7), min(w, xx.max()+8), min(h, yy.max()+8))
    design = source.crop(bounds)
    design.thumbnail((134, 117), Image.Resampling.LANCZOS)
    design = np.asarray(design, dtype=np.float32) / 255.
    dye = np.clip((blank-design).mean(axis=2), 0, 1)
    mask = np.clip((dye-.045)/.14, 0., 1.)
    # Retain the tooth and registration of the source; flat ink cannot emboss
    # the wall. The olive and copper are quieter than standalone enamel signs.
    colour = paper.copy()
    coverage = np.zeros((FACE, FACE), dtype=np.float32)
    dh, dw = mask.shape
    for cx, cy in [(120,120),(360,120),(0,360),(240,360)]:
        y = (cy + np.arange(dh) - dh//2) % FACE
        x = (cx + np.arange(dw) - dw//2) % FACE
        field = np.ix_(y,x)
        opacity = .60 * mask[...,None]
        colour[field] = paper[field]*(1.-opacity) + design*scale*opacity
        coverage[field] = mask
    relief = response(paper, ("paper", .79, .027, .045))
    relief[...,2] -= coverage*.045
    return colour, relief


def bake(source, output, qa):
    with Image.open(source) as sheet:
        sheet = sheet.convert("RGB")
        w,h = sheet.size
        half=w//2
        raw=repeat_patch(sheet.crop((6,6,half-6,h-6)))
        raw += np.array([.885,.882,.855],dtype=np.float32)-raw.mean(axis=(0,1))
        paint=(raw,response(raw,("eggshell",.53,.037,.12)))
        paper=printed_paper(sheet.crop((half+5,4,w-5,h-4)))
    atlases=[Image.new("RGB",(CELL*2,CELL)) for _ in range(2)]
    if qa: qa.mkdir(parents=True,exist_ok=True)
    for col,(name,channels) in enumerate([("eggshell",paint),("wallpaper",paper)]):
        for atlas,data in zip(atlases,channels):
            tile=np.pad(data,((GUTTER,GUTTER),(GUTTER,GUTTER),(0,0)),mode="wrap")
            atlas.paste(rgb(tile),(col*CELL,0))
        if qa:
            rgb(channels[0]).save(qa/(name+".png"))
    output.mkdir(parents=True,exist_ok=True)
    atlases[0].save(output/"wallcovering_colour.webp",quality=94,method=6)
    atlases[1].resize((CELL,CELL//2),Image.Resampling.BOX).save(output/"wallcovering_response.png",optimize=True)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--qa",type=Path)
    args=parser.parse_args()
    bake(args.source,args.output,args.qa)
