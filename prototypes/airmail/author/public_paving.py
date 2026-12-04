"""Bake the two public entrances into spare cells of the existing Harbour course atlas."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

HERE = Path(__file__).resolve().parent
GUARD = 12


def cover(distance, pixel):
    return np.clip(.5 - distance / pixel, 0., 1.)


def box(x, z, left, back, width, depth):
    # Negative inside; Euclidean distance outside keeps the nickel return crisp at corners.
    u, v = abs(x - left - width / 2) - width / 2, abs(z - back - depth / 2) - depth / 2
    return np.hypot(np.maximum(u, 0.), np.maximum(v, 0.)) + np.minimum(np.maximum(u, v), 0.)


def sample(im, u, v, mode="nearest"):
    return np.stack([map_coordinates(channel, (v,u), order=1, mode=mode, prefilter=False)
                     for channel in im.transpose(2,0,1)], axis=-1)


class Court:
    def __init__(self, bounds, survey, city, finish, stock, size):
        left, back, width, depth = bounds
        # Interior texel centres have an exact affine address in the play shader.
        z, x = np.mgrid[:size, :size].astype("f")
        self.x = left + (x + .5) * width / size
        self.z = back + (z + .5) * depth / size
        self.pitch = width/size, depth/size
        self.pixel = max(self.pitch)
        self.edge = np.minimum.reduce((self.x-left,left+width-self.x,self.z-back,back+depth-self.z))
        u, v = (self.x-survey[0])/survey[2], (self.z-survey[1])/survey[3]
        self.base = sample(city,u*city.shape[1]-.5,v*city.shape[0]-.5)
        self.original = sample(finish,u*finish.shape[1]-.5,v*finish.shape[0]-.5)/255.
        self.colour = self.base.copy()
        self.rough = self.original[:,:,2].copy()
        self.seal = self.original[:,:,3].copy()
        self.height = np.zeros_like(self.x)
        self.coverage = np.zeros_like(self.x)
        self.stock = stock

    def grain(self, kind, x, z, key=0, span=1.0):
        # Band-limit the ImageGen mineral stock to the baked texel footprint.
        # Mirror within each cut. A fresh orientation and starting point follow its real joint.
        tile = self.stock[kind]
        key = np.asarray(key,dtype="i")
        turn = key % 4
        u = np.where(turn%2, z, x) * np.where(turn>=2,-1.,1.)
        v = np.where(turn%2, x, z) * np.where((turn==1)|(turn==2),-1.,1.)
        sigma = max(.4,self.pixel*tile.shape[0]/span*.4)
        ink = gaussian_filter(tile,sigma=(sigma,sigma,0))
        return sample(ink,u*tile.shape[1]/span+key*13%317,v*tile.shape[0]/span+key*41%313,"mirror")

    def lay(self, mask, colour, rough, seal, height=0.):
        m = np.clip(mask,0.,1.)
        self.colour += (colour-self.colour)*m[:,:,None]
        self.rough += (rough-self.rough)*m
        self.seal += (seal-self.seal)*m
        self.height += (height-self.height)*m
        self.coverage = np.maximum(self.coverage,m)

    def flags(self, mask, origin, size, rgb, rough, tone=7., stock=0):
        u, v = self.x-origin[0], self.z-origin[1]
        w, d = size
        col, row = np.floor(u/w).astype("i"), np.floor(v/d).astype("i")
        key=(col*73+row*301)%1297
        u,v=u%w,v%d
        grain=self.grain(stock,u,v,key,.74)
        if stock == 2:
            # The porphyry chips already have a strong value range at this atlas density.
            grain *= .58
        lot=((key%11)/10.-.5)*tone
        joint=np.minimum.reduce([u,w-u,v,d-v])
        groove=cover(joint-.009,self.pixel)
        colour=np.asarray(rgb)+grain*.95+lot[:,:,None]-groove[:,:,None]*46.
        self.lay(mask,colour,rough+groove*.18-grain[:,:,1]*.0014,.23*(1.-groove),
                 -.0035*groove+grain[:,:,1]*.000055)

    def images(self):
        fade = np.clip(self.edge/.45,0.,1.)
        fade = fade*fade*(3.-2.*fade)
        colour=self.base+(self.colour-self.base)*fade[:,:,None]
        nz,nx=np.gradient(self.height,*reversed(self.pitch))
        bump=np.stack((.5-.5*nx,.5-.5*nz),axis=-1)
        normal=self.original[:,:,:2]+(bump-self.original[:,:,:2])*self.coverage[:,:,None]
        data=np.dstack((normal,self.rough,self.seal))
        data=self.original+(data-self.original)*fade[:,:,None]
        return [np.uint8(np.clip(colour,0.,255.)+.5), np.uint8(np.clip(data,0.,1.)*255.+.5)]


def records(c, terrace):
    flight=terrace["flights"][0]
    x,z=c.x-flight["at"],c.z-flight["foot"]
    px=c.pixel
    span=flight["span"]
    # Place the replacement only where the actual stair and paving meet. The plinth
    # is outside this rectangle and the porch keeps the grade baked for its canopy.
    field=cover(box(x,z,-5.8,-4.1,11.6,7.36),px)
    c.flags(field,(0.,0.),(1.20,1.20),(190,177,155),.49,12.)
    tread=cover(box(x,z,-span/2,-flight["length"],span,flight["length"]),px)
    lane=np.exp(-(x/1.38)**4)
    grain=c.grain(0,x,z,np.floor((z+.01)/.36).astype("i")%35,.91)
    c.lay(tread,np.array([155,147,137])+grain+lane[:,:,None]*[6,7,7],
          .55-.13*lane+.002*abs(grain[:,:,1]),.19+.09*lane,grain[:,:,1]*.00005)
    # A cream cast frame encloses three progressively longer porphyry courses.
    sill=cover(box(x,z,-3.68,.17,7.36,1.34),px)
    chips=c.grain(1,x,z,span=.63)
    c.lay(sill,[184,166,140]+chips*.87,.46,.24,chips[:,:,1]*.00008)
    outline=np.full_like(x,10.)
    for i,half in enumerate((2.35,2.66,2.97)):
        outline=np.minimum(outline,box(x,z,-half,.42+i*.25,half*2,.25))
    insert=cover(outline-.036,px)
    nickel=c.grain(3,x,z,span=.82)
    c.lay(insert,[157,154,147]+nickel*.45,.33,.82,.0012)
    bed=cover(outline,px)
    red=c.grain(2,x,z,(np.floor(x/.98).astype("i")+53)%37,span=1.27)
    saw=cover(np.minimum(x%.98,.98-x%.98)-.008,px)
    saw=np.maximum(saw,cover(abs((z-.42+.125)%.25-.125)-.006,px))
    c.lay(bed,[93,48,66]+red*.91-saw[:,:,None]*16.,.43+.13*saw,.25,-.0016*saw)
    # Six rose flags fill the pocket against the west cheek of the flight.
    # The rear course butts into the plinth and the front joint meets the bottom riser.
    terrace_left, terrace_back, _, terrace_depth = terrace["rect"]
    cheek = flight["at"] - span / 2
    wall_face = terrace_back + terrace_depth
    bay_width = min(2.40, cheek - terrace_left)
    bay_depth = flight["foot"] - wall_face
    left = cheek - bay_width
    bay = cover(box(c.x, c.z, left, wall_face, bay_width, bay_depth), px)
    c.flags(bay, (left, wall_face), (bay_width / 3, bay_depth / 2),
            (144, 120, 120), .55, tone=8., stock=2)


def exchange(c):
    x,z,px=c.x,c.z,c.pixel
    # The sheltered apron runs to the actual deck edge at z=-22. Its joints end on
    # the bottoms of the façade piers. The public pavement retains its 1.2 m grid.
    c.flags(cover(box(x,z,-64.5,-28.48,12.65,10.85),px),(0.,0.),(1.20,1.20),(192,178,157),.48,14.)
    for i,(left,back) in enumerate(((-60.,-21.6),(-59.4,-21.6),(-59.4,-21.0),(-58.8,-21.0),(-58.2,-21.0))):
        c.flags(cover(box(x,z,left,back,.60,.60),px),(0.,0.),(.60,.60),
                (173+i*2,157+i*2,148+i*2),.57,4.)
    apron=cover(box(x,z,-64.50,-28.48,12.60,6.48),px)
    chips=c.grain(1,x,z,span=.56)
    under=np.exp(-((x+59.5)/1.30)**4-((z+24.29)/.57)**2)
    older=cover(box(x,z,-61.47,-26.84,3.95,2.32),px)
    exposed=chips*np.where(chips[:,:,1:2]>0,.88,.48)
    ground=[78,75,71]+exposed*.85+older[:,:,None]*[9,7,6]+under[:,:,None]*[6,5,4]
    c.lay(apron,ground,.52-.15*under+.033*np.clip(-chips[:,:,1]/32.,-1.,1.),.30, chips[:,:,1]*.000055)
    # Newsprint curls to the left in the approach view. Only the metal globe is metallic.
    mask=np.asarray(Image.open(HERE/'atlas_daily_inlay.png').convert('RGB'),dtype='f')/255.
    u=(x+60.11)/3.00
    v=(z+24.72)/1.64
    mark=sample(mask,u*(mask.shape[1]-1),v*(mask.shape[0]-1))
    inside=(u>=0)&(u<=1)&(v>=0)&(v<=1)
    wear=.90-.29*np.exp(-((x+60.11)/.43)**2-((z+23.90)/.48)**2)
    c.lay(mark[:,:,0]*inside*wear,[219,203,167]+chips*.32,.37,.39,.0004)
    c.lay(mark[:,:,1]*inside*.96,[199,162,94]+chips*.25,.31,.79,.00065)
    # Only the short removable drain cover is slotted. Solid nickel edges collect
    # the drip the rest of the way along this bay.
    length=cover(np.maximum(-64.5-x,x+51.9),px)
    for edge in (-22.05,-21.94):
        line=cover(abs(z-edge)-.019,px)*length
        c.lay(line,[158,141,111],.34,.79,-.001)
    drain=cover(box(x,z,-57.28,-22.07,.85,.16),px)
    c.lay(drain,[76,72,62],.57,.35,-.0035)
    slot=cover(abs((x+57.28)%.090-.045)-.020,px)*drain
    c.lay(slot,[42,44,40],.72,.02,-.007)
    radius=np.hypot(x+56.43,(z+26.42)*1.13)
    sector=(z>-26.3)&(x>-56.8)
    for r in (.73,.94):
        rub=cover(abs(radius-r)-.043,px)*sector*.62
        c.lay(rub,[68,65,61]+chips*.32,.60,.13)


def public_charts(sheets, dest, plan):
    city=np.asarray(Image.open(dest/'civic_paving.jpg'),dtype='f')
    finish=np.asarray(Image.open(dest/'terrace_finish.png'),dtype='f')
    source=np.asarray(Image.open(HERE/'public_paving_stock.webp').convert('RGB'),dtype='f')
    stock=[]
    for row in np.array_split(source,2,axis=0):
        for tile in np.array_split(row,2,axis=1):
            stock.append(tile-np.median(tile.reshape(-1,3),axis=0))
    size=512-2*GUARD
    for index,(name,bake) in enumerate((("records",records),("exchange",exchange)),start=1):
        c=Court(plan['paving']['publicCourts'][name],plan['paving']['bounds'],city,finish,stock,size)
        if name=="records":
            bake(c,plan["terraces"][0])
        else:
            bake(c)
        for atlas,raw in zip(sheets,c.images()):
            padded=np.pad(raw,((GUARD,GUARD),(GUARD,GUARD),(0,0)),mode='edge')
            atlas.paste(Image.fromarray(padded),(index*512,0))
