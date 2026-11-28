"""Lay out Meridian's inlaid postal walk in metres. Fine stone grain stays on a tiling map."""

from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageOps
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.interpolate import PchipInterpolator
import court_decals

WIDTH, HEIGHT = 2048, 1024
X0, Z0, UNIT = -24., -28., 48. / WIDTH
X, Z = np.meshgrid(X0 + (np.arange(WIDTH, dtype='f') + .5) * UNIT,
                   Z0 + (np.arange(HEIGHT, dtype='f') + .5) * UNIT)


def inside(d, width=UNIT):
    return np.clip(.5 - d / width, 0., 1.)


def strip(d, centre, width):
    return inside(abs(d-centre) - .5*width)


def rounded_box(x, z, rx, rz, radius):
    dx, dz = abs(x) - (rx-radius), abs(z) - (rz-radius)
    return np.hypot(np.maximum(dx,0),np.maximum(dz,0)) + np.minimum(np.maximum(dx,dz),0) - radius


def curved_line(points):
    """Distance in metres to a smooth surveyed centreline (order may turn back)."""
    pts = np.asarray(points)
    lengths = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
    path = PchipInterpolator(lengths,pts)(np.linspace(0,lengths[-1],int(lengths[-1]/.012)+1))
    canvas=Image.new('L',(WIDTH,HEIGHT),1)
    ImageDraw.Draw(canvas).line([(float((x-X0)/UNIT),float((z-Z0)/UNIT)) for x,z in path],fill=0,width=1)
    return distance_transform_edt(np.asarray(canvas)).astype('f')*UNIT


def indexed_noise(a,b,seed):
    n=np.sin(a*73.47+b*29.617+seed)*7654.831
    return (n-np.floor(n))-.5


def marble(art):
    im=ImageOps.grayscale(Image.open(art/'marble-diff.jpg')).resize((600,600),Image.Resampling.LANCZOS)
    data=np.asarray(im,dtype='f');data=(data-np.median(data))/(np.std(data)+.01)
    return np.clip(data[(np.floor((Z+.29*X)*69).astype(int))%600,(np.floor((X-.19*Z)*69).astype(int))%600],-2.3,2.3)


def bake(art,out):
    rng=np.random.default_rng(31289)
    grain=marble(art)
    broad=gaussian_filter(rng.normal(size=X.shape).astype('f'),15.)
    broad /= max(.001,broad.std())
    row=np.floor((Z+.16)/.72)
    widths=np.choose(row.astype(int)%5,[1.49,1.46,1.51,1.43,1.47])
    stagger=np.choose(row.astype(int)%6,[.12,.83,.31,.99,.49,1.18])
    course=(X+stagger)/widths
    jx=abs(course-np.round(course))*widths
    jz=abs((Z+.16)/.72-np.round((Z+.16)/.72))*.72
    joint=np.minimum(jx,jz)
    seam=np.exp(-(joint/.018)**2).astype('f')
    lip=np.clip(joint/.048,0,1)
    variation=indexed_noise(row,np.floor(course),7)*13 + broad*1.45+grain*2.6
    color=(np.array([190,177,156],dtype='f')+variation[...,None]*[1.06,.99,.92]).astype('f')
    rough=np.full(X.shape,.62,'f');metal=np.zeros(X.shape,'f');height=lip*.0036
    def paint(mask,pigment,finish=None,m=0.,grain_weight=1.):
        w=np.minimum(1,mask).astype('f')
        tone=np.asarray(pigment,dtype='f')+(grain*2.8+broad*1.3)[...,None]*grain_weight
        color[:] += (tone-color)*w[...,None]
        if finish is not None: rough[:] += (finish-rough)*w
        metal[:] += (m-metal)*w
    # Public walk. A change of bond runs between the shop fronts and the press island.
    # The passage opens onto a pale cross-court forecourt for the post counter.
    public = inside(abs(Z+14.13)-1.29)*inside(abs(X+.5)-20.4)
    entry = rounded_box(X+12.10,Z+17.49,3.05,5.06,.42)
    field = inside(entry)
    paint(public*.60,[199,185,160],.54)
    paint(field,[200,187,162],.45)
    # Long slabs give the through walk one direction; the entry has short radial
    # divisions set out from the actual post threshold. All the openings stay clear.
    long_row=np.floor((Z+15.42)/.85)
    along=(X+.99*(long_row.astype(int)%2))/1.98
    beds=np.minimum(abs(along-np.round(along))*1.98,
                    abs((Z+15.42)/.85-np.round((Z+15.42)/.85))*.85)
    seam=seam*(1.-public)+np.exp(-(beds/.016)**2)*public
    threshold=np.hypot(X+12.,Z+22.62)
    arc=field*inside(abs(X+12.)-2.70)*inside(-Z-22.4)
    for radius in [1.56,2.03]:
        paint(arc*strip(threshold,radius,.095),[102,129,114],.47)
        paint(arc*strip(threshold,radius+.081,.032),[163,148,108],.38,.32)
    # Narrow border courses sit against the buildings; they finish at each doorway.
    # The open walking surface has no centre stripe or enclosing border.
    for door_row,z,reach in [([-12.,-6.,0.,6.,12.],-21.88,16.),([-10.,2.,10.],-11.82,15.)]:
        close=np.minimum.reduce([abs(X-cx) for cx in door_row])
        margin=inside(abs(X)-reach)*np.clip((close-1.02)/.09,0,1)
        paint(margin*strip(Z,z,.19),[110,136,122],.44)
        paint(margin*strip(Z,z-.17,.036),[165,150,112],.43,.25)
    curb=rounded_box(X+.15,Z+17.28,4.91,1.78,.26)
    paint(strip(curb,.064,.147),[108,116,105],.65)
    # Wet edges at the florist, dry fill between the two slate bands.
    fore=rounded_box(X+6.7,Z+22.27,3.50,1.27,.60)
    paint(inside(fore),[139,160,144],.52)
    paint(strip(fore,-.22,.13),[78,112,100],.43)
    fan=np.hypot((X+6.7)*.80,Z+23.22)
    for radius in [1.28,1.79,2.3,2.81]:
        paint(inside(fore)*strip(fan,radius,.046),[201,182,144],.46,.10)
    # Setts outside the goods hatch are replaced in short, interchangeable courses.
    # The receiving lane runs along the back of the press. Its setts turn into
    # the loading door between the island and the east end of the shop row.
    freight=curved_line([(-5.7,-20.04),(-.4,-20.04),(4.80,-20.04),(7.65,-20.04),
                         (9.38,-19.58),(10.22,-18.10),(10.22,-16.10),(11.32,-14.94)])
    dock=rounded_box(X-9.25,Z+21.64,4.83,1.33,.32)
    works=np.maximum(inside(freight-1.24),inside(dock))
    layer=np.floor((Z+.1)/.36)
    sett=(X + .39*(layer.astype(int)%2))/.78
    cuts=np.minimum(abs(sett-np.round(sett))*.78, abs((Z+.1)/.36-np.round((Z+.1)/.36))*.36)
    sett_tone=indexed_noise(layer,np.floor(sett),2)*13.
    paint(works,[154,150,132],.66)
    color[:] += (works*sett_tone)[...,None]
    # Visible saw cuts run through stone and the green courses. Filled terrazzo has wider divisions.
    seam *= 1.-.72*field
    seam = np.maximum(seam*(1.-works),works*np.exp(-(cuts/.015)**2))
    joint_lines=(np.minimum(jx,jz)<.045).astype('f')*field
    color[:] *= (1.-seam*.24)[...,None]
    height[:] -= .0038*seam
    rough[:] += .13*seam
    # Reset squares at each access cover show the repairs. The buried pipe has
    # no continuous painted line crossing a pedestrian route.
    bed=np.zeros(X.shape,'f')
    for cx,cz,a in [(-15.98,-15.44,.05),(-13.38,-18.94,-.07)]:
        px=(X-cx)*np.cos(a)+(Z-cz)*np.sin(a)
        pz=-(X-cx)*np.sin(a)+(Z-cz)*np.cos(a)
        patch=rounded_box(px,pz,.79,.78,.06)+.017*broad
        bed=np.maximum(bed,inside(patch))
        paint(inside(patch)*.63,[161,158,137],.68)
        paint(strip(patch,0.,.037)*.62,[118,116,96],.72)
    for cx,cz,wx,wz in [(5.07,-19.96,.84,.68),(13.18,-13.62,.78,.70)]:
        repair=rounded_box(X-cx,Z-cz,wx,wz,.095)
        paint(inside(repair)*.68,[164,161,140],.72)
        paint(strip(repair,0,.030),[113,109,92],.81)
    # Old hairline fractures stop at the saw cut. Their branches occupy a few slabs.
    for points in [[(-15.7,-17.35),(-15.39,-17.08),(-15.1,-17.03),(-14.86,-16.73)],
                   [(-15.39,-17.08),(-15.42,-16.81),(-15.26,-16.59)],
                   [(-4.1,-13.06),(-3.82,-13.15),(-3.51,-12.91),(-3.32,-12.95)],
                   [(8.2,-20.54),(8.46,-20.32),(8.9,-20.22),(9.19,-20.04)]]:
        fracture=curved_line(points)
        color[:] *= (1.-.23*np.exp(-(fracture/.018)**2)*(1.-.7*bed))[...,None]
    # Rubber follows the turn of the handcart; the two wheels wear distinct tracks.
    bend=curved_line([(-7.3,-14.45),(-3,-14.55),(2.4,-14.52),(5.,-14.56),(7.68,-15.5),(8.92,-18.0),(9.03,-21.10)])
    drag=(strip(bend,.40,.12)*.22+strip(bend,.40,.036)*.27)
    drag*=np.clip(.58+broad*.22+grain*.18,0,1)
    color[:] *= (1.-drag*.42)[...,None]; rough[:] -= drag*.32
    # Water darkens a few reached joints and pools in hollows near the florist drain.
    swale=np.exp(-((X+7.5)/2.22)**2-((Z+21.22)/.84)**2)
    second=np.exp(-((X-11.7)/1.82)**2-((Z+19.98)/.58)**2)
    damp=np.clip((np.maximum(swale,second)*1.33-.30 + .115*broad + .02*grain),0,1)*np.maximum(swale,second)
    color[:] *= (1.-(.18*damp+.13*damp*seam))[...,None]
    rough[:] = np.clip(rough - .39*damp-.04*field, .16,.91)
    drain=curved_line([(-7.5,-22.5),(-7.16,-21.55),(-7.02,-20.92),(-6.29,-20.52),(-5.52,-20.6)])
    sheet=np.exp(-(drain/(.21+.08*np.sin(X*1.7)))**2)*np.clip(.7+.23*broad,0,1)
    color[:] *= (1.-.21*sheet)[...,None]
    rough[:] = np.clip(rough-.33*sheet,.15,.93)
    # Partial wheel sweeps mark the stops, most strongly next to the press door.
    for cx,cz,rad,angle in [(-9.3,-13.1,1.27,-1.1),(7.33,-18.87,1.48,.38)]:
        px,pz=X-cx,Z-cz
        swept=np.cos(np.arctan2(pz,px)-angle)
        ribs=strip(np.hypot(px,pz),rad,.071)+.38*strip(np.hypot(px,pz),rad+.46,.061)
        rub=np.clip((swept-.48)*2.5,0,1)*np.clip(.56+broad*.25+grain*.09,0,1)*ribs
        color[:] *= (1.-.21*rub)[...,None]
        rough[:] = np.clip(rough-.15*rub,.15,.94)
    # Glass-cement edging and real bed joints change relief, even away from cast models.
    height[:] += .002*lip-.0018*seam-.002*joint_lines*.25
    court_decals.apply(color,rough,height,X0,Z0,UNIT)
    dz,dx=np.gradient(height,UNIT)
    data=np.dstack([np.clip(.5-dx*.95,0,1),np.clip(.5-dz*.95,0,1),rough,np.clip(metal,0,1)])
    Image.fromarray(np.uint8(np.clip(color,0,255))).save(out/'court_paving.jpg',quality=94,subsampling=0)
    Image.fromarray(np.uint8(data*255+.5)).save(out/'court_paving_finish.png',optimize=True)

if __name__=='__main__':
    bake(*map(Path,sys.argv[1:]))
