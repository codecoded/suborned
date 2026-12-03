"""The four elevations of the Lyric. Exterior panels, deep window bays and a working stage frontage."""
from math import cos, hypot, sin, tau
from stage_door import SOCKET_DEPTH, SOCKETS, fit_stage_door, stage_canopy
from frontage import PLAN
from palace_forms import Elevation, band, bar, course, top
from light_fittings import fitting
from palace_stock import (GOLD,STONE,RUBY,TAR,BRONZE,OPAL,PLASTER,TIMBER,MUSE,MATINEE,LAST_TRAIN,
                          STAGE,REHEARSAL,DELIVERIES,SHUTTER,PLAYBILL)

def studio_bounds():
    lx,lz,lw,ld=PLAN['parcel']
    x,z,w,d=PLAN['studios']
    return x+w/2-(lx+lw/2),z+d/2-(lz+ld/2),w,d

def northlight(p,glass,x,z,width,near):
    # The curb surrounds a silvered light well. The glass slopes up to a flashed ridge.
    half=width/2;front=z-1.16;rear=z+1.02
    for zz in (front,rear):p.box((x,18.96,zz),(width+.22,.35,.16),STONE)
    for xx in (x-half,x+half):p.box((xx,18.96,z-.07),(.15,.35,2.22),STONE)
    def slope(xx):return [(xx,19.09,front-.035),(xx,19.81,rear+.035)]
    left,right=slope(x-half),slope(x+half)
    glass.face([left[0],right[0],right[1],left[1]],0,outward=(0,1,-.33),signal=5)
    p.face([left[1],right[1],(x+half,19.05,rear),(x-half,19.05,rear)],BRONZE,outward=(0,0,1))
    for sign,ends in ((-1,left),(1,right)):
        p.face([ends[0],ends[1],(ends[1][0],19.07,rear)],GOLD,outward=(sign,0,0))
    # A satin reflector and dark louvres are visible below the lens at street and train angles.
    p.face([(x-half+.09,18.90,front+.06),(x+half-.09,18.90,front+.06),
            (x+half-.09,19.04,rear-.05),(x-half+.09,19.04,rear-.05)],OPAL,outward=(0,1,0))
    if near:
        for i in range(4):
            zz=front+.34+i*.46
            p.face([(x-half+.12,18.99,zz),(x+half-.12,18.99,zz),
                    (x+half-.12,19.075,zz+.15),(x-half+.12,19.075,zz+.15)],BRONZE,outward=(0,1,-.5))
    def strip(a,b,w,h):
        if near:bar(p,a,b,w,h,GOLD)
        else:
            dx=b[0]-a[0];dz=b[2]-a[2];l=hypot(dx,dz);u,v=dz*w/(2*l),-dx*w/(2*l)
            p.face([(q[0]+k*u,q[1]+.02,q[2]+k*v) for q,k in ((a,-1),(a,1),(b,1),(b,-1))],
                   GOLD,outward=(0,1,0))
    for i in range(5 if near else 4):
        a,b=slope(x-half+i*width/(4 if near else 3));strip(a,b,.105,.095)
    strip(left[0],right[0],.16,.09);strip(left[1],right[1],.17,.10)

def wing_roof(p,glass,near):
    x,z,w,d=studio_bounds();segments=4 if near else 2
    def row(inset,y):return course((w-2*inset,d-2*inset,max(.30,1.36-inset)),(x,z),y,segments)
    # A slight fall to the scuppers, a fully flashed parapet and stone coping on four sides.
    outside=row(-.05,18.63); lip=row(-.07,19.02); cap=row(.19,19.10); ins=row(.26,18.79)
    band(p,outside,lip,STONE);band(p,lip,cap,GOLD);band(p,cap,ins,BRONZE);top(p,ins,TAR,10)
    if near:
        for u in range(-7,9,2):
            bar(p,(x+u,18.806,z-d/2+.73),(x+u,18.806,z+d/2-.73),.035,.025,BRONZE)
    # Keep the two northlights and the extract hood below the train's swept corridor.
    northlight(p,glass,x-3.91,z-4.48,5.74,near)
    northlight(p,glass,x+3.07,z-4.48,4.87,near)
    vent=Elevation(x+3.14,z+5.18,0,1)
    vent.box(p,0,19.04,0,2.70,.49,1.36,STONE)
    vent.face(p,0,19.07,2.40,.31,.697,SHUTTER,0,True)
    vent.box(p,0,19.335,0,2.85,.13,1.50,GOLD)
    for yy,finish in [(4.53,RUBY),(15.87,RUBY),(18.18,BRONZE)]:
        a=row(-.012,yy);b=row(-.017,yy+(.20 if finish==RUBY else .088))
        band(p,a,b,finish)

def furnished_window(p,face,u,y,w,h,kind,near):
    # All furniture is inside the gallery. Inactive bays show a lit plaster reveal or a closed blind.
    face.face(p,u,y,w-.05,h-.035,-1.51,PLASTER,8 if kind in (1,2) else 1)
    if kind==0:
        face.face(p,u,y+.17,w*.90,h*.75,-1.06,TIMBER)
        if near:
            for dy in [-.38,-.08,.22,.52]:
                lip=[face.at(u-w*.43,y+dy,-1.045),face.at(u+w*.43,y+dy,-1.045),
                     face.at(u+w*.43,y+dy-.075,-.94),face.at(u-w*.43,y+dy-.075,-.94)]
                p.face(lip,BRONZE,outward=(face.nx,.9,face.nz))
    elif kind==1:
        face.box(p,u,y-h*.29,-.84,w*.60,.16,.42,TIMBER)
        face.box(p,u-w*.19,y-h*.14,-.88,.34,.38,.26,RUBY)
        face.box(p,u+w*.20,y-h*.09,-.90,.40,.51,.27,PLASTER)
    elif kind==2:
        face.box(p,u,y+h*.37,-.54,w*.45,.095,.30,BRONZE)
        face.box(p,u,y+h*.34,-.54,w*.42,.051,.25,OPAL,2)
    elif near:
        face.box(p,u,y-.11,-1.06,w*.61,.69,.08,GOLD)
        face.box(p,u,y-.10,-.995,w*.56,.58,.055,PLASTER,1)

def rehearsal_bay(p,face,u,y,w,h,kind,near,variant):
    floor=y-h/2
    if kind==0:
        furnished_window(p,face,u,y,w,h,kind,near)
        return
    face.face(p,u,y,w-.05,h-.035,-1.51,PLASTER,8)
    if not near:
        if kind==1:
            face.face(p,u,floor+.7,w*.75,1.40,-.87,TIMBER)
            face.face(p,u,floor+.91,w*.72,.09,-.67,OPAL)
        elif kind==2:
            face.face(p,u,y+h*.34,w*.46,.08,-.61,OPAL,2)
            face.face(p,u,floor+1.14,.62,.44,-.61,OPAL)
        else:
            face.face(p,u+w*.18,y+.09,w*.40,h*.66,-1.48,MATINEE if variant%2 else LAST_TRAIN,4,True)
        return
    if kind==1:
        # Upright rehearsal piano. The keyboard, keybed and recessed pedals read at street zoom.
        face.box(p,u,floor+.71,-1.08,w*.75,1.40,.40,TIMBER)
        face.box(p,u,floor+.82,-.83,w*.78,.17,.34,BRONZE)
        face.box(p,u,floor+.922,-.79,w*.71,.042,.25,OPAL)
        for i in (-4,-3,-1,0,1,3,4):
            face.face(p,u+i*w*.062,floor+.941,.048,.067,-.670,BRONZE)
        for side in (-1,1):
            face.face(p,u+side*w*.34,floor+.32,.092,.62,-.74,TIMBER)
        face.face(p,u,floor+.15,.28,.07,-.87,GOLD)
    elif kind==2:
        # Music stand feet and the tilted open folio sit in front of the brass practice barre.
        face.box(p,u,y+h*.34,-.73,w*.46,.08,.25,OPAL,2)
        face.box(p,u,floor+1.01,-1.20,w*.94,.065,.095,GOLD)
        face.box(p,u,floor+.53,-.64,.055,1.06,.063,BRONZE)
        face.face(p,u,floor+.08,.52,.105,-.60,BRONZE)
        for side in (-1,1):
            centre=u+side*.162
            page=[face.at(centre-.156,floor+.94,-.52),face.at(centre+.156,floor+.94,-.52),
                  face.at(centre+.156,floor+1.35,-.70),face.at(centre-.156,floor+1.35,-.70)]
            p.face(page,OPAL,outward=(face.nx,.4,face.nz))
    else:
        face.face(p,u+w*.18,y+.09,w*.40,h*.66,-1.48,MATINEE if variant%2 else LAST_TRAIN,4,True)
        if variant%2:
            # Wardrobe display on a dress form, with the hem and waist legible through the sash.
            x,_,z=face.at(u-w*.24,floor,-.76)
            p.turn(x,z,[(.25,floor+.02,BRONZE),(.07,floor+.08,BRONZE),(.045,floor+.47,BRONZE),
                        (.29,floor+.48,RUBY),(.13,floor+1.05,RUBY),(.20,floor+1.36,TIMBER),
                        (.065,floor+1.48,BRONZE)],5)

def upright(p,face,u,y,v,w,h,d,slot,interior=True,signal=0):
    """Sash heads and feet are embedded in continuous sills. The structural back closes against the wall."""
    if face.distant and interior:
        face.face(p,u,y,w,h,v+d/2,slot,signal)
        return
    face.face(p,u,y,w,h,v+d/2,slot,signal)
    for sign in (-1,1):
        edge=u+sign*w/2
        p.face([face.at(edge,y-h/2,v-d/2),face.at(edge,y-h/2,v+d/2),
                face.at(edge,y+h/2,v+d/2),face.at(edge,y+h/2,v-d/2)],slot,
               outward=(sign*face.ux,0,sign*face.uz),signal=signal)
    if interior:
        p.face([face.at(u-w/2,y-h/2,v-d/2),face.at(u+w/2,y-h/2,v-d/2),
                face.at(u+w/2,y+h/2,v-d/2),face.at(u-w/2,y+h/2,v-d/2)],slot,
               outward=(-face.nx,0,-face.nz),signal=signal)

def windows(p,glass,face,width,near,side):
    bays=6; span=width-3.03; pane=span/bays
    for level,(y,h) in enumerate(PLAN['studioBays']):
        base=y-h/2
        if level==0 and side in (2,3):continue  # loading bays and the shared wall with the auditorium
        face.box(p,0,base-.005,-.055,span+.22,.14,.27,BRONZE)
        face.box(p,0,base+h+.018,-.06,span+.22,.12,.28,GOLD)
        # One continuous cross-sash passes behind the intervening uprights.
        sy=y+h*.22
        face.face(p,0,sy,span,.061,-.125,BRONZE)
        if near:
            for dy in (-.0305,.0305):
                p.face([face.at(a*span/2,sy+dy,b) for a,b in
                        [(-1,-.235),(1,-.235),(1,-.125),(-1,-.125)]],BRONZE,outward=(0,dy,0))
        else:
            # The finish samples in world metres. One sheet behind the sashes
            # has the same reflections and frees geometry for the occupied bays.
            face.face(glass,0,y,span-.10,h-.075,-.14,0,3)
        for i in range(bays):
            u=(i+.5)*pane-span/2;tag=(i+2*level+side)%4
            if near:face.face(glass,u,y,pane-.10,h-.075,-.14,0,3)
            # The outside sash bears on the glass pocket; the street sees its face and returns.
            if near:upright(p,face,u-pane/2,y,-.17,.10,h+.04,.24,GOLD,interior=False)
            else:face.face(p,u-pane/2,y,.10,h+.04,-.05,GOLD)
            # 1.7m of real bay depth gives the sash, objects and curtains three parallax planes.
            if near:
                # This return ends behind the continuous plaster back wall.
                upright(p,face,u-pane/2,y,-.89,.12,h,1.39,PLASTER,interior=False,signal=1)
            elif i in (2,4):
                face.face(p,u-pane/2,y,.12,h,-.195,PLASTER,1)
            rehearsal_bay(p,face,u,y,pane,h,tag,near,level+side)
        if near:upright(p,face,span/2,y,-.17,.10,h+.04,.24,GOLD,interior=False)
        else:face.face(p,span/2,y,.10,h+.04,-.05,GOLD)

def panel_pier(p,face,u,high,near,entrance=False):
    # An architectural upright with cast relief set below a cornice; moulded edge returns cast shadows.
    if entrance:
        face.box(p,u,(high+3.12)/2,.11,3.32,high-3.12,.48,STONE)
        for side in (-1,1):
            face.box(p,u+side*1.37,1.56,.11,.58,3.12,.48,STONE)
            face.box(p,u+side*1.19,1.55,.42,.16,3.10,.50,STONE)
    else:
        face.box(p,u,high/2,.11,3.32,high,.48,STONE)
    for side in (-1,1):
        face.box(p,u+side*1.55,high/2,.38,.14,high-.25,.19,GOLD)
        if near:face.box(p,u+side*1.37,high/2,.32,.085,high-.44,.12,STONE)
    mid=high*.666
    face.box(p,u,mid,.36,2.68,high*.48,.18,BRONZE)
    face.face(p,u,mid,2.53,high*.465,.474,MUSE,4,True)
    for y in (mid-high*.245,mid+high*.245):
        face.box(p,u,y,.43,2.87,.20,.35,GOLD)
    face.box(p,u,high-.16,.16,3.50,.41,.72,STONE)

def dock_canopy(p,back):
    # Folded champagne sheets underside, claret fascia above. Both use the original six faces.
    left,right=-3.825,5.385
    inner,outer=-.135,1.255
    bottom,top=3.58,3.94
    uv=[(0.,0.),(right-left,0.),(right-left,outer-inner),(0.,outer-inner)]
    perimeter=[(left,inner),(right,inner),(right,outer),(left,outer)]
    lower=[back.at(u,bottom,v) for u,v in perimeter]
    upper=[back.at(u,top,v) for u,v in perimeter]
    p.face(lower,OPAL,uv,(0,-1,0),16)
    p.face(upper,RUBY,outward=(0,1,0))
    edges=[(-back.nx,0,-back.nz),(back.ux,0,back.uz),
           (back.nx,0,back.nz),(-back.ux,0,-back.uz)]
    for i,normal in enumerate(edges):
        k=(i+1)%4
        p.face([lower[i],lower[k],upper[k],upper[i]],RUBY,outward=normal)

def stage_front(p,glass,back,corner,near,half_width):
    panel_pier(p,corner,0,18.15,near,entrance=True)
    fit_stage_door(p,glass,corner,near)
    corner.board(p,0,3.57,.59,2.18,.39,STAGE,near)
    stage_canopy(p,corner,near)
    # Paste the bill between the stone stiles on the canted pier, below the muse's sill.
    corner.face(p,0,5.92,2.56,2.94,.362,PLAYBILL,fitted=True)
    for u in SOCKETS:
        bx,_,bz=corner.at(u,3.82,SOCKET_DEPTH)
        fitting(p,"stage" if near else "dot",(bx,3.822 if near else 3.837,bz),.164)
    for side in (-1,1):
        corner.sconce(p,side*1.38,2.76,.46,near)
    # The street crew can see the recess and the half-open delivery shutter.
    for a,b in [(-half_width+.65,-3.39),(.37,1.08),(4.98,half_width-.70)]:
        back.box(p,(a+b)/2,1.99,-.11,b-a,3.97,.46,STONE)
    for i,u in enumerate((-1.50,3.05)):
        back.box(p,u,1.75,-1.16,4.12,3.43,.20,BRONZE)
        h=1.56 if i==0 else 2.91
        back.face(p,u,3.34-h/2,3.54,h,-.63,SHUTTER,0,True)
        for sign in (-1,1):back.box(p,u+sign*1.87,1.65,-.57,.23,3.35,1.35,STONE)
        if i==0:
            back.box(p,u,1.16,-.90,1.56,.08,.73,BRONZE)
            for j in (-1,0,1): back.box(p,u+j*.40,.64,-.97,.30,1.00,.26,RUBY if j==0 else TIMBER)
    dock_canopy(p,back)
    back.box(p,.78,3.95,.56,9.33,.065,1.48,GOLD)
    back.board(p,-4.46,2.54,.10,1.76,.43,DELIVERIES,near)
    back.board(p,6.50,1.68,.16,1.12,1.49,MATINEE,near)
    back.sconce(p,.73,2.91,.12,near)
    back.sconce(p,6.50,2.90,.10,near)

def studios(p,glass,near):
    x,z,w,d=studio_bounds()
    west=Elevation(x-w/2,z,-1,0);east=Elevation(x+w/2,z,1,0)
    back=Elevation(x,z-d/2,0,-1);south=Elevation(x,z+d/2,0,1)
    for i,(side,width) in enumerate(((west,d),(east,d),(back,w),(south,w))):
        side.distant=not near
        windows(p,glass,side,width,near,i)
        # Corner posts carry the upper floors and close the return between adjacent strips.
        for sign in (-1,1):
            upright(p,side,sign*(width/2-1.20),9.12,-.09,.62,18.24,.46,STONE,interior=False)
            if near:side.box(p,sign*(width/2-1.20),9.12,.16,.10,17.88,.095,GOLD)
    for y,h in PLAN['studioBays']:
        low=course((w-.18,d-.18,1.31),(x,z),y-h/2,3 if near else 2)
        high=course((w-.18,d-.18,1.31),(x,z),y+h/2,3 if near else 2)
        for k,a in enumerate(low):
            n=(k+1)%len(low)
            if hypot(a[0]-low[n][0],a[2]-low[n][2])>1.7:continue
            glass.face([a,low[n],high[n],high[k]],0,outward=(a[0]-x,0,a[2]-z),signal=3)
    panel_pier(p,west,6.55,17.97,near)
    west.board(p,5.93,2.22,.37,1.25,1.87,LAST_TRAIN,near)
    west.box(p,-6.42,2.07,.02,3.29,4.14,.29,STONE)
    west.board(p,-5.87,2.12,.17,1.30,1.88,MATINEE,near)
    west.sconce(p,-7.23,2.99,.16,near)
    east.box(p,2.7,2.08,.04,2.63,4.16,.32,STONE)
    east.board(p,2.7,2.16,.25,1.38,1.94,LAST_TRAIN,near)
    east.sconce(p,2.70,3.67,.24,near)
    east.board(p,-4.71,4.60,.03,2.35,.42,REHEARSAL,near)
    east.box(p,7.22,2.0,.04,2.24,4.0,.32,STONE)
    east.board(p,7.22,2.12,.25,1.22,1.77,MATINEE,near)
    corner=Elevation(x-w/2+.34,z-d/2+.34,-2**-.5,-2**-.5)
    corner.distant=not near
    stage_front(p,glass,back,corner,near,w/2)
    wing_roof(p,glass,near)

def promenade(p,glass,near):
    # The first-floor salon wraps the public foyer. Its recessed seats, back wall and crown lights are real solids.
    centre=(2.60,-1.48);w,d=14.58,8.83;r=1.69
    base=course((w,d,r),centre,7.61,5 if near else 3,divisions=(5,3))
    head=course((w,d,r),centre,9.44,5 if near else 3,divisions=(5,3))
    band(glass,base,head,0,3)
    def cornice(w,d,y,r):return course((w,d,r),centre,y,5 if near else 2)
    mould=[(14.96,9.19,9.60,1.73,BRONZE),(15.03,9.26,9.74,1.78,STONE),
           (14.70,9.06,9.92,1.67,RUBY),(14.68,9.04,10.045,1.66,STONE),
           (14.80,9.14,11.06,1.72,GOLD),(15.14,9.46,11.25,1.89,STONE),
           (15.12,9.45,11.38,1.88,GOLD)]
    for a,b in zip(mould,mould[1:]):
        band(p,cornice(*a[:4]),cornice(*b[:4]),a[4],7 if a[4]==STONE else 0)
    for j,(a,b) in enumerate(zip(base,head)):
        bar(p,a,b,.083,.095,GOLD)
        if j%2:continue
        k=(j+1)%len(base);f=base[k]
        mx,mz=(a[0]+f[0])/2,(a[2]+f[2])/2
        dx,dz=mx-centre[0],mz-centre[1];l=hypot(dx,dz)
        face=Elevation(mx,mz,dx/l,dz/l)
        face.distant=not near
        length=hypot(a[0]-f[0],a[2]-f[2])
        if length>1.0:
            furnished_window(p,face,0,8.52,length,1.72,1 if j%4 else 2,near)
            face.box(p,0,7.93,-.68,length*.71,.43,.46,RUBY)
            face.box(p,0,8.11,-.94,length*.73,.43,.19,RUBY)
    # Cast opal pendants and their brass stems are visible through the curve from the promenade.
    for bx,bz in [(-2.71,1.68),(1.80,2.03),(5.92,2.03),(-3.65,-1.63)]:
        bar(p,(bx,8.77,bz),(bx,9.50,bz),.045,.045,BRONZE)
        fitting(p,"apron" if near else "dot",(bx,8.83,bz),.26)
        p.face([(bx+.24*cos(i*tau/10),8.834,bz+.24*sin(i*tau/10)) for i in range(10)],BRONZE,outward=(0,1,0))
    garden=Elevation(8.99,4.64,1,0)
    garden.board(p,.12,2.40,.17,1.37,1.98,LAST_TRAIN,near)
    garden.sconce(p,.12,3.78,.18,near)
    east=Elevation(9.15,-2.3,1,0)
    east.box(p,.0,2.73,.02,4.75,5.43,.42,STONE)
    east.board(p,-.82,2.24,.31,1.20,1.79,MATINEE,near)
    east.board(p,.77,2.24,.31,1.20,1.79,LAST_TRAIN,near)
    east.box(p,0,3.65,.47,3.68,.12,.61,GOLD)
    for u in (-1.45,1.43):east.box(p,u,3.56,.53,.35,.095,.22,OPAL,2)
