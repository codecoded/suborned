"""Bake the metric ashlar, porcelain, stove enamel and drawn metal used throughout Harbour."""
from pathlib import Path

import numpy as np
from PIL import Image

from harbour_stock import cut
from surface_grain import OVERLAP, join_edge

GAME = Path(__file__).resolve().parents[1] / "game"
TILE, GUTTER = 496, 8
# Surface extent in metres and whole panel counts, shared with physical_finish in Godot.
PANELS = {
    "limestone": (6.4, 2.88, 4, 4),
    "porcelain": (3.9, 2.4, 3, 3),
    "enamel": (3.6, 2.72, 3, 2),
    "nickel": (.91, .53, 1, 1),
}


def wall_tile(kind):
    width, height, cols, rows = PANELS[kind]
    px, py = width/TILE, height/TILE
    yy, xx = np.mgrid[:TILE, :TILE] + .5
    row = np.floor(yy*rows/TILE).astype(int)
    along = xx*cols/TILE + (.5*(row%2) if kind == "limestone" else 0.)
    u, v = along%1, (yy*rows/TILE)%1
    key = np.floor(along).astype(int)%cols + row*cols
    span_x, span_y = width/cols, height/rows
    # The brushed metal quadrant is seamless, including the partial mill repeat at its edges.
    if kind == "nickel":
        sy, sx = np.mgrid[:TILE+OVERLAP, :TILE+OVERLAP] + .5
        stock = cut(kind, sx*px, sy*py, max(px,py))
        fibre = join_edge(join_edge(stock, TILE).T, TILE).T
        tone = .495 + .125*fibre
        rough = .305 - .105*fibre
        relief = .00032*fibre
    else:
        fibre = cut(kind, u*span_x, v*span_y, max(px,py), key, quarter_turns=kind=="limestone")
        # Keep the construction at its measured spacing, whatever finish fills the panel.
        across = np.minimum(u,1-u) * span_x
        up = np.minimum(v,1-v) * span_y
        joint = np.maximum(np.exp(-(across/(.007+.26*px))**2), np.exp(-(up/(.007+.26*py))**2))
        bevel = (1.-np.exp(-(across/.024)**2))*(1.-np.exp(-(up/.024)**2))
        lot = ((13*key+7)%17-8)/8.
        if kind=="limestone":
            tone = .535 + .255*fibre + .031*lot - .25*joint
            rough = .49 - .105*fibre + .19*joint
            relief = .0042*bevel + .0014*fibre
        elif kind=="porcelain":
            lip = np.maximum(np.exp(-((across-.025)/.014)**2),np.exp(-((up-.025)/.014)**2))
            tone = .54 + .132*fibre + .022*lot - .255*joint - .028*lip
            rough = .25 - .07*fibre + .27*joint - .037*lip
            relief = .0038*bevel + .00095*lip + .00055*fibre
        else:
            crown = np.sin(np.pi*u)*np.sin(np.pi*v)
            tone = .49 + .153*fibre + .014*lot + .022*crown - .205*joint
            rough = .23 - .075*fibre + .19*joint
            relief = .0028*bevel + .004*crown + .00055*fibre
    dx = (np.roll(relief,1,1) - np.roll(relief,-1,1))/(2*px)
    dy = (np.roll(relief,1,0) - np.roll(relief,-1,0))/(2*py)
    inv = .5/np.sqrt(1+dx*dx+dy*dy)
    # Filter and compress as linear data. Alpha has its own BC3 block for the stone figure.
    return np.dstack((.5+dx*inv, .5+dy*inv, rough, tone))


def build():
    sheet = Image.new("RGBA", (1024,1024))
    for i, name in enumerate(PANELS):
        values = np.uint8(np.rint(np.clip(wall_tile(name),0,1)*255))
        padded = np.pad(values, ((GUTTER,GUTTER),(GUTTER,GUTTER),(0,0)), mode="wrap")
        sheet.paste(Image.fromarray(padded), (i%2*512, i//2*512))
    sheet.save(GAME/"records/architectural_finishes.png", optimize=True)


if __name__ == "__main__":
    build()
