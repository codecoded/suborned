"""Streamline exterior of the Fountain Quay booking office, measured in metres."""
import math

from geometry import barrel, casing, disk, frame, plate, unit


def canopy(p, low):
    # Glass lettering sits in a rolled opal edge. Both red courses step back over it.
    lip = [(2.970,-.10,"soffit"), (3.005,-.035,"brass"), (3.046,.012,"nickel"),
           (3.078,0,"opal_fascia"), (3.342,0,"brass"), (3.376,-.014,"claret"),
           (3.502,-.11,"nickel"), (3.517,-.14,"claret")]
    casing(p,0,0,9.24,4.22,.85,[lip[i] for i in (0,3,4,5,7)] if low else lip,2 if low else 5)
    for side in (-1,1):
        plate(p,.23,3.210,side*2.113,6.60,.259,"name",side)

    shoulder = [(3.515,0,"claret"), (3.658,-.070,"vermilion"),
                (3.685,-.100,"brass"), (3.707,-.140,"claret")]
    casing(p,.17,-.05,8.68,3.65,.89,shoulder[::3] if low else shoulder,2 if low else 3)
    sill = [(3.706,0,"claret"), (3.790,-.073,"brass"), (3.824,-.102,"claret")]
    casing(p,.42,-.22,6.98,2.12,.40,sill[::2] if low else sill,2 if low else 3)
    barrel(p,4 if low else 9,low)

    if not low:
        for x in (-2.55,0,2.55):
            p.turn(x,1.08,[(0.,2.902,"opal"),(.119,2.902,"opal"),
                           (.151,2.937,"brass"),(.126,2.970,"nickel")],8)


def fin(p, x, z, base, top, w, depth, low):
    # Rounded shoulders and crisp side returns catch light as the squad orbits.
    r = w*.46
    left, right = x-w/2, x+w/2
    profile = [(left,base),(right,base),(right,top-r)]
    segments = 2 if low else 5
    for i in range(1,segments+1):
        angle=i*math.pi/(2*segments)
        profile.append((right-r+r*math.cos(angle),top-r+r*math.sin(angle)))
    profile.append((left,top))
    bevel=0 if low else .024
    inset=[]
    for i,(xx,y) in enumerate(profile):
        px,py=profile[i-1]; nx,ny=profile[(i+1)%len(profile)]
        a=unit((py-y,xx-px,0)); b=unit((y-ny,nx-xx,0))
        join=bevel/max(.3,1+a[0]*b[0]+a[1]*b[1])
        inset.append((xx+(a[0]+b[0])*join,y+(a[1]+b[1])*join))
    front=[(xx,y,z+depth/2-bevel) for xx,y in profile]
    back=[(xx,y,z-depth/2+bevel) for xx,y in profile]
    for side,edge,paint in [(1,front,"fin_face"),(-1,back,"fin_return")]:
        face=[(xx,y,z+side*depth/2) for xx,y in inset]
        p.face(face,paint,outward=(0,0,side))
        if bevel:
            for i,(xx,y) in enumerate(profile):
                j=(i+1)%len(profile)
                nx,ny=profile[j]
                out=unit((ny-y,xx-nx,0))
                p.face([face[i],edge[i],edge[j],face[j]],paint,outward=(out[0],out[1],side))
    for i,(xx,y) in enumerate(profile):
        n=(i+1)%len(profile)
        nx,ny=profile[n]
        p.face([front[i],front[n],back[n],back[i]],"fin_return",outward=(ny-y,xx-nx,0))


def clock_hand(p,x,y,z,side,hour):
    angle=math.tau*(.45 if hour else .4) # 17:24, the opening harbour time.
    sn,cs=math.sin(angle),math.cos(angle)
    width,length=(.018,.234) if hour else (.011,.351)
    outline=[(-width*.5,-.036),(width*.5,-.036),(width,.033),(width*.55,length*.73),
             (0,length),(-width*.55,length*.73),(-width,.033)]
    def assemble(points,outward):
        v=[(x+side*(u*cs+h*sn),y+h*cs-u*sn,z+side*d) for u,h,d in points]
        p.clock_hand_face(v,[(u,h) for u,h,d in points],side,13 if hour else 14,outward)
    for i,(u,h) in enumerate(outline):
        a,b=outline[(i+1)%len(outline)]
        assemble([(u,h,0),(a,b,0),(0,.040,.008)],(0,0,side))
        dx,dy=a-u,b-h
        n=unit((side*(dy*cs-dx*sn),-dx*cs-dy*sn,0))
        assemble([(u,h,-.005),(a,b,-.005),(a,b,0),(u,h,0)],n)

def clock_tower(p, hall, low):
    ox,oz,w,d,height = hall["fixtures"]["clockMast"]
    x=ox+(w-hall["rect"][2])/2
    z=oz+(d-hall["rect"][3])/2
    casing(p,x,z,w,d,.15,[(.016,0,"seal"),(.09,0,"quay_stone"),(.51,0,"brass"),(.55,-.02,"ivory")],2)
    if not low:
        plate(p,x,.319,z+d/2+.002,.71,.124,"quay")
    # A cast saddle seats against the rear of the mast and bolts to the underside
    # of the overhang. The opal fascia and both brass hems terminate clear of the fins.
    # Seat the fixing on the solid, tallest fin. The two glazed fins also run
    # uninterrupted on the court face, including at the height of the bracket.
    bracket_x=x+.31
    back=z-.26
    soffit=hall["rect"][3]/2-.37
    outline=[(soffit,2.976),(soffit+.21,2.976),(back-.02,2.852),
             (back-.02,2.748),(back-.09,2.755),(back-.19,2.822),
             (soffit+.16,2.892),(soffit,2.916)]
    cheeks=[[(bracket_x+hand*.066,y,depth) for depth,y in outline] for hand in (-1,1)]
    p.box((bracket_x,2.810,back-.017),(.212,.271,.036),"brass")
    if not low:
        for y in (2.709,2.907):
            disk(p,bracket_x,y,back-.037,.019,"nickel",-1,8)
        p.box((bracket_x,2.958,soffit+.105),(.212,.036,.224),"nickel")
    for hand,side in zip((-1,1),cheeks):
        p.face(side,"brass",outward=(hand,0,0))
    for i,(depth,y) in enumerate(outline):
        j=(i+1)%len(outline)
        dz,dy=outline[j][0]-depth,outline[j][1]-y
        p.face([cheeks[0][i],cheeks[0][j],cheeks[1][j],cheeks[1][i]],
               "brass",outward=(0,dz,-dy))
    for i in range(3):
        cx=x+(i-1)*.31
        fin_top=height-(2-i)*.33
        fin(p,cx,z,.53,fin_top,.305,.52,low)
        if i<2:
            for side in (-1,1):
                plate(p,cx+.087,(.57+fin_top-.13)/2,z+side*.262,.106,fin_top-.70,"mast_lens",side)

    cy=height-1.02
    for side in (-1,1):
        face_z=z+side*.335
        for row in range(3):
            reach=1.15-row*.17
            top=cy+.18-row*.117
            for hand in (-1,1):
                # The angled wing tips project clear of the mast at both LODs.
                corners=[(.35,top),(reach,top),(reach-.075,top-.073),(.35,top-.073)]
                wing=[(x+hand*u,v,face_z) for u,v in corners]
                p.face(wing,"brass",outward=(0,0,side))
                if not low:
                    p.face([wing[0],wing[1],(wing[1][0],top,face_z-side*.09),
                            (wing[0][0],top,face_z-side*.09)],"nickel",outward=(0,1,0))
        n=12 if low else 40
        profile=[(.531,-.078,"brass"),(.531,.027,"brass"),(.505,.072,"nickel"),
                 (.482,.070,"brass"),(.456,.045,"brass")]
        if low: profile=[profile[i] for i in (0,2,4)]
        for i in range(n):
            a,b=i*math.tau/n,(i+1)*math.tau/n
            def ring(t,r,dz):
                return (x+r*math.cos(t),cy+r*math.sin(t),face_z+side*dz)
            for (r0,z0,metal),(r1,z1,_) in zip(profile,profile[1:]):
                ns=[unit(((z1-z0)*math.cos(t),(z1-z0)*math.sin(t),side*(r0-r1))) for t in (a,b,b,a)]
                p.face([ring(a,r0,z0),ring(b,r0,z0),ring(b,r1,z1),ring(a,r1,z1)],
                       metal,outward=ns[0],normals=ns)
        disk(p,x,cy,face_z+side*.045,.456,"clock" if low else "recessed_dial",side,n)
        if not low:
            clock_hand(p,x,cy,face_z+side*.061,side,True)
            clock_hand(p,x,cy,face_z+side*.078,side,False)
            disk(p,x,cy,face_z+side*.089,.0185,"brass",side,8)


def stone_piers(p,hall,low):
    for ox,oz in hall["posts"]:
        x,z=ox-hall["rect"][2]/2,oz-hall["rect"][3]/2
        course=[(.014,0,"seal"),(.11,0,"stone"),(.151,-.016,"quay_stone"),
                (2.75,-.016,"brass"),(2.783,-.012,"ivory"),(2.98,.008,"ivory")]
        casing(p,x,z,.42,.43,.09,[course[i] for i in (0,2,5)] if low else course,1 if low else 2)


def reeded_panel(p, x, y, z, width, height, side, low):
    # Four flutes are baked into each 32 cm strip. Subdividing UVs costs no extra surfaces.
    tiles = max(1,round(width/.32)) if not low else 1
    finish = "ivory" if low else "fluting"
    for t in range(tiles):
        cx=x-width/2+(t+.5)*width/tiles
        plate(p,cx,y,z,width/tiles,height,finish,side)


def counters(p,low):
    # Three separate service aprons, framed in reeded porcelain over a stone kick.
    for x, excursion in zip((-2.46,0.,2.46),("train","harbour","lido")):
        reeded_panel(p,x,.54,.208,2.34,.77,1,low)
        if not low:
            p.box((x,.555,.218),(1.92,.56,.028),"brass")
            p.box((x,.205,.256),(2.27,.038,.054),"brass")
            p.box((x,.842,.250),(2.24,.028,.048),"nickel")
        else:
            plate(p,x,.555,.232,1.92,.56,"brass")
            plate(p,x,.205,.283,2.27,.038,"brass")
            plate(p,x,.842,.274,2.24,.028,"nickel")
        plate(p,x,.555,.234,1.876,.513,excursion)
    for x in (-3.74,-1.23,1.23,3.74):
        p.box((x,1.885,-.12),(.16,1.70,.24),"quay_stone")
        if not low:
            p.box((x,2.688,-.116),(.188,.074,.252),"brass")
    for x,caption in [(-2.46,"tickets"),(0.,"reserve"),(2.46,"routes")]:
        p.box((x,2.686,-.11),(2.24,.281,.15),"brass")
        plate(p,x,2.686,-.033,2.16,.222,caption)


def directory(p,hall,low):
    # Broad glass-fronted display case on the court side with a recessed bronze lip.
    p.box((0,1.50,-2.055),(8.43,2.89,.079),"ivory")
    p.box((0,.127,-2.101),(8.40,.233,.058),"stone")
    reeded_panel(p,0,.58,-2.103,7.91,.65,-1,low)
    p.box((0,1.855,-2.116),(7.87,1.78,.089),"brass")
    p.box((0,1.855,-2.167),(7.76,1.66,.064),"walnut")
    frame(p,*hall["courtMap"],"map",-1,.060)
    frame(p,-2.04,1.846,-2.200,2.61,1.51,"board",-1,.060)
    for x in (-4.03,4.03):
        p.box((x,1.502,-2.12),(.22,2.69,.16),"ivory")
    if not low:
        for x in (-3.32,3.32):
            frame(p,x,.60,-2.111,.35,.17,"vent",-1,.019)
