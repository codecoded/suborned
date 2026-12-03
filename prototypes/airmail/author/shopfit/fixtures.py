"""Reusable public-office fittings. Units are metres, Y is up, the public face looks along +Z."""
from functools import lru_cache
from geometry import FinishMesh, casing, frame, plate


def pigeonholes(p, x, y, z, low):
    """Open-front walnut compartments. Packages sit inside the dividers."""
    cols, rows, width, height, depth = 5, 3, 2.06, 1.02, .31
    p.box((x,y,z-depth*.49),(width,height,.04),"shadow")
    for row in range(rows+1):
        sy=y-height/2+row*height/rows
        if low:
            plate(p,x,sy,z+depth*.5,width+.06,.047,"walnut")
            for dy in (-.0235,.0235):
                p.face([(x+dx,sy+dy,z+dz) for dx,dz in
                        [(-width/2,-depth/2),(-width/2,depth/2),(width/2,depth/2),(width/2,-depth/2)]],
                       "walnut",outward=(0,dy,0))
        else:
            p.box((x,sy,z),(width+.06,.047,depth),"walnut")
    for col in range(cols+1):
        xx=x-width/2+col*width/cols
        if low and 0<col<cols:
            plate(p,xx,y,z+depth*.5,.038,height,"walnut")
        else:
            p.box((xx,y,z),(.038,height,depth),"walnut")
    for row in range(rows):
        shelf_y=y-height/2+row*height/rows
        plate(p,x,shelf_y,z+depth*.5+.002,width-.018,.041,"labels")
    parcels = [(0,0),(1,0),(1,2),(2,1),(3,0),(3,2),(4,1)]
    for col,row in parcels:
        mid=x-width/2+(col+.5)*width/cols
        shelf=y-height/2+row*height/rows+.0235
        thick=.038*(1+(col+row)%3)
        if low:
            front=z+.008*(col-row)+.11
            plate(p,mid,shelf+thick/2,front,.27,thick,"paper")
            p.face([(mid+dx,shelf+thick+.016,front+dz) for dx,dz in
                    [(-.14,0.),(.14,0.),(.14,-.22),(-.14,-.22)]],
                   "oxblood" if row==1 else "linen",outward=(0,1,0))
        else:
            p.box((mid,shelf+thick/2,z+.008*(col-row)),(.27,thick,.22),"paper",.032*(col-row))
            p.box((mid,shelf+thick+.008,z+.010),(.28,.016,.232),"oxblood" if row==1 else "linen")
            # Paper bands run over the broad cutting edge of each ticket stock.
            p.box((mid+.048,shelf+thick+.019,z+.009),(.045,.007,.235),"paper")


def ticket_press(p, x, z):
    # The platen is open beneath the cantilevered head; the lever stands off to the right.
    casing(p,x,z,.42,.33,.05,[(1.048,0,"enamel"),(1.082,0,"nickel"),(1.099,-.02,"enamel")],1)
    p.box((x,1.233,z-.095),(.31,.29,.12),"enamel")
    p.box((x,1.36,z-.015),(.34,.105,.26),"enamel")
    plate(p,x,1.353,z+.118,.22,.069,"dial")
    p.box((x,1.128,z+.052),(.28,.035,.18),"brass")
    p.box((x+.19,1.315,z-.071),(.024,.32,.034),"nickel")
    p.box((x+.195,1.482,z-.071),(.13,.048,.053),"oxblood")


def stock_drawers(p,x,y,z,low):
    # Below the pigeonholes, each pull casts its own shadow over a recessed drawer.
    for i in range(4):
        xx=x+(i-1.5)*.485
        p.box((xx,y+.097,z+.135),(.46,.194,.27),"walnut")
        if not low: p.box((xx,y+.090,z+.285),(.137,.029,.028),"brass")
        plate(p,xx,y+.151,z+.272,.147,.069,"escutcheon")


def counter_bell(p,x,z):
    p.turn(x,z,[(.113,1.048,"seal"),(.118,1.069,"brass"),(.105,1.084,"nickel"),
        (.095,1.132,"nickel"),(.062,1.161,"nickel"),(.023,1.169,"brass"),
        (.016,1.197,"brass"),(.033,1.204,"brass"),(0.,1.214,"brass")],8)


def counter(p,width,depth,low):
    courses=[(.014,-.05,'seal'),(.09,-.04,'nickel'),(.119,0.,'enamel'),(.20,0.,'walnut'),
             (.961,0.,'nickel'),(.979,.022,'nickel'),(1.023,.022,'brass'),(1.048,.002,'walnut')]
    casing(p,0,0,width,depth,.13,[courses[i] for i in (0,3,4,7)] if low else courses,2 if low else 4)


def outbound(p,low):
    # Broad shelves take travel cases. Unlike the pigeonholes, there is just one mullion.
    p.box((0,.62,.018),(2.04,1.24,.036),"enamel")
    for x in (-1.02,0,1.02): p.box((x,.62,.17),(.044,1.24,.34),"walnut")
    for y in (.018,.61,1.21): p.box((0,y,.17),(2.09,.038,.34),"walnut")
    for x,y,mat in [(-.54,.038,"oxblood"),(.56,.038,"linen"),(.43,.63,"shadow")]:
        casing(p,x,.17,.66,.24,.047,[(y,0,mat),(y+.013,0,mat),(y+.301,0,"brass"),(y+.316,-.012,mat)],1 if low else 2)
        for dx in (-.19,.19):
            if low: plate(p,x+dx,y+.149,.3,.021,.285,"brass")
            else: p.box((x+dx,y+.149,.294),(.021,.285,.012),"brass")
        plate(p,x,y+.205,.296,.14,.064,"escutcheon")


def shelf_light(p):
    p.box((0,.04,.13),(1.67,.076,.23),"walnut")
    p.box((0,-.005,.14),(1.43,.025,.085),"opal")


def index_shelf(p,low):
    p.box((0,.028,.14),(.77,.055,.28),"walnut")
    for i,mat in enumerate(("oxblood","linen","walnut","enamel","paper")):
        height=.28+.038*((i+1)%3)
        x=-.27+i*.13
        p.box((x,.058+height/2,.14),(.096,height,.22),mat)
        if not low: p.box((x,.15,.255),(.061,.026,.009),"paper")


def writing_lamp(p,low):
    if low:
        p.box((0,.17,0),(.035,.34,.035),"brass")
        p.box((0,.34,0),(.36,.091,.16),"enamel")
        return
    p.turn(0,0,[(.108,0.,'nickel'),(.11,.024,'brass'),(.071,.051,'brass'),
                (.026,.065,'brass'),(.026,.322,'brass'),(.055,.341,'brass')],8)
    casing(p,0,0,.38,.19,.082,[(.325,-.015,'opal'),(.339,0.,'brass'),(.364,0.,'enamel'),
                               (.404,-.022,'enamel'),(.417,-.047,'brass')],2)


MODULES=("Pigeonholes","StockDrawers","CaseShelves","IndexShelf","Counter","DeskLamp","ShelfLamp","RouteFrame","FareFrame")


@lru_cache(maxsize=None)
def module(name,low=False):
    p=FinishMesh(name)
    if name=="Pigeonholes": pigeonholes(p,0,.51,.155,low)
    elif name=="StockDrawers": stock_drawers(p,0,0,0,low)
    elif name=="CaseShelves": outbound(p,low)
    elif name=="IndexShelf": index_shelf(p,low)
    elif name=="Counter": counter(p,2.03,.55,low)
    elif name=="DeskLamp": writing_lamp(p,low)
    elif name=="ShelfLamp": shelf_light(p)
    elif name in ("RouteFrame","FareFrame"):
        frame(p,0,.445,.033,1.16,.89,"map" if name=="RouteFrame" else "fare",border=.033)
    else: raise KeyError(name)
    return p
