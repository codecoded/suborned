"""Bake a shared finish atlas from the original district swatches and a lane-aligned wear field."""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

N=256
ROOT=Path.home()/"Projects/the-suborned-store/testbed-art/district-road"
PALETTE=["#dfdac2","#b7bcb5","#227875","#494c48","#c4dfd1","#b99a6a","#434e4e","#c4c5b7",
         "#73746c","#416b70","#245750","#fdc584","#323f40","#39716d","#ac5e47","#8a6952"]
def build(out,game):
    atlas=Image.new("RGB",(N*4,N*4)); data=Image.new("RGB",atlas.size)
    rng=np.random.default_rng(1957)
    for i,colour in enumerate(PALETTE):
        src=("pearl-base-v1","gold-base-v1","enamel-base-v1","asphalt-base")[i%4]
        source=ROOT/(src+".webp")
        grain=Image.open(source if source.exists() else game/"assets/pavement.jpg").convert("L").resize((N,N))
        tex=Image.blend(Image.new("RGB",(N,N),colour),ImageOps.colorize(grain,"#243134","#fff1d7"),.17 if i!=8 else .32)
        draw=ImageDraw.Draw(tex,"RGBA")
        relief=Image.new("L",(N,N),128); h=ImageDraw.Draw(relief)
        if i in (0,2,3,12,14):
            for x in [2,254]:
                draw.line((x,0,x,N),fill=(38,49,45,110),width=2);h.line((x,0,x,N),fill=68,width=2)
            draw.line((5,0,5,N),fill=(255,250,217,95),width=2)
        if i in (1,9,15):
            for y in range(N):
                if rng.random()<.7: draw.line((0,y,N,y),fill=(255,240,202,int(rng.integers(2,16))))
        if i in (4,11):
            for x in range(0,N,12):
                draw.line((x,0,x,N),fill=(64,92,93,64),width=3);h.line((x,0,x,N),fill=102,width=3)
        if i==5:
            for x in range(16,N,32):
                for y in range(16,N,32):
                    draw.ellipse((x-7,y-6,x+8,y+9),fill="#736b53");draw.ellipse((x-7,y-8,x+6,y+5),fill="#d2b786")
                    h.ellipse((x-7,y-7,x+7,y+7),fill=174)
        if i==6:
            draw.rounded_rectangle((2,6,253,248),radius=16,outline="#87948a",width=9)
            for x in range(23,240,19):
                draw.rounded_rectangle((x,43,x+9,206),5,fill="#202c2d",outline="#7b887a",width=2)
                h.rectangle((x,43,x+9,206),fill=65)
            for x in (15,240):
                for y in (18,237):draw.ellipse((x-4,y-6,x+4,y+6),fill="#9d9b87")
        if i==8:
            for row in range(8):
                for col in range(-1,8):
                    x=col*48+(row%2)*24;y=row*32
                    lum=int(rng.integers(-13,16))
                    draw.rounded_rectangle((x+2,y+2,x+46,y+30),3,fill=(118+lum,120+lum,112+lum,175),outline="#565d56",width=2)
                    h.rounded_rectangle((x+2,y+2,x+46,y+30),3,fill=165,outline=85,width=2)
        if i==9:
            # Transom, mullion and reflections of the opposite colonnade.
            refl=Image.open(game/"assets/arcade_reflection.jpg").convert("RGB").resize((480,256)).crop((84,0,340,256))
            tex=Image.blend(tex,refl,.30);draw=ImageDraw.Draw(tex,"RGBA")
            for x in [3,250]:draw.line((x,0,x,N),fill="#3a5054",width=7)
            for y in [53,248]:draw.line((0,y,N,y),fill="#81958d",width=4)
        if i in (10,13):
            draw.rounded_rectangle((6,9,N-7,N-10),radius=19,outline="#d3bc81",width=4)
            font="/System/Library/Fonts/Supplemental/Arial Narrow Bold.ttf"
            def words(s,y,pt):
                try:f=ImageFont.truetype(font,pt)
                except OSError:f=ImageFont.truetype("DejaVuSans.ttf",pt)
                draw.text((128,y),s,font=f,anchor="mm",fill="#fae8bb",stroke_width=0)
            if i==10:
                words("HARBOUR TRANSIT",41,20);words("FOUNTAIN",105,42);words("QUAY",160,54);words("RECORDS SHUTTLE",219,18)
            else:
                words("CIVIC TRANSIT",39,23);words("L I F T",108,57);draw.line((42,159,214,159),fill="#c9ba93",width=3);words("G   •   1   •   2",196,25)
        relief=np.array(relief.filter(ImageFilter.GaussianBlur(.7)),dtype=float)/255.
        dy,dx=np.gradient(relief)
        normal=np.stack([-dx*2.,dy*2.,np.ones_like(dx)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
        rough=[.55,.29,.35,.86,.28,.69,.63,.83,.80,.22,.39,.28,.61,.38,.45,.57][i]
        pack=np.dstack((normal[:,:,0]*.5+.5,normal[:,:,1]*.5+.5,np.clip(rough+(np.asarray(grain)/255.-.5)*.09,0,1)))
        pos=(i%4*N,i//4*N);atlas.paste(tex,pos);data.paste(Image.fromarray((pack*255).astype("uint8")),pos)
    atlas.save(out/"finishes.jpg",quality=92);data.save(out/"relief.png",optimize=True)

def wear(out,network):
    from shapely.geometry import LineString
    scale=8;origin=(-116,-69);size=(1312,816)
    maps=[Image.new("L",size) for _ in range(3)]
    def pix(p):return tuple(round((p[i]-origin[i])*scale) for i in range(2))
    for route in network["routes"]:
        line=LineString(route["points"]+[route["points"][0]])
        for side in [-.77,.77]:
            rail=line.offset_curve(side)
            if rail.geom_type!="LineString":continue
            ImageDraw.Draw(maps[0]).line([pix(p) for p in rail.coords],fill=160,width=6,joint="curve")
    rng=np.random.default_rng(1958)
    for x,z in [(-55.5,4.2),(-65,9.45),(-29.3,-18),(-23.7,-10),(-99,-23)]:
        for j in range(33):
            p=(x+rng.normal()*1.55,z+rng.normal()*.8);r=rng.uniform(.18,1.05)
            ImageDraw.Draw(maps[2]).ellipse((pix((p[0]-r,p[1]-.3*r)),pix((p[0]+r,p[1]+.3*r))),fill=int(rng.integers(40,160)))
    for x,z,w,d in [(-28,-6,1.1,4.6),(-23.5,-33,2.1,5.),(-59,15.,5.8,1.6),(-79,29,3.7,1.7)]:
        ImageDraw.Draw(maps[1]).rounded_rectangle((pix((x,z)),pix((x+w,z+d))),radius=2,fill=140)
    Image.merge("RGB",[m.filter(ImageFilter.GaussianBlur(b)) for m,b in zip(maps,[2.9,.6,1.4])]).save(out/"lane_wear.png")
