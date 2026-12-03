"""Print and finish one 1K sheet for the Harbour newsstand and coin machines.

python3 atlas.py original-Sunpop.glb pressings.npz
The original cabinet supplies the enamel and steel maps. Blender projects its controls onto the play tier.
"""
import io
import json
import math
from pathlib import Path
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

HERE=Path(__file__).resolve().parent
GAME=HERE.parents[1]/"game/records"
SLOTS=("ivory","cherry","ink","nickel","ochre","rubber","bottle","opal",
       "sunpop","daily","paper","revue","flight","science","rack","coin")
FONT=HERE.parents[3]/"presentation/assets/fonts/Barlow-SemiBold.ttf"
SIZE=248


def uv(slot,u,v):
    if slot=="timber":
        slot="opal"
        v=.53+.46*v
    elif slot=="opal": v=.47*v
    i=SLOTS.index(slot)
    return ((256*(i%4)+4.5+247*u)/1024,(256*(i//4)+4.5+247*v)/1024)


def source_images(path):
    raw=path.read_bytes()
    n=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+n])
    blob=memoryview(raw)[28+n:]
    images={}
    for image in doc["images"]:
        v=doc["bufferViews"][image["bufferView"]]
        off=v.get("byteOffset",0)
        with Image.open(io.BytesIO(blob[off:off+v['byteLength']])) as im:
            images[image['name']]=im.convert('RGB').resize((SIZE,SIZE),Image.Resampling.LANCZOS)
    return images


def caption(im,word,where,height,colour,serif=False,italic=False,limit=230):
    name="Times New Roman"+(" Bold Italic" if italic else " Bold")+".ttf"
    face=Path("/System/Library/Fonts/Supplemental")/name if serif else FONT
    if not face.exists(): face=FONT
    draw=ImageDraw.Draw(im)
    while height>4:
        font=ImageFont.truetype(str(face),height)
        if draw.textlength(word,font=font)<=limit: break
        height-=1
    draw.text(where,word,fill=colour,font=font,anchor="mm")


def periodical(art,index):
    ink="#243737";cream="#ede1c5"
    im=Image.new("RGB",(SIZE,SIZE),cream)
    draw=ImageDraw.Draw(im)
    if index==0:
        caption(im,"THE ATLAS DAILY",(124,20),34,ink,True)
        draw.line((8,39,239,39),fill=ink,width=2)
        caption(im,"HARBOUR EDITION     •     ONE PENNY",(124,46),9,ink)
        caption(im,"NEW LINE OPENS",(124,65),27,ink,True)
        im.paste(ImageOps.fit(art,(223,111)),(12,84))
        for k in range(3):
            for j in range(7):
                x=12+k*76
                draw.line((x,202+j*5,x+65-(k*13+j*7)%14,202+j*5),fill="#777567")
    else:
        im.paste(ImageOps.fit(art,(SIZE-10,196)),(5,46))
        title=["","MATINÉE","SKYWAYS","MODERN MECHANICS"][index]
        colour=["","#9d3128","#24505e","#23394b"][index]
        draw.rectangle((0,0,247,44),fill=colour)
        caption(im,title,(124,21),34,cream,serif=index==1,italic=index==1)
        draw.rectangle((14,218,233,238),fill=cream)
        caption(im,["","THE LYRIC • SPECIAL ISSUE","THE ZEPHYR FLYING BOATS","THE CITY AT WORK"][index],(123,228),12,ink)
    return im


def fascia(slot):
    # Print at the badge's physical aspect, then pack into the square UV swatch.
    sun=slot=="sunpop"
    height=86 if sun else 58
    pic=Image.new("RGB",(SIZE,height),"#efdfb8")
    draw=ImageDraw.Draw(pic)
    if sun:
        for j in range(11):
            a=math.pi*j/10
            draw.line((41+20*math.cos(a),47-20*math.sin(a),41+33*math.cos(a),47-33*math.sin(a)),fill="#b48739",width=2)
        draw.pieslice((23,30,59,66),180,360,fill="#da9435")
        for y,w in ((51,30),(55,19),(59,11)):
            draw.line((41-w/2,y,41+w/2,y),fill="#a63a27",width=2)
        caption(pic,"Sunpop",(151,34),47,"#a52e26",True,True,limit=152)
        caption(pic,"CHILLED   •   BOTTLED",(148,66),12,"#723426",limit=150)
    else:
        for y in (3,height-4):draw.line((6,y,241,y),fill="#9c613e",width=2)
        caption(pic,"ATLAS DAILY",(124,22),35,"#1e3441",True)
        caption(pic,"THE HARBOUR EDITION",(124,45),10,"#745141")
    return pic.resize((SIZE,SIZE),Image.Resampling.LANCZOS)


def build(source,bake):
    images=source_images(source)
    art=Image.open(HERE/'harbour_print.webp').convert("RGB")
    colour=Image.new("RGB",(1024,1024));surface=Image.new("RGBA",colour.size)
    enamel=Image.open(HERE/'tx_vitreous_enamel_ivory_albedo_512.png').convert('L').resize((SIZE,SIZE),Image.Resampling.LANCZOS)
    enamels={'ivory','cherry','ink','ochre'}
    paints=[('ivory_enamel','#ebdeb9',104),('ivory_enamel','#b33b2a',84),('teal_enamel','#234564',95),
        ('brushed_stainless','#c1b9a7',80),('ivory_enamel','#dc9b39',92),('tire_rubber','#242e32',159),
        ('teal_enamel','#436e57',62),('ivory_enamel','#ffe6ae',106)]
    for i,slot in enumerate(SLOTS):
        surf=np.empty((SIZE,SIZE,4),np.uint8)
        surf[:]=(128,128,175,255)
        if i<8:
            substrate,dye,rough=paints[i]
            grain=np.asarray(enamel if slot in enamels else images[substrate+'_basecolor'].convert('L'),float)
            grain=(grain-np.mean(grain))/(max(2.,np.std(grain)))
            colour_value=np.asarray(tuple(bytes.fromhex(dye[1:])),float)
            pic=Image.fromarray(np.uint8(np.clip(colour_value+grain[:,:,None]*(4.0 if slot in enamels or slot=="nickel" else 2.),0,255)))
            nrm=np.asarray(images[substrate+'_normal'])[:,:,:2].astype(float)
            surf[:,:,:2]=np.clip(128+(nrm-128)*.48,0,255)
            surf[:,:,2]=np.clip(rough+grain*(7. if slot in enamels else 4.),0,255)
            if slot in enamels:
                dy,dx=np.gradient(grain)
                surf[:,:,:2]=np.clip(128+np.stack([-dx,dy],axis=-1)*4.5,0,255)
            if slot=="opal":
                wood=Image.open(GAME/'cafe_walnut.jpg').convert('RGB')
                pic.paste(ImageOps.fit(wood,(SIZE,122)),(0,126))
                surf[126:,:,2]=142
        elif slot in ("sunpop","daily"):
            pic=fascia(slot)
            surf[:,:,2]=100
        elif i<14:
            j=i-10;s=art.width//2
            pic=periodical(art.crop((j%2*s,j//2*s,(j%2+1)*s,(j//2+1)*s)),j)
        else:
            key="bottles" if slot=="rack" else "selector"
            pic=Image.fromarray(bake[key]);surf=bake[key+'_finish']
        at=(i%4*256,i//4*256)
        for target,tile in ((colour,pic),(surface,Image.fromarray(surf))):
            gutter=np.pad(np.asarray(tile),((4,4),(4,4),(0,0)),mode="edge")
            target.paste(Image.fromarray(gutter),at)
    colour.save(GAME/'street_machine_print.jpg',quality=92,subsampling=0,optimize=True)
    surface.save(GAME/'street_machine_finish.png',optimize=True)
    # Recover the original service-robot response lost when the FBX was converted.
    original=HERE.parents[3]/'unity/Assets/Suborned/Scenery/HarbourRobots/ServiceSurface.png'
    metal,coat,_,smooth=Image.open(original).convert('RGBA').split()
    Image.merge('RGB',(metal,ImageOps.invert(smooth),coat)).resize((128,128),Image.Resampling.BOX).save(GAME/'service_response.png',optimize=True)


if __name__=="__main__":
    build(Path(sys.argv[1]),np.load(sys.argv[2]))
