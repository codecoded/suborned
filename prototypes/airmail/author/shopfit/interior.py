"""Pavilion-specific arrangement of the shared city shop fittings."""
from geometry import disk, plate
from fixtures import module, ticket_press, counter_bell

def clerk_room(p,low):
    # Each bay borrows the tools of the original Pier Head booking-room paintings.
    # The pictures used here are actual paper hung on the wall, or printed on the counter.
    p.box((0,1.46,-2.008),(8.72,2.91,.115),"soffit")
    p.box((0,.57,-1.934),(8.64,1.10,.051),"walnut")
    p.box((0,1.126,-1.925),(8.66,.034,.062),"brass")
    p.box((0,.017,-1.06),(8.72,.032,1.84),"linen")
    for x in ([] if low else [-3.5,-1.23,1.23,3.57]):
        p.box((x,2.01,-1.933),(.033,1.69,.040),"stone")
    p.add(module("Pigeonholes",low),(-2.46,1.34,-1.935))
    p.add(module("FareFrame",low),(-.62,1.54,-1.934),(.91,.94,1.))
    disk(p,.54,2.20,-1.910,.245,"clock",1,12 if low else 28)
    p.add(module("RouteFrame",low),(2.78,1.62,-1.940),(1.03,1.055,1.))
    plate(p,-3.90,1.94,-1.940,.54,.85,"poster1")
    p.add(module("IndexShelf",low),(1.72,1.412,-1.91))
    for x in (-2.46,0.,2.46):
        p.add(module("ShelfLamp",low),(x,2.47,-1.90))
    if low:
        p.box((-2.47,1.24,.015),(.36,.38,.27),"enamel")
        plate(p,-2.47,1.353,.134,.22,.069,"dial")
        for i in range(4):
            x=-2.46+(i-1.5)*.485
            plate(p,x,1.209,-1.619,.46,.194,"walnut")
            plate(p,x,1.263,-1.616,.147,.069,"escutcheon")
    else:
        ticket_press(p,-2.47,.015)
        p.add(module("StockDrawers",low),(-2.46,1.112,-1.890))
        counter_bell(p,2.64,.045)
    for x in [-3.36,-.64,2.05]:
        if low:
            p.face([(x+dx,1.0565,-.016+dz) for dx,dz in
                    [(-.37,-.1645),(-.37,.1645),(.37,.1645),(.37,-.1645)]],"oxblood",outward=(0,1,0))
        else:
            # A quilted leather writing pad and rolled nickel lip sit flush in the desk.
            p.box((x,1.052,-.016),(.74,.009,.329),"oxblood")
            p.box((x,1.060,.15),(.73,.008,.012),"brass")
    if not low:
        for x,z,angle,colour in [(-.49,-.052,.12,"oxblood"),(2.11,.016,-.16,"enamel")]:
            p.box((x,1.059,z),(.39,.022,.26),colour,angle)
            p.box((x,1.083,z),(.37,.033,.245),"paper",angle)
            p.box((x,1.105,z),(.39,.012,.26),colour,angle)
        for x,z in ((.13,.022),(.21,.017),(.24,.062)):
            p.face([(x,1.054,z),(x+.064,1.054,z+.005),(x+.061,1.054,z+.040),(x-.003,1.054,z+.035)],
                   "ticketslip",[(0,0),(1,0),(1,1),(0,1)],outward=(0,1,0))
