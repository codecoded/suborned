"""Metric stonework for Parcel Court. Each bed owns the colour, joints and relief of its pieces."""

from typing import NamedTuple

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

WIDTH, HEIGHT = 2048, 1024
X0, Z0, UNIT = -38., -24.5, 1. / 32.
X, Z = np.meshgrid(X0 + (np.arange(WIDTH, dtype='f') + .5) * UNIT,
                   Z0 + (np.arange(HEIGHT, dtype='f') + .5) * UNIT)


def inside(distance):
    return np.clip(.5 - distance / UNIT, 0., 1.)


def rounded(x, z, half_width, half_depth, radius):
    dx = abs(x) - (half_width - radius)
    dz = abs(z) - (half_depth - radius)
    return np.hypot(np.maximum(dx, 0.), np.maximum(dz, 0.)) + np.minimum(np.maximum(dx, dz), 0.) - radius


def along_return(x, z, half_width, half_depth, radius):
    """Chainage around a rounded corner, measured from the middle of one straight face."""
    side = np.maximum(abs(x) - (half_width - radius), 0.)
    end = np.maximum(abs(z) - (half_depth - radius), 0.)
    arc = radius * np.arctan2(side, end)
    return np.minimum(abs(x), half_width - radius) + arc + np.maximum(half_depth - radius - abs(z), 0.) * (side > 0.)


class Bed(NamedTuple):
    u: np.ndarray
    v: np.ndarray
    key: np.ndarray
    side: np.ndarray
    end: np.ndarray
    width: float | np.ndarray
    depth: float | np.ndarray


def bed(u, v, col, row, width, depth):
    # Integer keys also select the quarry face and grain direction of a slab.
    key = (col.astype('i') * 317 + row.astype('i') * 941) % 8191
    return Bed(u, v, key, np.minimum(u, 1. - u) * width, np.minimum(v, 1. - v) * depth, width, depth)


def courses(x, z, width, depth, stagger=.5, period=None):
    row = np.floor(z / depth)
    across = x / width + (row % 2) * stagger
    col = np.floor(across)
    u, v = across-col, z/depth-row
    if period is not None:
        # A staggered half-slab crosses the repeat boundary. Both halves belong to the same cut.
        col = col % round(period/width)
        row = row % round(period/depth)
    return bed(u, v, col, row, width, depth)


def herringbone(x, z, unit):
    # Pairs of squares tile the whole plane. Each vertical pair interlocks with
    # a horizontal pair. All colour and wear lookups use the full uncut paver.
    along = (x+z) * (.5**.5 / unit)
    cross = (z-x) * (.5**.5 / unit)
    i, j = np.floor(along).astype('i'), np.floor(cross).astype('i')
    phase = (i-j) % 4
    horizontal = phase < 2
    col = i - (phase == 1)
    row = j - (phase == 2)
    u = np.where(horizontal, (along-col)*.5, (cross-row)*.5)
    v = np.where(horizontal, cross-row, along-col)
    return bed(u, v, col, row, unit*2., unit)


# Interiors of separate stones on the project's Marble 01 scan. The bedding
# in the photograph belongs to the photographed floor and stays out of these crops.
FACES = np.array([
    [.043,.022,.323,.193], [.363,.023,.630,.191], [.676,.021,.975,.191],
    [.081,.230,.446,.422], [.484,.231,.671,.418], [.714,.226,.976,.420],
    [.031,.466,.288,.656], [.330,.468,.565,.655], [.611,.466,.888,.657],
    [.084,.710,.300,.963], [.335,.711,.549,.970], [.585,.717,.797,.969]
],dtype='f')


def quarry_uv(u, v, key, size):
    face = FACES[key % len(FACES)]
    su = np.where(key % 2 == 0, u, 1.-u)
    sv = np.where(key % 5 < 3, v, 1.-v)
    height, width = size
    ix = ((face[...,0] + su * (face[...,2]-face[...,0])) * (width-1)).astype('i')
    iz = ((face[...,1] + sv * (face[...,3]-face[...,1])) * (height-1)).astype('i')
    return iz, ix


class Paving:
    def __init__(self, art):
        self.scan = np.asarray(Image.open(art/'marble-diff.jpg').convert('RGB'), dtype='f')
        self.scan -= np.median(self.scan, axis=(0,1))
        self.polish = np.asarray(Image.open(art/'marble-rough.jpg').convert('L'), dtype='f') / 255.
        rng = np.random.default_rng(42791)
        noise = rng.normal(size=X.shape).astype('f')
        self.mottle = gaussian_filter(noise, 9.)
        self.mottle /= self.mottle.std()
        self.grit = gaussian_filter(noise, .82)
        self.grit /= self.grit.std()
        self.colour = np.zeros((*X.shape,3), 'f')
        self.rough = np.zeros_like(X)
        self.height = np.zeros_like(X)
        self.joint = np.zeros_like(X)
        self.metal = np.zeros_like(X)
        self.interlock = np.zeros_like(X)

    def lay(self, coverage, course, colour, rough, assortment=12., joint_width=.013, depth=.0045, chips=1., interlock=False):
        """Replace the whole top surface, including its bedding, inside the cut."""
        u, v, key, side, end = course[:5]
        iz, ix = quarry_uv(u, v, key, self.scan.shape[:2])
        mineral = np.clip(self.scan[iz,ix], -29., 24.)
        lot = ((key * 37 % 67) / 66. - .5).astype('f')
        tone = np.asarray(colour, dtype='f') + mineral*1.02
        tone += (lot*assortment + self.mottle*1.8 + self.grit*1.25)[...,None]
        distance = np.minimum(side,end)
        corner = np.hypot(side,end)
        chipped = chips * (.005*np.maximum(0., self.grit) + .020*np.exp(-(corner/.085)**2)*np.clip(self.mottle+.50,0.,1.))
        to_edge = distance - chipped
        joint = np.clip(.5 + (joint_width*.5-to_edge)/UNIT, 0., 1.)
        bevel = np.clip(1. - np.maximum(0., to_edge-joint_width*.5) / .026, 0., 1.)
        tone += ((1.-joint)*bevel*5.)[...,None]
        mortar = np.maximum(tone*.55, np.array([74.,69.,60.])) + self.grit[...,None]*3.0
        # The small dock joints are resolved from their bond in the shader.
        # Keep only a broad contact stain in the survey at that location.
        tone += (mortar-tone)*joint[...,None]*(.18 if interlock else 1.)
        r = np.clip(rough + .75*(self.polish[iz,ix]-.505) + lot*.07 + joint*.19, .19, .93)
        relief = -depth*(.65*bevel + joint)*(.16 if interlock else 1.) + .0006*lot + .00018*self.grit
        self.colour += (tone - self.colour)*coverage[...,None]
        self.rough += (r - self.rough)*coverage
        self.height += (relief - self.height)*coverage
        self.joint += (joint - self.joint)*coverage
        self.metal *= 1.-coverage
        self.interlock += (float(interlock) - self.interlock)*coverage

    def finish(self, mask, colour, roughness, metal=0.):
        self.colour += (np.asarray(colour,dtype='f')-self.colour)*mask[...,None]
        self.rough += (roughness-self.rough)*mask
        self.metal += (metal-self.metal)*mask

    def write(self, out):
        dz,dx = np.gradient(self.height,UNIT)
        # Below the midpoint A carries metal, above it the vitrified bond mask.
        # Both blend back to ordinary non-metal stone at material boundaries.
        finish = .5 + .5*(self.interlock-self.metal)
        packed = np.stack((.5-dx*.72, .5-dz*.72, self.rough, finish),axis=-1)
        Image.fromarray(np.uint8(np.clip(self.colour,0,255))).save(out/'court_paving.jpg',quality=94,subsampling=0)
        Image.fromarray(np.uint8(np.clip(packed,0,1)*255+.5)).save(out/'court_paving_finish.png',optimize=True)


def bake_aggregate(art, out):
    """A joint-free, repeatable 0.8 m detail tile. RG slopes, B mineral tone, A roughness."""
    size = 512
    scan = np.asarray(Image.open(art/'terrazzo.jpg').convert('L').resize((size,size)),dtype='f')
    grit = scan - gaussian_filter(scan,2.3,mode='wrap')
    grit /= max(1.,grit.std())
    rng = np.random.default_rng(9703)
    chip = Image.new('L',(size,size),128)
    draw = ImageDraw.Draw(chip)
    for i in range(1950):
        x,z = rng.uniform(0,size,2)
        radius = rng.uniform(1.2,4.6)
        phase = rng.uniform(0.,np.pi)
        angles = np.linspace(0,np.pi*2,5,endpoint=False)+phase
        lengths = radius*rng.uniform(.57,1.16,5)
        corners = np.stack([x+np.cos(angles)*lengths,z+np.sin(angles)*lengths*.67],axis=1)
        mineral = int(rng.choice([52,80,103,167,184,213]))
        for dx in ([0,size] if x<6 else ([0,-size] if x>size-6 else [0])):
            for dz in ([0,size] if z<6 else ([0,-size] if z>size-6 else [0])):
                draw.polygon([tuple(p) for p in corners+[dx,dz]],fill=mineral)
    chips = gaussian_filter((np.asarray(chip,dtype='f')-128.)/128.,.37,mode='wrap')
    relief = .15*grit + .33*chips
    dx = (np.roll(relief,1,axis=1)-np.roll(relief,-1,axis=1))*.5
    dz = (np.roll(relief,1,axis=0)-np.roll(relief,-1,axis=0))*.5
    data = np.stack((.5+dx*.52,.5+dz*.52,.49+grit*.12+chips*.71,.58+.052*grit-.22*abs(chips)),axis=-1)
    Image.fromarray(np.uint8(np.clip(data,0,1)*255+.5)).save(out/'finish_pavement.png',optimize=True)
