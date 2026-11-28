"""Author the cast/terrazzo atlas in physical units. Project the height master to tangent slopes and cavity AO."""

from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
from scipy.ndimage import gaussian_filter, maximum_filter

PARTS = {
    "Swallow": (0,0,1024,3.38,3.38), "PneumaticCover": (1024,0,512,1.22,1.22),
    "Channel": (1536,0,512,1.48,.36), "VaultLights": (1024,512,512,1.42,.43),
    "DoorSaddle": (1536,512,512,1.82,.72)
}


def smooth(d, width):
    return np.clip(.5-d/width,0.,1.)


def font(size):
    for fp in ['/System/Library/Fonts/Supplemental/Arial Bold.ttf','/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf']:
        if Path(fp).is_file():
            return ImageFont.truetype(fp,size=size)
    return ImageFont.load_default(size)


def inscription(n, words, radius, upper=True):
    mask=Image.new('L',(n,n))
    size=round(n*.043);f=font(size)
    advances=np.array([f.getlength(c)+size*.12 for c in words])
    extent=advances.sum()/(radius*n)
    along=(np.cumsum(advances)-advances*.5)/(radius*n)
    angles=(along-extent/2)*(1 if upper else -1) + (-np.pi/2 if upper else np.pi/2)
    for c,a in zip(words,angles):
        if c==' ': continue
        glyph=Image.new('L',(3*size,3*size));ImageDraw.Draw(glyph).text((1.5*size,1.5*size),c,font=f,fill=255,anchor='mm')
        deg=-np.degrees(a+(np.pi/2 if upper else -np.pi/2))
        g=glyph.rotate(deg,resample=Image.Resampling.BICUBIC)
        px=n*(.5+radius*np.cos(a));py=n*(.5+radius*np.sin(a))
        mask.paste(g,(round(px-g.width/2),round(py-g.height/2)),g)
    return np.asarray(mask,dtype='f')/255.


class Casting:
    def __init__(self, size, width, depth, seed):
        self.size=size;self.width=width;self.depth=depth
        i,j=np.mgrid[:size,:size]
        self.u=(j+.5)/size;self.v=(i+.5)/size
        self.x=(self.u-.5)*width;self.y=(self.v-.5)*depth
        self.pixel=max(width,depth)/size
        self.rng=np.random.default_rng(seed)
        self.grit=self.rng.normal(0,1,(size,size))
        self.body=np.empty((size,size,3),'f');self.body[:]=[59.,68.,64.]
        self.height=np.zeros((size,size),'f');self.rough=np.full((size,size),.66,'f')
        self.metal=np.full((size,size),.6,'f');self.glow=np.zeros((size,size),'f')

    def surface(self, mask, color, z, rough, metal, glow=0.):
        self.body += (np.array(color)-self.body)*mask[...,None]
        for canvas,value in [(self.height,z),(self.rough,rough),(self.metal,metal),(self.glow,glow)]:
            canvas += (value-canvas)*mask

    def nail(self,x,y,r,angle):
        px,py=self.x-x,self.y-y;rad=np.hypot(px,py);s=self.pixel
        self.surface(smooth(rad-r*1.11,1.1*s),[45,58,55],.001,.7,.3)
        self.surface(smooth(rad-r,1.3*s),[154,145,118],.006,.35,.76)
        line=abs(px*np.sin(angle)+py*np.cos(angle))-.0017
        groove=smooth(np.maximum(line,rad-r*.72),s*.9)
        self.surface(groove,[62,66,58],.003,.61,.45)

    def hatch(self):
        rad=np.hypot(self.x,self.y);a=np.arctan2(self.y,self.x);s=self.pixel
        v=smooth(rad-.606,1.3*s)
        self.surface(v,[82,94,84],.003,.55,.73)
        for radius,w,c,h in [(.584,.018,[155,147,120],.010),(.544,.006,[45,54,48],.002),(.429,.012,[151,145,119],.009),(.255,.014,[143,134,105],.009)]:
            self.surface(smooth(abs(rad-radius)-w/2,s*1.2),c,h,.37,.80)
        vane=np.sin(12*a+(rad-.3)*5.)
        cuts=smooth(np.maximum.reduce([rad-.398,.27-rad,(vane-.14)*.024]),.003)
        self.surface(cuts,[34,46,46],-.013,.88,.28)
        lab=inscription(self.size,'MERIDIAN AIR POST',.391)+inscription(self.size,'PNEUMATIC WORKS',.391,False)
        self.surface(np.minimum(1,lab),[171,157,123],.009,.39,.71)
        hub=smooth(rad-.205,.003)
        self.surface(hub,[66,98,89],.008,.42,.48)
        for k in range(3):
            lx=self.x*np.cos(k*2*np.pi/3)+self.y*np.sin(k*2*np.pi/3)
            ly=-self.x*np.sin(k*2*np.pi/3)+self.y*np.cos(k*2*np.pi/3)
            shape=np.maximum.reduce([abs(ly-.22*lx)-(.028-.11*lx),-lx,lx-.148])
            self.surface(smooth(shape,.0025),[183,158,108],.012,.30,.8)
        for k in range(8):
            a0=k*np.pi/4+np.pi/8
            self.nail(.563*np.cos(a0),.563*np.sin(a0),.0105,a0*.64)

    def channel(self):
        x,y=self.x,self.y;s=self.pixel
        edge=np.maximum(abs(x)-.729,abs(y)-.170)
        self.surface(smooth(edge,.003),[104,103,86],.006,.49,.74)
        slot=np.maximum(abs(x)-.675,abs(y)-.126)
        self.surface(smooth(slot,.003),[23,32,31],-.019,.81,.18)
        span=(x+abs(y)*.76+.025)/.092
        bar=(abs(span-np.round(span))-.18)*.092
        ribs=smooth(np.maximum(bar,slot),.0036)
        self.surface(ribs,[130,128,103],.008,.46,.76)
        self.surface(smooth(np.maximum(abs(y)-.009,slot),.002),[145,137,110],.009,.4,.75)
        for side in [-1,1]:
            for row in [-1,1]:self.nail(side*.702,row*.143,.011,side+row*.32)

    def glass(self):
        x,y=self.x,self.y
        self.surface(np.ones_like(x),[76,87,78],.002,.61,.61)
        edge=np.maximum(abs(x)-.69,abs(y)-.199)
        self.surface(smooth(edge,.003),[106,105,84],.005,.47,.69)
        inner=np.maximum(abs(x)-.666,abs(y)-.174)
        self.surface(smooth(inner,.003),[41,53,50],.003,.65,.44)
        for i in range(8):
            for row in range(2):
                dx=abs(x-(i-3.5)*.163);dy=abs(y-(row-.5)*.164)
                octagon=np.maximum.reduce([dx-.067,dy-.067,(dx+dy-.107)*.708])
                ring=smooth(octagon-.008,.003)
                self.surface(ring,[118,125,109],.007,.51,.69)
                lens=smooth(octagon,.003)
                z=.006+np.maximum(0,-octagon)*.12
                col=[101,154,145] if (i+row)%5 else [147,152,120]
                self.surface(lens,col,z,.22,.16,.26 if (i+row)%5 else .41)
                bevel=smooth(abs(octagon+.007)-.0035,.0024)
                self.surface(bevel,[147,181,159],.009,.20,.14,.21)
        for i in [-1,1]:
            for j in [-1,1]: self.nail(i*.679,j*.185,.008,i*j)

    def saddle(self):
        x,y=self.x,self.y
        self.surface(np.ones_like(x),[131,127,107],.004,.47,.64)
        inset=np.maximum(abs(x)-.862,abs(y)-.302)
        self.surface(smooth(inset,.004),[53,62,59],.005,.79,.09)
        rail=(abs((y+.003)/.041-np.round((y+.003)/.041))-.12)*.041
        ridges=smooth(np.maximum(rail,inset+.012),.0028)
        self.surface(ridges,[92,98,88],.008,.57,.17)
        for x0 in [-.61,.61]:
            self.surface(smooth(np.maximum(abs(x-x0)-.008,inset-.006),.003),[159,150,124],.008,.35,.78)
        for i in [-1,1]:
            for j in [-1,1]: self.nail(i*.877,j*.329,.014,.8+i*.23)

    def swallow(self,art):
        im=Image.open(art/'courier-swallow.jpg').convert('RGB').resize((self.size,self.size),Image.Resampling.LANCZOS)
        self.body[:]=np.asarray(im,dtype='f')
        r,g,b=self.body.transpose(2,0,1)
        dark=(g-r>4) & (g<150)
        self.rough[:]=.38+.08*dark+self.grit*.02
        self.metal[:]=.012
        # Ground aggregate and mineral divisions have shallow relief and respond to the real sun.
        value=.21*r+.71*g+.08*b
        self.height[:]=(value-gaussian_filter(value,2.))*.000013
        # The alpha channel stores the stone insert mask on the swallow tile.
        # The pale binder comes from the surrounding terrazzo at world coordinates.
        coral=np.clip((r-g-32.)/34.,0,1)
        green=np.clip((g-r+4.)/14.,0,1)*np.clip((213.-r)/46.,0,1)
        dark=np.clip((169.-value)/40.,0,1)
        self.glow[:]=np.maximum.reduce([coral,green,dark])
        margin=np.minimum.reduce([self.u,1-self.u,self.v,1-self.v])
        self.glow[:]*=np.clip((margin-.006)/.014,0,1)

    def images(self):
        h=gaussian_filter(self.height,.64)
        dy,dx=np.gradient(h,self.depth/self.size,self.width/self.size)
        dx=np.clip(dx,-2.1,2.1);dy=np.clip(dy,-2.1,2.1)
        normal=np.dstack((-dx,dy,np.ones_like(h)))
        normal/=np.linalg.norm(normal,axis=2,keepdims=True)
        # Cavity attenuation is measured against neighbouring heights on the same master.
        occ=np.zeros_like(h)
        for radius,weight in [(3,.23),(7,.26),(15,.19)]:
            above=np.maximum(0,maximum_filter(h,size=radius,mode='nearest')-h)
            occ+=np.minimum(1.,above/(radius*self.pixel*.36+.001))*weight
        patina=gaussian_filter(self.grit,4.);patina/=max(patina.std(),.001)
        tone=(self.grit*1.9+patina*2.8)*self.metal
        base=np.uint8(np.clip(self.body+tone[...,None],0,255))
        orm=np.dstack([1-occ,np.clip(self.rough+self.grit*.017,.12,.97),self.metal,self.glow])
        return [Image.fromarray(base),Image.fromarray(np.uint8(np.clip(normal*.5+.5,0,1)*255+.5)),
                Image.fromarray(np.uint8(np.clip(orm,0,1)*255+.5))]


def make(art,out):
    sheets=[Image.new('RGB',(2048,1024)),Image.new('RGB',(2048,1024)),Image.new('RGBA',(2048,1024))]
    for i,(name,(left,top,n,w,d)) in enumerate(PARTS.items()):
        cast=Casting(n,w,d,812+i)
        if name=='Swallow': cast.swallow(art)
        else: {'PneumaticCover':cast.hatch,'Channel':cast.channel,'VaultLights':cast.glass,'DoorSaddle':cast.saddle}[name]()
        for sheet,patch in zip(sheets,cast.images()):sheet.paste(patch,(left,top))
    sheets[0].save(out/'paving_cast.jpg',quality=94,subsampling=0)
    sheets[1].save(out/'paving_cast_n.png',optimize=True)
    sheets[2].save(out/'paving_cast_orm.png',optimize=True)

if __name__=='__main__':make(*map(Path,sys.argv[1:]))
