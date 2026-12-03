"""Local UV charts for Rocket Lane. Coordinates run rightwards along the frontage and out into the lane."""
from pathlib import Path
import json
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
GAME=HERE.parents[1]/"game"/"records"
LAYOUT=json.loads((GAME/"tramworks_lane.json").read_text())
SIZE=2048
# A saw-cut repair widens at the roller door. Both the silhouette and the bitumen joint use these survey points.
APRON=[(-12.8,1.86),(-9.6,2.65),(-5.8,3.05),(-2.75,3.99),(2.98,3.33),
       (6.75,2.74),(10.20,2.11),(12.8,0)]
# Each chart has its own mip gutter. No in-game atlas wrapping or extra draw for the lettering.
RECT={
    "wall":(4,4,2044,644), "apron":(4,656,2044,1008),
    "red":(4,1024,504,1528), "blue":(516,1024,1016,1528),
    "metal":(1028,1024,1528,1528), "glass":(1540,1024,2044,1528),
    "sign":(4,1542,1292,1744), "dial":(1304,1542,1638,1879), "notices":(1650,1542,2044,2044),
    "kraft":(4,1756,238,2044), "dark":(250,1756,498,1840), "news":(250,1852,498,2044), "opal":(510,1756,636,2044), "oxide":(648,1756,778,2044),
    "ticket":(790,1756,1000,2044), "bay":(1012,1756,1292,2044), "plate":(1304,1892,1638,2044)
}
def uv(name,u,v):
    x,y,r,b=RECT[name]
    return ((x+.5+(r-x-1)*u)/SIZE,(y+.5+(b-y-1)*v)/SIZE)
def source(name):
    index=["tile","red","blue","pavement","metal","paper"].index(name)
    x=index%3*512;y=index//3*512
    return Image.open(HERE/"works_stock.webp").convert("RGB").crop((x+3,y+3,x+509,y+509))
def pixels(name):
    l,t,r,b=RECT[name]
    return r-l,b-t
def paste_padded(sheet,im,rect,pad=4):
    x,y,r,b=rect
    a=np.asarray(im);a=np.pad(a,((pad,pad),(pad,pad))+((0,0),)*(a.ndim-2),mode="edge")
    sheet.paste(Image.fromarray(a),(x-pad,y-pad))
