"""Print the small paper and botanical fragments which collect at the street edges."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageOps
from court_decals import font

SIZE = 256
NAMES = ('TramTicket','Transfer','Waybill','Newsprint','FloristSlip','FallenLeaf','Petals','Seal')


def paper(rng, colour, torn=False):
    im=Image.new('RGBA',(SIZE,SIZE))
    draw=ImageDraw.Draw(im)
    edge=[]
    for side in range(4):
        for t in range(0,230,6):
            j=int(rng.integers(-3,4)) if torn else 0
            edge.append(((13+t,14+j),(241+j,13+t),(241-t,241+j),(14+j,241-t))[side])
    draw.polygon(edge,fill=colour+(255,))
    return im


def tile(index, press):
    rng=np.random.default_rng(619+index)
    name=NAMES[index]
    if name in ('FallenLeaf','Petals'):
        im=Image.new('RGBA',(SIZE,SIZE));d=ImageDraw.Draw(im)
        if name=='FallenLeaf':
            d.polygon([(38,214),(57,162),(64,120),(105,79),(208,38),(194,94),
                       (156,149),(105,173),(68,183)],fill=(99,105,52,255))
            d.line([(34,231),(80,165),(125,125),(191,64)],fill=(133,113,66),width=6)
            for j in range(4):
                x,y=87+21*j,158-21*j
                d.line((x,y,x-7,y-26),fill=(144,139,83),width=3)
        else:
            for x,y,r,c in [(73,103,24,(182,96,62)),(144,169,19,(195,122,81)),(175,65,13,(187,111,66)),(54,189,9,(114,124,68))]:
                d.polygon([(x-r,y),(x-r*.8,y-r*.64),(x,y-r*.43),(x+r*.68,y-r),
                           (x+r,y-r*.59),(x+r*.71,y+r*.25),(x,y+r)],fill=c+(255,))
        return im
    colours=[(204,181,126),(145,165,148),(192,170,125),(190,181,157),(157,165,140),(),(),(173,99,65)]
    im=paper(rng,colours[index],name in ('Newsprint','Waybill','FloristSlip'))
    d=ImageDraw.Draw(im);ink=(57,67,57,255);rust=(129,70,53,255)
    if name in ('TramTicket','Transfer'):
        d.rectangle((24,27,232,66),fill=ink)
        d.text((128,47),'MERIDIAN TRANSIT',font=font(20),fill=(217,206,170),anchor='mm')
        d.text((39,86),'04' if index==0 else '07',font=font(80),fill=ink)
        d.text((143,111),'SINGLE' if index==0 else 'TRANSFER',font=font(13),fill=ink)
        for j in range(11): d.line((27+j*19,172,36+j*19,172),fill=rust,width=3)
        d.text((26,187),'A 19684' if index==0 else 'C 70146',font=font(25,False),fill=ink)
        for cx,cy in [(213,89),(211,138)]:d.ellipse((cx-8,cy-8,cx+8,cy+8),fill=(0,0,0,0))
    elif name=='Newsprint':
        news=ImageOps.fit(press.crop((0,0,press.width//2,press.height//2)).convert('RGB'),(224,222))
        im.paste(news,(17,15),im.getchannel('A').crop((17,15,241,237)))
        d=ImageDraw.Draw(im);d.polygon([(13,194),(76,222),(152,235),(206,216),(247,229),(247,255),(0,255)],fill=(0,0,0,0))
    elif name=='Seal':
        d.ellipse((35,30,218,219),outline=(198,178,130),width=6)
        d.text((126,116),'AIR',font=font(53),fill=(205,185,145),anchor='mm')
        d.line((63,151,183,151),fill=ink,width=5);d.line((77,165,168,165),fill=ink,width=3)
        d.polygon([(0,190),(60,197),(99,176),(141,214),(246,204),(256,254),(0,254)],fill=(0,0,0,0))
    else:
        d.text((25,32),'PARCEL POST' if name=='Waybill' else 'VALE FLORIST',font=font(24),fill=ink)
        d.rectangle((25,72,227,202),outline=ink,width=3)
        for y in [99,128,161]: d.line((26,y,225,y),fill=ink,width=2)
        d.line((154,73,154,201),fill=ink,width=2)
        d.text((36,111),'S 27-8',font=font(18,False),fill=ink)
        d.line([(31,178),(54,168),(60,173),(73,162),(119,165)],fill=rust,width=3)
    raw=np.array(im)
    grain=rng.normal(0,3.3,raw.shape[:2])+1.7*np.sin(np.arange(SIZE)[None,:]*.15)
    raw[:,:,:3]=np.clip(raw[:,:,:3].astype(float)+grain[:,:,None],0,255)
    return Image.fromarray(raw)


def run(directory):
    press=Image.open(directory/'yard_print.jpg')
    sheet=Image.new('RGBA',(SIZE*4,SIZE*2))
    for i in range(len(NAMES)):
        sheet.paste(tile(i,press),((i%4)*SIZE,(i//4)*SIZE))
    sheet.save(directory/'court_ephemera.png',optimize=True)

if __name__=='__main__':run(Path(sys.argv[1]))
