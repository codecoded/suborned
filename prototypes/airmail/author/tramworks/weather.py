"""Bake runoff, paint transfer and dust at the actual doors, drain outlets and parked trolley."""
import random
import numpy as np
from PIL import Image,ImageDraw
from stock import APRON,source,pixels,LAYOUT

def array(pic):
    return np.asarray(pic,dtype=np.float32).copy()

def image(col):
    return Image.fromarray(np.clip(col,0,255).astype('uint8'))

def cloud(size,seed,span):
    w,h=size
    noise=np.random.default_rng(seed).integers(0,256,(max(3,h//span),max(3,w//span)),dtype='uint8')
    return array(Image.fromarray(noise).resize(size,Image.Resampling.BICUBIC))/255.

def repeat_photo(im,size,pitch,flip_y=False):
    """Mirror neighbouring full swatches. Edges meet and joints stay the same width."""
    p=im.resize((pitch,pitch),Image.Resampling.LANCZOS)
    w,h=size; out=Image.new('RGB',size)
    # Start the wall and floor on different course lines.
    offset=-int(pitch*.13)
    for j,y in enumerate(range(offset,h,pitch)):
        for i,x in enumerate(range(offset,w,pitch)):
            tile=p.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if i%2 else p
            if flip_y and j%2: tile=tile.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            out.paste(tile,(x,y))
    return array(out)

def wall():
    size=pixels('wall');w,h=size
    x,y=np.meshgrid(np.linspace(-12.8,12.8,w),np.linspace(8.,0.,h))
    tile=repeat_photo(source('tile'),size,174,True)
    # Retain the joints and ceramic grain under the brighter sulphur-cream glaze.
    luma=tile@np.array([.24,.64,.12])
    tile=luma[...,None]*np.array([.57,.57,.55])+tile*np.array([.25,.25,.24])+np.array([65,62,52])
    # Glaziers replaced whole runs with pale salvage tile. Mortar and unpainted arrises survive the wash.
    patches=cloud(size,75,96)*.77+cloud(size,16,15)*.23
    repairs=np.clip((patches-.53)*3.2,0,1)*(1.-np.clip((152-luma)/90.,0,1))
    tile+=repairs[...,None]*np.array([18,19,17])
    course=(tile.mean(2)-tile.mean())/255.
    blue=Image.new('RGB',(w,164));rng=random.Random(671)
    offset=-27
    while offset<w:
        width=rng.randrange(175,390)
        left=rng.randrange(0,154);right=rng.randrange(340,506);bottom=rng.choice([431,473,504])
        panel=source('blue').crop((left,rng.randrange(0,95),right,bottom)).resize((width,164),Image.Resampling.LANCZOS)
        if rng.random()<.5:panel=panel.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        blue.paste(panel,(offset,0));offset+=width
    skirt=array(blue)[np.clip(((1.34-y)/1.36*163).astype(int),0,163),np.arange(w)[None,:]]
    boundary=cloud(size,34,29)*.025+cloud(size,107,3)*.022
    skirt=skirt*.90+np.array([17,21,19])
    # Two generations of splash paint. Patch lengths and tide heights come from the use of each bay.
    tide=.14+cloud(size,89,69)*.38+cloud(size,43,6)*.15
    salts=np.clip((tide-y)*4.9,0,1)*np.clip((cloud(size,62,7)-.29)*1.9,0,1)
    skirt=skirt*(1.-salts[...,None]*.41)+np.array([152,147,123])*salts[...,None]*.41
    col=np.where((y<1.36+boundary)[...,None],skirt*(1.+course[...,None]*.45),tile)
    mask=np.zeros((h,w))
    rng=random.Random(213)
    for pipe in LAYOUT['pipes']:
        for i in range(25):
            lead=pipe+rng.gauss(0,.18);span=rng.uniform(.025,.17)
            base=rng.uniform(.18,3); top=rng.uniform(5.7,8.3)
            stroke=np.exp(-((x-lead-.026*np.sin(y*1.6+lead))/span)**2)
            mask+=stroke*np.clip((y-base)*1.7,0,1)*np.clip((top-y),0,1)*rng.uniform(.05,.22)
        mask+=np.exp(-((x-pipe)/.38)**2)*.17
    # Dark tide at the foot and stronger weather at the eaves and pockets between door frames.
    n=cloud(size,81,22);fine=cloud(size,91,3)
    mask+=np.exp(-y/(.10+n*.31))*.55+(np.clip((y-7.45)/.55,0,1)*(.09+.24*n))
    for edge in [-2.0,2.70,4.17,6.35]:
        mask+=np.exp(-((x-edge)/.21)**2)*np.exp(-y/.74)*.42
    mask=np.clip(mask*(.57+.66*n),0,.79)
    col*=1.-mask[...,None]*np.array([.61,.65,.67])
    # A trolley rail rubs the jambs twice. Only the ends of journeys get these marks.
    marks=Image.new('L',size);d=ImageDraw.Draw(marks)
    for xc in [-2.13,2.78,4.11]:
        for i in range(34):
            ax=(xc+rng.gauss(0,.30)+12.8)/25.6*w;yy=(8.-rng.choice([.45,.76])-rng.gauss(0,.047))/8*h
            d.line((ax,yy,ax+rng.uniform(3,45),yy+rng.uniform(-2,2)),fill=rng.randrange(50,190),width=rng.choice([1,1,2]))
    m=array(marks)/255.
    col=col*(1.-m[...,None]*.74)+np.array([24,28,24])*m[...,None]*.74
    return image(col),np.clip(.53+.23*mask+.13*(1.-fine)+.1*(y<1.38),.35,.97)

def apron():
    size=pixels('apron');w,h=size
    x,z=np.meshgrid(np.linspace(-12.8,12.8,w),np.linspace(0,4.4,h))
    stone=repeat_photo(source('pavement'),size,274,True)
    variation=cloud(size,113,22);flecks=cloud(size,206,4)
    # Clearer worn stone in the walking line; the damp, tar and rubber stay concentrated near the works.
    outer=np.clip(z/3.3,0,1)
    col=stone*np.array([.78,.78,.78])+np.array([55,48,36])+outer[...,None]*np.array([33,31,27])
    damp=np.exp(-z/(.22+.44*variation))*.58
    for px in LAYOUT['pipes']:
        run=np.exp(-((x-px-.16*np.sin(z*2))/ (.14+.23*variation))**2)
        damp+=run*np.exp(-z/.85)*(.53+.24*variation)
    # Marks turn towards the roller door and broaden where the solid wheels pivot.
    rubber=np.zeros_like(damp)
    for offset in [-.49,.49]:
        line=-.12+offset+.063*z*z
        rubber+=np.exp(-((x-line)/.074)**2)*np.exp(-((z-1.73)/1.47)**2)
    for px,pz,wd,dep in [LAYOUT['cart'],LAYOUT['empties']]:
        damp+=.4*np.exp(-((x-px)/(wd*.66))**4-((z-pz)/(dep*.76))**4)
    damp=np.clip(damp*(.54+.66*variation),0,.85)
    col*=1.-damp[...,None]*np.array([.44,.43,.39])
    col*=1.-(.21*rubber*(.25+.75*flecks))[...,None]
    dust=np.exp(-((z-.30)/.23)**2)*np.maximum(0.,variation-.32)
    col+=dust[...,None]*np.array([24,17,9])
    # Sand and fresh binder settle against the existing slabs. Trace the returns as well as the long cuts.
    edge=np.full_like(x,9.)
    for i,((a,depth),(b,_)) in enumerate(zip(APRON,APRON[1:])):
        dx=np.maximum(np.maximum(a-x,x-b),0.)
        edge=np.minimum(edge,np.hypot(dx,z-depth))
        other=APRON[i-1][1] if i else 0.
        dz=np.maximum(np.maximum(min(other,depth)-z,z-max(other,depth)),0.)
        edge=np.minimum(edge,np.hypot(x-a,dz))
    edge=np.minimum(edge,12.8-x)
    grit=np.exp(-edge/(.10+.13*flecks))*(.68+.26*variation)
    col=col*(1.-.34*grit[...,None])+np.array([116,118,112])*.34*grit[...,None]
    seam=np.clip((.042+.035*flecks-edge)*38.,0.,1.)
    col*=1.-seam[...,None]*.47
    return image(col),np.clip(.81-.46*damp-.13*rubber-.12*seam+.10*(variation-.5),.32,.92)
