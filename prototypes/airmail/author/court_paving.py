"""Parcel Court and the booking platform, laid out in metres on the original walking plane."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt

import court_decals
from court_masonry import WIDTH, HEIGHT, X0, Z0, UNIT, X, Z, Paving, bed, courses, herringbone, inside, rounded, along_return, bake_aggregate


def curved_line(points):
    """Distance in metres from a measured route or a winding fracture."""
    pts = np.asarray(points)
    lengths = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
    path = PchipInterpolator(lengths,pts)(np.linspace(0,lengths[-1],int(lengths[-1]/.012)+1))
    canvas = Image.new('L',(WIDTH,HEIGHT),1)
    ImageDraw.Draw(canvas).line([((x-X0)/UNIT,(z-Z0)/UNIT) for x,z in path],fill=0,width=1)
    return distance_transform_edt(np.asarray(canvas)).astype('f')*UNIT


def kerb(surface, distance, along, width, length, colour):
    # Each edging block turns with the masonry it retains. Its cross joints end at the arris.
    mask = inside(abs(distance)-width*.5)
    surface.lay(mask,courses(along,distance+width*.5,length,width,0.),colour,.67,18.,.016,.007)


def forecourt(surface):
    # The limestone shipment was cut in three course widths. Break the end joints
    # and reinstate three whole flags along the pneumatic service run.
    row = np.floor((Z+24.26)/.76).astype('i')
    width = np.choose(row%3,[1.48,1.25,1.63]).astype('f')
    offset = np.choose(row%5,[.04,.62,.19,.83,.39]).astype('f')
    flags = courses(X+offset,Z+24.26,width,.76,.36)
    surface.lay(np.ones_like(X),flags,[189,176,151],.64,21.,.017,.0058)
    def key_at(x,z):
        return flags.key[int((z-Z0)/UNIT),int((x-X0)/UNIT)]
    repair_keys = [key_at(x,z) for x,z in [(-16.2,-19.90),(-15.,-19.91),(-15.21,-19.24)]]
    repair = np.isin(flags.key,repair_keys) & (abs(X+15.6)<3.) & (abs(Z+19.6)<1.)
    surface.lay(repair.astype('f'),flags,[155,155,143],.74,14.,.026,.006)

    # The main promenade runs between the west arrival and the returns window.
    # Precast terrazzo panels finish on the grid of shop piers. A short band of
    # darker granite along the press ties the public walk to the island.
    promenade = inside(abs(Z+14.12)-1.36)
    panels = courses(X+27.,Z+15.48,3.,.907,.5)
    surface.lay(promenade,panels,[196,182,153],.55,15.,.019,.004)
    expansion = abs((X+27.)/6.-np.round((X+27.)/6.))*6.
    nickel = promenade*inside(expansion-.019)*.67
    surface.finish(nickel,[148,137,114],.42,.38)
    edge = rounded(X+.15,Z+17.28,4.91,1.78,.26)
    kerb(surface,edge-.17,along_return(X+.15,Z+17.28,4.91,1.78,.26),.34,.74,[123,139,126])

    # The public counter has one built-in threshold. Splayed pieces are cut from
    # the same radial setting-out point and meet the straight outside bed.
    x, z = X+11.90, Z+21.68
    outer = rounded(x,z,2.14,2.02,.74)
    opening = inside(outer)*inside(-Z-22.24)
    radius = np.hypot(x,Z+22.18)
    theta = np.arctan2(x,Z+22.18)
    spoke = theta/(np.pi/9.)+.5
    ring = radius/.70
    wedges = bed(spoke%1.,ring%1.,np.floor(spoke),np.floor(ring),np.maximum(radius,.20)*np.pi/9.,.70)
    surface.lay(opening,wedges,[197,172,139],.39,15.,.014,.003)
    rim_along = along_return(x,z,2.14,2.02,.74)
    rim = inside(abs(outer+.13)-.129)*inside(-Z-22.24)
    surface.lay(rim,courses(rim_along,outer+.26,.54,.26,0.),[117,143,126],.45,15.,.012,.0035)
    pin = opening*inside(abs(outer+.30)-.018)*.70
    surface.finish(pin,[169,152,114],.35,.46)
    # Granite and radial joints follow the actual rounded end of the dispatch wing.
    dx,dz = X+25.4,Z+19.30
    apron = np.hypot(dx,dz)-2.91
    segment = (np.arctan2(dx,np.maximum(dz,0.))+np.pi*.5)*2.91
    rim = inside(abs(apron)-.32)*inside(-dz)
    surface.lay(rim,courses(segment,apron+.32,.66,.64,0.),[136,145,131],.59,14.,.014,.005)
    straight = inside(abs(abs(dx)-2.91)-.32)*inside(dz)*inside(-dz-3.25)
    surface.lay(straight,courses(Z+22.55,abs(dx)-2.59,.65,.64,0.),[136,145,131],.59,14.,.014,.005)


def receiving(surface):
    rear = rounded(X-4.64,Z+20.70,9.44,1.84,.26)
    dock = rounded(X-11.77,Z+18.53,2.41,2.53,.20)
    edge = np.minimum(rear,dock)
    pavers = herringbone(X-9.35,Z+16.,.235)
    # Vitrified wheel paving takes a hot iron-brown firing amongst the cooler blocks.
    warm = ((pavers.key*47 % 97) < 11)
    colour = np.array([141.,143.,128.],dtype='f') + warm[...,None]*[15.,-5.,-6.]
    surface.lay(inside(edge),pavers,colour,.63,26.,.014,.005,interlock=True)
    rear_along = along_return(X-4.64,Z+20.70,9.44,1.84,.26)
    dock_along = along_return(X-11.77,Z+18.53,2.41,2.53,.20)
    kerb(surface,edge+.20,np.where(rear<dock,rear_along,dock_along),.40,.72,[148,149,135])
    # Cut the two lift-out lids into their own bed. The cover and the paving use one survey.
    for site in court_decals.SERVICES.values():
        cx,cz = site['cover']
        seal = rounded(X-cx,Z-cz,.775,.775,.06)
        cover_bed = courses(X-cx+.775,Z-cz+.775,1.55,1.55,0.)
        surface.lay(inside(seal),cover_bed,[162,159,139],.67,3.,.017,.004)
        surface.finish(inside(abs(seal)-.018)*.85,[95,94,80],.79)


def tram_platform(surface):
    # Public terrazzo bays follow the six-metre booking arches. The front half
    # consists of a separate granite kerb and a depressed, jointed drainage course.
    front = inside(abs(X-3.)-12.)*inside(abs(Z-3.29)-2.75)
    platform = courses(X+9.,Z-1.90,3.,1.26,0.)
    surface.lay(front,platform,[181,170,153],.53,23.,.022,.005)
    bay_joints = abs((X+9.)/6.-np.round((X+9.)/6.))*6.
    surface.finish(front*inside(bay_joints-.022)*.66,[124,120,103],.42,.37)
    kerb(surface,Z-5.88,X+9.,.34,.87,[115,139,129])
    trough = inside(abs(Z-6.25)-.205)
    surface.lay(trough,courses(X+9.,Z-6.045,.64,.41,0.),[137,139,127],.71,20.,.018,.007)
    kerb(surface,Z-6.72,X+9.,.54,1.20,[158,154,141])
    # Perimeter of the real waiting-room ironwork. The standard cast drains in
    # this course receive the silt trails from the front fall of the platform.
    for cx in [-5.86,12.85]:
        stain = np.exp(-((X-cx)/1.55)**2-((Z-6.21)/.31)**2)
        surface.finish(stain*np.clip(.30+.16*surface.mottle+.62*surface.joint,0.,.86),
                       [81,87,76],.38)


def use_and_weather(surface):
    joint = surface.joint
    mottle = surface.mottle
    # Shelter accumulates fines by the walls. Counter and door traffic interrupt
    # those deposits. Exposed lips remain lighter than the sheltered mortar.
    north = np.exp(-((Z+22.06)/.81)**2)*inside(abs(X)-15.52)
    south = np.exp(-((Z+11.33)/.63)**2)*inside(abs(X)-14.25)
    east = np.exp(-((X-13.72)/.57)**2)*inside(abs(Z+18.55)-2.88)
    near_press = np.exp(-(rounded(X+.15,Z+17.28,4.91,1.78,.26)/.46)**2)
    quiet = np.maximum.reduce([north,south,east,near_press])
    fines = quiet*np.clip(.22+.17*mottle+joint*.62,0.,.83)
    surface.finish(fines,[99,98,78],.80)
    # The path to the counter has a warm burnished centre. A darker tide of
    # settled stone dust collects outside the regular line of shoes.
    feet = curved_line([(-23.8,-13.85),(-17.4,-15.46),(-13.9,-17.52),(-12.,-19.58),(-11.88,-21.53)])
    traffic = np.exp(-(feet/.86)**2)*np.clip(.73+.25*mottle,0.,1.)
    surface.finish(traffic*.31,[209,193,164],.28)
    surface.rough -= .14*traffic*(1.-joint)
    verge = np.exp(-((feet-1.10)/.55)**2)*np.clip(.25+.25*mottle,0.,.85)
    surface.finish(verge*(.19+.35*joint),[129,120,96],.73)
    # Broad trolley wheel paths and the pivot at the shutter. The scuffs break
    # at the joints and drag across the actual loading pavers.
    wheel = curved_line([(-5.35,-15.18),(-.2,-14.88),(4.4,-14.82),(7.53,-15.55),(8.94,-18.12),(9.06,-21.22)])
    contact = np.exp(-((wheel-.40)/.102)**2)
    contact *= np.clip(.40+.30*mottle+.16*surface.grit,0.,.88)*(1.-joint*.80)
    surface.finish(contact*.61,[82,80,64],.43)
    pivot = np.hypot(X-7.48,Z+19.23)
    turn = np.clip((np.cos(np.arctan2(Z+19.23,X-7.48)-.32)-.43)*2.7,0.,1.)
    rubber = (np.exp(-((pivot-1.54)/.085)**2)+.45*np.exp(-((pivot-2.02)/.07)**2))*turn
    surface.finish(rubber*np.clip(.34+.28*mottle,0.,.68)*(1.-joint*.67),[83,80,62],.40)
    # Water from the flower barrow and the dock reaches the drain in the beds.
    runoff = np.maximum(np.exp(-((X+7.38)/2.12)**2-((Z+20.98)/.86)**2),east)
    damp = runoff*np.clip(.34+.13*mottle+.67*joint,0.,.87)
    surface.finish(damp,[100,107,86],.26)
    # Worn seat approaches and the sheltered line immediately behind the back legs.
    bench = np.exp(-((X-3.8)/1.84)**4-((Z-4.88)/.55)**2)
    surface.finish(bench*np.clip(.29+.19*mottle+.54*joint,0.,.74),[106,99,79],.76)
    for cx,cz,length,depth in [(-1.9,3.76,3.1,.56),(6.5,2.44,2.3,.71),(9.1,3.02,1.18,.36)]:
        foot = np.exp(-((X-cx)/length)**2-((Z-cz)/depth)**2)
        surface.finish(foot*np.clip(.21+.11*mottle,0.,.42),[200,183,158],.32)
    # Local failures stop at a bed edge. No repeated crack tile across the street.
    for pts in [[(-17.0,-17.18),(-16.79,-17.05),(-16.62,-17.06),(-16.24,-16.80)],
                [(-16.80,-17.05),(-16.73,-16.87),(-16.61,-16.72)],
                [(-5.82,-13.84),(-5.51,-13.72),(-5.27,-13.76),(-5.11,-13.62)],
                [(6.12,3.18),(6.40,3.31),(6.62,3.27),(6.84,3.43)]]:
        crack = np.exp(-(curved_line(pts)/.021)**2)
        surface.finish(crack*.58,[99,92,74],.77)
        surface.height -= crack*.0022
    court_decals.apply(surface.colour,surface.rough,surface.height,X0,Z0,UNIT)


def bake(art,out):
    surface = Paving(art)
    forecourt(surface)
    receiving(surface)
    tram_platform(surface)
    use_and_weather(surface)
    surface.write(out)
    bake_aggregate(art,out)


if __name__=='__main__':
    bake(*map(Path,sys.argv[1:]))
