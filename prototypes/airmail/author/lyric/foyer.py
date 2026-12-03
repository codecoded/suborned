"""The public arcade, box-office wicket and garden doors, behind real open bays."""
from math import cos, sin, pi
from frontage import BROW
from light_fittings import CIRCUIT, fitting
from roadkit.mesh import unit
from metalwork import board, cap, trim, rim
from stock import CLARET, RED, BRASS, NICKEL, IVORY, GLASS, WALNUT, JET, FEATURE, NAME, TICKETS, REVUE, JUPITER, GRILLE

def ring_light(p,x,y,z,r,near):
    n=28 if near else 12
    rows=[(r-.07,y+.13,BRASS),(r+.03,y+.13,BRASS),(r+.065,y+.075,IVORY),
          (r+.04,y-.028,IVORY),(r-.045,y-.037,BRASS),(r-.07,y+.13,BRASS)]
    for (a,h,slot),(b,k,_) in zip(rows,rows[1:]):
        for j in range(n):
            t=2*pi*j/n; v=2*pi*(j+1)/n
            def pt(rad,yy,ang):return (x+rad*cos(ang),yy,z+rad*sin(ang))
            points=[pt(a,h,t),pt(a,h,v),pt(b,k,v),pt(b,k,t)]
            normals=[unit(((h-k)*cos(angle),b-a,(h-k)*sin(angle))) for angle in (t,v,v,t)]
            if slot==IVORY:
                # A continuous rolled band of fluted opal between the ring's metal lips.
                st=[((1.018+.964*u)/2,(.018+.964*w)/2) for u,w in
                    [(j/n,.20),((j+1)/n,.20),((j+1)/n,.85),(j/n,.85)]]
                p.face(points,slot,st,normals[0],signal=CIRCUIT,normals=normals)
            else:
                p.face(points,slot,outward=normals[0],signal=2,normals=normals)

def west_ceiling(p):
    # The west end is the low end of the rising marquee. Both ceiling edges follow its section.
    profile=[(row[1],row[4]) for row in BROW[:6]]+[(3.75,5.37)]
    for (z,h),(z1,h1) in zip(profile,profile[1:]):
        face=[(-9.04,h+.016,z),(-9.04,h1+.016,z1),(-4.42,max(5.55,h1+.16),z1),(-4.42,max(5.55,h+.16),z)]
        p.face(face,IVORY,outward=(0,-1,0),signal=2)

def distant_counter(p):
    x,z=-5.33,-.12
    mould=rim(1.72,3.76,.72,2)
    trim(p,mould,[(0,.04,CLARET),(0,1.07,BRASS),(.12,1.14,WALNUT),(-.21,1.20,WALNUT)],x,z)
    cap(p,mould,0,1.16,WALNUT,x,z)
    trim(p,mould,[(-.18,3.19,BRASS),(.09,3.22,CLARET),(.09,3.52,BRASS),(0,3.57,BRASS)],x,z)
    for zz in (-1.30,1.30):
        p.box((x-.50,2.22,z+zz),(.073,2.06,.073),BRASS)
    board(p,(x-1.0,3.37,z),2.09,.27,'west',TICKETS,False)
    p.box((-4.54,2.9,-1.42),(.13,5.8,8.68),WALNUT,signal=2)
    p.box((-6.84,2.51,-5.75),(4.55,5.02,.25),WALNUT,signal=2)
    for zz in (-4.02,2.10):
        p.box((-4.67,1.43,zz),(.14,2.86,2.17),WALNUT,signal=2)
    board(p,(-7.9,2.,-5.52),1.34,1.92,'front',REVUE,False)
    board(p,(-4.77,4.98,-.5),3.18,.42,'west',FEATURE,False)
    west_ceiling(p)
    ring_light(p,-6.98,4.08,-3.17,1.27,False)

def millwork(p,near):
    if not near:
        distant_counter(p)
        return
    # The curved wicket stands in the light, forward of the darker auditorium doors.
    x,z=-5.33,-.12
    counter=rim(1.72,3.76,.72,6 if near else 3)
    rows=[(-.06,.038,JET),(.035,.105,BRASS),(.038,.18,CLARET),(.005,.97,RED),
          (.01,1.06,BRASS),(.14,1.09,NICKEL),(.16,1.14,BRASS),(.12,1.21,WALNUT),(-.5,1.21,WALNUT)]
    trim(p,counter,rows,x,z);cap(p,counter,0,1.20,WALNUT,x,z)
    for offset in [-1.30,1.30]:
        p.box((x-.50,2.24,z+offset),(.064,2.07,.064),BRASS,signal=2)
    canopy=rim(1.96,3.96,.78,7 if near else 3)
    trim(p,canopy,[(-.62,3.23,IVORY),(.015,3.19,BRASS),(.06,3.27,CLARET),
                   (.06,3.53,BRASS),(.01,3.60,BRASS)],x,z)
    cap(p,canopy,0,3.595,WALNUT,x,z)
    board(p,(x-.994,3.39,z),2.09,.27,'west',TICKETS,False)
    p.box((x-.11,1.36,z+.68),(.34,.30,.47),JET,signal=2)
    if near:
        p.box((x-.17,1.548,z+.68),(.24,.085,.38),NICKEL)
        p.box((x-.39,1.24,z+.03),(.28,.033,.18),IVORY,signal=2)
        for zz in (-.97,.98):
            p.turn(x-.02,z+zz,[(.10,1.21,BRASS),(.04,1.25,BRASS),(.04,1.68,BRASS),
                               (.16,1.76,IVORY),(0,1.81,IVORY)],10,2)
    # Recessed auditorium doors, velvet upholstered panels, wall lamps, bronze reveals and an overhead bill.
    p.box((-4.54,2.90,-1.42),(.13,5.80,8.68),WALNUT,signal=2)
    for zz in (-4.68,-3.39,1.50,2.76):
        p.box((-4.67,1.43,zz),(.14,2.86,1.18),BRASS,signal=2)
        p.box((-4.76,1.45,zz),(.06,2.66,1.03),WALNUT,signal=2)
        p.box((-4.804,1.92,zz),(.04,1.02,.78),GLASS,signal=8)
        if near:p.box((-4.87,1.12,zz),(.11,.055,.88),NICKEL)
    for zz in (-5.46,-2.52,1.00):
        p.box((-4.79,2.98,zz),(.23,.13,.41),BRASS,signal=2)
        fitting(p,"wall" if near else "wallFar",(-4.84,3.39,zz),.148,(-1,0))
    board(p,(-4.77,4.98,-.50),3.18,.42,'west',FEATURE,near)
    # Programme windows on the wall orthogonal to the street have jambs, recess and deep gilded case.
    p.box((-6.84,2.51,-5.75),(4.55,5.02,.25),WALNUT,signal=2)
    for xx,art in [(-7.9,REVUE),(-5.75,JUPITER)]:
        board(p,(xx,2.00,-5.52),1.34,1.92,'front',art,near)
    for zz,h in [(-3.17,4.08),(.80,4.50)]:
        ring_light(p,-6.98,h,zz,1.27,near)
        if near:ring_light(p,-6.98,h+.022,zz,.77,near)
    # A warm ceiling deep enough to read beyond the front. It caps the clerestory instead of the doorstep.
    west_ceiling(p)
    for zz in [-5.15,-1.16,2.82]:
        p.box((-6.93,5.49,zz),(4.94,.09,.095),BRASS,signal=2)

def street_windows(p,glass,near):
    # Two folded-back door leaves leave a continuous, level public opening 4.9 metres across on Apron Road.
    # The clerk works behind two curved corner lights, with an open service hatch between them.
    for (z,u) in [(-1.54,-.65),(.60,1.38)]:
        glass.face([(-6.06,1.22,z),(-6.06,1.22,u),(-6.06,3.16,u),(-6.06,3.16,z)],GLASS,outward=(-1,0,0))
    # Shallow arches follow the eave. A narrow clerestory catches light above each physically open bay.
    for zz,top in [(-5.56,4.03),(-2.65,4.48),(2.18,5.05),(3.16,5.15)]:
        p.box((-9.04,top/2,zz),(.125,top,.095),BRASS,signal=2)
    def pane(points,normal,reeded=False):
        glass.face(points,GLASS,outward=normal,signal=2 if reeded else 0)
    def bay(z0,z1,top0,top1,sill):
        x=-9.02
        pane([(x,sill,z0),(x,sill,z1),(x,top1,z1),(x,top0,z0)],(-1,0,0),sill>=3.2)
        p.box((x,sill,(z0+z1)/2),(.12,.072,z1-z0),BRASS,signal=2)
    bay(-5.54,-2.76,3.06,3.06,.42)
    bay(-5.54,-2.69,4.02,4.47,3.23)
    bay(-2.61,2.12,4.47,5.04,3.32)
    bay(2.20,3.18,5.06,5.16,.43)
    p.box((-9.06,3.24,-.03),(.18,.13,5.25),BRASS,signal=2)
    for zz in (-2.70,2.13):
        x=-8.38
        for yy in (.13,3.01):
            p.box((x,yy,zz),(1.22,.12,.09),BRASS,signal=2)
        for xx in (x-.57,x+.57):
            p.box((xx,1.57,zz),(.075,2.91,.09),BRASS,signal=2)
        pane([(x-.54,.21,zz),(x+.54,.21,zz),(x+.54,2.93,zz),(x-.54,2.93,zz)],(0,0,1))
        if near:p.box((x,1.08,zz+.05),(1.15,.055,.07),NICKEL)
    # End stone piers and a glazed return connect this entrance to the raised garden entrance.
    p.box((-8.90,2.30,-5.92),(.55,4.60,.69),IVORY)
    p.box((-9.03,.22,-4.15),(.30,.44,2.79),IVORY)
    end=[(-9.05,3.27),(-8.65,4.32),(-7.86,5.13),(-6.45,5.77),(-4.05,5.77)]
    for (x,z),(u,v) in zip(end,end[1:]):
        p.box((x,2.41,z),(.105,4.82,.105),BRASS,signal=2)
        pane([(x,.78,z),(u,.78,v),(u,4.81,v),(x,4.81,z)],(x+6.2,0,z-2.6))
    for x in [-3.97,-1.72,.55,2.8,5.08,7.32,8.95]:
        p.box((x,2.81,5.76),(.105,4.19,.15),BRASS,signal=2)
    for x,u in [(-4.0,-1.74),(-1.67,.53),(.60,2.77),(5.12,7.29),(7.36,8.94)]:
        pane([(x,.79,5.76),(u,.79,5.76),(u,4.86,5.76),(x,4.86,5.76)],(0,0,1))
        p.box(((x+u)/2,3.37,5.77),(u-x,.077,.13),BRASS)
    p.box((1.43,2.78,2.99),(13.05,4.22,.14),WALNUT,signal=2)
    p.box((1.34,5.32,4.63),(15.4,.12,3.71),IVORY,signal=2)
    for x in [-2.55,1.60,5.95]:
        board(p,(x,2.57,3.095),1.55,2.27,'front',REVUE if x<1 else JUPITER,near)
        if near: ring_light(p,x,4.64,4.57,.76,True)
    board(p,(3.96,4.13,3.14),3.10,.51,'front',NAME,near)
    for x in (3.28,4.62):
        p.box((x,2.03,3.17),(1.25,2.60,.17),WALNUT,signal=2)
        p.box((x,2.37,3.29),(.87,1.36,.055),GLASS,signal=8)
        p.box((x,1.62,3.35),(1.09,.045,.09),BRASS)
