"""Bake the five inside faces and a second furniture depth for four closed Harbour windows."""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageOps

GAME=Path(__file__).resolve().parents[1]/"game"
TILE, PAD = 192, 6
S = 360
WALL=[(201,178,131),(163,184,171),(210,185,153),(179,174,148)]
TRIM=[(70,100,93),(116,64,51),(85,96,104),(58,89,77)]
INK=(62,52,43)
PAPER=(222,204,162)
BRASS=(187,152,89)
ARCHIVE=Image.open(GAME/"records/salon_windows.jpg").convert("RGB")
wood=Image.open(GAME/"records/cafe_walnut.jpg").convert("RGB")

def tint(col,k):
    return tuple(min(255,round(v*k)) for v in col[:3])

def surface(room, face):
    """Face UVs run left to right on each wall. Floor and ceiling start at the window sill."""
    colour=WALL[room]
    rng=np.random.default_rng(409*room+face)
    yy,xx=np.mgrid[0:S,0:S]/(S-1)
    if face in (3,4):
        depth=yy
        light=.86-.25*depth+.088*np.exp(-8*((xx-.60)**2+(depth-.72)**2))
        col=(231,216,183) if face==3 else (133,118,91)
    else:
        depth=xx if face==1 else 1-xx if face==2 else np.ones_like(xx)
        light=1.05-.31*depth-.105*np.exp(-yy*10)
        col=colour
    grain=rng.normal(0,.009,(S,S))
    out=Image.fromarray(np.uint8(np.clip((light+grain)[:,:,None]*col,0,255)))
    d=ImageDraw.Draw(out)
    def rect(x,y,w,h,col):
        d.rectangle((x*S,y*S,(x+w)*S,(y+h)*S),fill=col)
    def line(x,y,ex,ey,col,width=2):
        d.line((x*S,y*S,ex*S,ey*S),fill=col,width=width)
    if face in (3,4):
        if face==3:
            for y in (.24,.76):
                rect(.12,y,.76,.034,tint(TRIM[room],.9))
                rect(.16,y+.004,.68,.018,(228,215,176))
        else:
            for i in range(6):
                line(0,i/5,1,i/5,(99,91,74))
                for j in range(4):
                    x=(j+(i%2)*.5)/3
                    line(x,i/5,x,(i+1)/5,(99,91,74))
        return out.convert("RGBA")
    rect(0,.68,1,.32,tint(TRIM[room],.82)); rect(0,.678,1,.015,BRASS)
    rect(0,.952,1,.048,tint(TRIM[room],.53))
    for x in (.08,.34,.65,.92):
        line(x,.72,x,.925,tint(TRIM[room],.65))
    rect(0,.032,1,.024,tint(col,.78));rect(0,.058,1,.006,tint(col,1.06))
    if face==0:
        # The original salon art appears as framed prints or glazed cabinets on the rear wall.
        # The outer room, its corners, its floor and its foreground are authored independently.
        x,y=room%2,room//2
        w,h=ARCHIVE.size
        old=ARCHIVE.crop((x*w//2,y*h//2,(x+1)*w//2,(y+1)*h//2))
        if room in (0,3):
            rect(.14,.185,.71,.417,INK)
            out.paste(ImageOps.fit(old,(int(.67*S),int(.374*S))), (int(.16*S),int(.206*S)))
            for x in (.385,.624): rect(x,.201,.013,.39,BRASS)
        else:
            rect(.29,.18,.42,.33,INK);rect(.30,.19,.40,.31,PAPER)
            out.paste(ImageOps.fit(old,(int(.37*S),int(.28*S))),(int(.315*S),int(.205*S)))
        for x in (.07,.93):
            rect(x-.014,.375,.028,.058,BRASS)
            d.ellipse(((x-.029)*S,.277*S,(x+.029)*S,.373*S),fill=(248,216,144))
    elif (room+face)%3!=2:
        rect(.22,.25,.52,.22,tint(col,.64));rect(.227,.257,.507,.204,PAPER)
        for k in range(4):
            line(.26,.30+k*.034,.68-k*.045,.30+k*.034,tint(TRIM[room],.8))
    return out.convert("RGBA")

def furniture(room):
    # Render freestanding forms together at the half-depth plane. Transparent space
    # between chair legs and beneath a desk reveals the room as the eye moves.
    out=Image.new("RGBA",(S,S)); d=ImageDraw.Draw(out)
    def project(x,h,z): return (S*(x+.13*(z-.5)),S*(1-h-.115*(z-.5)))
    def box(x,y,z,w,h,depth,mat):
        def face(coords,col): d.polygon([project(*v) for v in coords],fill=col)
        a,b,c=x+w,y+h,z+depth
        face([(x,y,z),(a,y,z),(a,b,z),(x,b,z)],tint(mat,.90))
        face([(a,y,z),(a,y,c),(a,b,c),(a,b,z)],tint(mat,.67))
        face([(x,b,z),(a,b,z),(a,b,c),(x,b,c)],tint(mat,1.12))
    walnut=(119,77,48)
    if room in (0,2):
        for x in (.19,.75):
            box(x,.032,.49,.026,.318,.17,BRASS)
        box(.165,.346,.43,.65,.037,.30,walnut)
        box(.188,.266,.46,.59,.079,.19,TRIM[room])
        box(.28,.381,.47,.14,.035,.10,PAPER)
        box(.590,.381,.48,.095,.02,.085,BRASS)
        box(.629,.397,.50,.012,.16,.023,BRASS)
        box(.568,.549,.47,.145,.055,.091,TRIM[room])
    elif room==1:
        for x in (.13,.48,.65,.87): box(x,.035,.42,.022,.176,.11,BRASS)
        for x,w in [(.09,.44),(.61,.31)]:
            box(x,.194,.42,w,.063,.25,(143,73,56))
            box(x,.246,.62,w,.16,.055,TRIM[room])
            box(x,.244,.43,.035,.08,.18,walnut)
    else:
        for x in (.17,.61): box(x,.04,.46,.027,.55,.19,BRASS)
        for i in range(3):
            y=.15+i*.197;box(.15,y,.43,.54,.025,.27,walnut)
            for j in range(4-i):
                box(.20+j*.085,y+.026,.48,.065,.088+.022*(j%3),.15,[TRIM[room],PAPER,walnut][(i+j)%3])
    return out

def build():
    out=Image.new("RGBA",(6*TILE,4*TILE))
    for room in range(4):
        for face in range(6):
            im=furniture(room) if face==5 else surface(room,face)
            tile=im.resize((TILE-2*PAD,TILE-2*PAD),Image.Resampling.LANCZOS)
            arr=np.pad(np.array(tile),((PAD,PAD),(PAD,PAD),(0,0)),mode="edge")
            out.paste(Image.fromarray(arr),(face*TILE,room*TILE))
    out.save(GAME/"records/sealed_rooms.png",optimize=True)

if __name__=="__main__": build()
