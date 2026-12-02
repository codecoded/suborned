"""Build Orbit Gardens' Lyric marquee, box office and two-sided blade in metres, Y up."""
from math import cos, sin, pi, hypot
from stock import (make, address, GAME, CLARET, RED, BRASS, NICKEL, IVORY, JET, GLASS, WALNUT,
                   BULBS, BLADE, FEATURE, TICKETS, REVUE, JUPITER, NAME, GRILLE)
from roadkit.mesh import Part, write_glb, unit

# The model origin is the centre of the auditorium parcel in orbit-plan.js.
def rim(width,depth,r,steps):
    points=[]
    for corner,(cx,cz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(steps+1):
            a=(corner+i/steps)*pi/2; nx,nz=cos(a),sin(a)
            points.append((cx*(width/2-r)+r*nx,cz*(depth/2-r)+r*nz,nx,nz))
    return points

def trim(part, ring, levels, cx=0, cz=0, bow=False):
    """Sections of rolled metal, sized from the same centreline, including curved returns."""
    for (offset,y,slot),(out,top,_) in zip(levels,levels[1:]):
        dy,dr=top-y,out-offset
        length=0.
        for i,(a,b) in enumerate(zip(ring,ring[1:]+ring[:1])):
            span=hypot(b[0]-a[0],b[1]-a[1])
            def pos(q,dist,height):
                x,z,nx,nz=q
                lift=.26*max(0,nz)*(1-min(1.,abs(x)/10)**2) if bow else 0
                return cx+x+nx*dist,height+lift,cz+z+nz*dist
            normals=[unit((dy*q[2],-dr,dy*q[3])) for q in (a,b,b,a)]
            face=[pos(a,offset,y),pos(b,offset,y),pos(b,out,top),pos(a,out,top)]
            period=2.16 if slot==BULBS else 1.1
            # Never cross the wrap in the middle of a bulb row. UVs run in unwrapped perimeter metres.
            uv=[(length/period,1),((length+span)/period,1),((length+span)/period,0),(length/period,0)]
            if slot!=BULBS:
                v0=-y if abs(dy)>abs(dr) else -offset
                v1=-top if abs(dy)>abs(dr) else -out
                uv=[(u,v) for (u,_),v in zip(uv,(v0,v0,v1,v1))]
            avg=unit(tuple(normals[0][k]+normals[1][k] for k in range(3)))
            part.face(face,slot,uv,avg,normals=normals)
            length+=span

def cap(part,ring,offset,y,slot,cx,cz):
    pts=[(cx+x+nx*offset,y,cz+z+nz*offset) for x,z,nx,nz in ring]
    part.face(pts,slot,outward=(0,1,0))

def print_face(part, corners, slot, normal):
    # Corner order is bottom-left, bottom-right, top-right, top-left to a reader outside.
    coords=[address(slot,u,v) for u,v in ((0,1),(1,1),(1,0),(0,0))]
    part.face(corners,slot,coords,normal)

def board(part,centre,width,height,side,slot,framed=True):
    x,y,z=centre
    if side=='front': axis=(1,0); outward=(0,0,1)
    elif side=='rear': axis=(-1,0);outward=(0,0,-1)
    else: axis=(0,1);outward=(-1,0,0)
    def c(u,v,depth):
        return (x+axis[0]*u+outward[0]*depth,y+v,z+axis[1]*u+outward[2]*depth)
    def fitting(w,h,d,material,depth):
        dims=(w,h,d) if side!='west' else (d,h,w)
        part.box(c(0,0,depth),dims,material)
    if framed:
        fitting(width+.12,height+.13,.12,BRASS,0)
        fitting(width+.055,height+.06,.06,JET,.073)
    print_face(part,[c(-width/2,-height/2,.109),c(width/2,-height/2,.109),
                     c(width/2,height/2,.109),c(-width/2,height/2,.109)],slot,outward)

def canopy(part,near):
    ring=rim(22.8,17.1,3.8,8 if near else 3)
    # A public cantilever with a red underside, convex enamel brow, rolled gold lips and opal sockets.
    levels=[(-3.25,4.06,RED),(-1.03,4.25,BRASS),(-.96,4.255,RED),(-.16,4.32,CLARET),
            (.02,4.38,BRASS),(.14,4.45,NICKEL),(.17,4.50,BRASS),(.16,4.55,CLARET),
            (.09,4.59,BULBS),(.13,4.87,BRASS),(.145,4.91,CLARET),(.12,5.01,CLARET),
            (.105,5.52,CLARET),(.02,5.68,RED),(-.04,5.73,BRASS),(.09,5.77,NICKEL),
            (.11,5.83,BRASS),(.045,5.89,CLARET),(-.12,5.93,JET),(-3.15,5.85,JET)]
    if not near: levels=[levels[i] for i in (0,3,4,5,7,8,9,10,12,14,16,18,19)]
    trim(part,ring,levels,cz=.75,bow=True)
    # Clear both public doors and the box-office queue. All signs are fascia-mounted.
    board(part,(0,5.53,9.48),10.6,.78,'front',FEATURE,near)
    board(part,(-.65,5.29,-7.96),7.60,.83,'rear',NAME,near)
    board(part,(-11.55,5.28,.82),6.15,.81,'west',NAME,near)
    if near:
        for xx in [-7,-4.70,-2.35,0,2.35,4.70,7]:
            y = 4.186+.26*(1-(abs(xx)/10)**2)
            part.turn(xx,7.75,[(.20,y+.025,BRASS),(.22,y,NICKEL),(.17,y-.022,IVORY),(0,y-.014,IVORY)],8)
        for z in [-4.4,-2.2,0,2.2,4.4]:
            part.turn(-10.32,z,[(.20,4.24,BRASS),(.17,4.225,IVORY),(0,4.223,IVORY)],8)

def blade(part,near):
    cx,cz=-3.85,6.225
    part.box((cx,8,cz),(.74,8.6,1.16),CLARET)
    for dz in [-.83,.83]:
        part.box((cx,10.90,cz+dz),(.86,11.6,.19),BRASS)
    # The two enamel cheeks enclose a continuously stepped nickel nose and a three-tier crown.
    outline=[(-1.12,7.7),(-1.80,8.49),(-1.80,30.30),(-1.55,30.55),(-1.55,31.05),
             (-1.09,31.05),(-1.09,31.63),(-.56,31.63),(-.56,32.26),(0,32.81),(.56,32.26),
             (.56,31.63),(1.09,31.63),(1.09,31.05),(1.55,31.05),(1.55,30.55),
             (1.8,30.30),(1.8,8.49),(1.12,7.7)]
    for side in [-1,1]:
        # The cheek is concave at its steps, so triangulate as strips up each half, never a fan across a notch.
        rows=[(7.7,1.12),(8.49,1.80),(30.30,1.80),(30.55,1.55),(31.05,1.55),
              (31.05,1.09),(31.63,1.09),(31.63,.56),(32.26,.56),(32.81,.002)]
        for (y,w),(yy,ww) in zip(rows,rows[1:]):
            if y==yy:continue
            points=[(cx+side*.67,y,cz-w),(cx+side*.67,y,cz+w),
                    (cx+side*.67,yy,cz+ww),(cx+side*.67,yy,cz-ww)]
            part.face(points,BRASS,outward=(side,0,0))
        def face(x,z,y):return (cx+side*x,y,cz-side*z)
        p=[face(.691,-1.36,12.65),face(.691,1.36,12.65),face(.691,1.36,29.79),face(.691,-1.36,29.79)]
        print_face(part,p,BLADE,(side,0,0))
        for z in ([-.96,-.48,0,.48,.96] if near else [0]):
            part.box((cx+side*.701,10.47,cz+z),(.065,1.63+.5*(1-abs(z)),.060),CLARET)
        if near:
            for dz in [-1.53,1.53]:
                part.box((cx+side*.69,20.82,cz+dz),(.11,19.14,.075),NICKEL)
    for (z,y),(zz,yy) in zip(outline,outline[1:]+outline[:1]):
        z0,z1=cz+z,cz+zz
        edging=[(-.67,-.48,NICKEL),(-.48,-.34,BRASS),(-.34,.34,CLARET),(.34,.48,BRASS),(.48,.67,NICKEL)] if near else [(-.67,-.37,BRASS),(-.37,.37,CLARET),(.37,.67,BRASS)]
        for a,b,slot in edging:
            part.face([(cx+a,y,z0),(cx+b,y,z0),(cx+b,yy,z1),(cx+a,yy,z1)],slot,
                      outward=(0,zz-z,y-yy))
    for d in [-1,1]:
        part.box((cx,19.5,cz+d*1.816),(.14,20.8,.03),IVORY)

def lobby(part,near):
    # A recessed display window turns from the foyer onto the sidewalk. Inside each bay sit actual
    # fluted jambs, a ticket rack and an opal pendant, behind the outer bronze mullions.
    for zc in [-3.25,2.78]:
        part.box((-9.028,2.38,zc),(.13,2.77,3.15),WALNUT)
        part.box((-9.21,1.12,zc),(.41,.14,3.31),BRASS)
        part.box((-9.32,3.72,zc),(.59,.12,3.31),JET)
        for side in [-1,1]:
            part.box((-9.26,2.43,zc+side*1.57),(.50,2.57,.11),CLARET)
        for t in [-1.47,0,1.47]:
            part.box((-9.53,2.43,zc+t),(.075,2.54,.061),NICKEL)
        part.box((-9.54,1.88,zc),(.075,.056,3.04),BRASS)
        if near:
            part.box((-9.25,1.48,zc),(.39,.16,1.73),WALNUT)
            if zc<0:
                # A miniature projector in the first case, with two flanged reels viewed from the street.
                part.box((-9.25,1.89,zc),(.26,.60,.88),JET)
                part.box((-9.25,1.98,zc+.52),(.20,.17,.30),NICKEL)
                for off in [-.30,.32]:
                    loop=[]
                    for i in range(13):
                        a=2*pi*i/12
                        loop.append((sin(a),cos(a)))
                    for a,b in zip(loop,loop[1:]):
                        def spoke(q,r): return (-9.45,2.36+q[0]*r,zc+off+q[1]*r)
                        part.face([spoke(a,.15),spoke(b,.15),spoke(b,.29),spoke(a,.29)],NICKEL,outward=(-1,0,0))
                    part.box((-9.435,2.36,zc+off),(.06,.073,.44),BRASS)
            else:
                # A plated rocket on its display stand in the adjoining science-feature window.
                part.turn(-9.27,zc,[(.28,1.57,BRASS),(.24,1.63,JET),(.07,1.64,JET),(.07,1.76,RED),
                                     (.17,1.80,BRASS),(.23,1.98,NICKEL),(.22,2.50,NICKEL),
                                     (.15,2.69,RED),(0,2.99,RED)],10)
                for dz in [-1,1]:
                    part.face([(-9.28,2.12,zc+dz*.16),(-9.28,1.82,zc+dz*.39),(-9.28,1.71,zc+dz*.40),
                               (-9.28,1.78,zc+dz*.17)],RED,outward=(-1,0,0))
            part.turn(-9.27,zc,[(.031,3.69,BRASS),(.031,3.50,BRASS),(.23,3.42,IVORY),(.16,3.37,IVORY),(0,3.36,IVORY)],12)
    # Three actual brass-framed doors at the east end of the public landing. Their recessed panels catch light separately.
    for i in range(3):
        x=5.76+i*1.12
        part.box((x,2.42,5.96),(1.11,3.30,.86),JET)
        part.box((x,2.54,6.35),(.97,2.75,.13),BRASS)
        part.box((x,2.63,6.43),(.84,2.45,.06),GLASS)
        if near:
            part.box((x,1.76,6.51),(.67,.07,.10),NICKEL)
            part.box((x,1.06,6.43),(.93,.34,.07),BRASS)
    # Retain the booth's contact footprint and the open clerk's hatch. The actual counter, mullions,
    # jambs, till and lamp stand behind the surround in the same opaque batch.
    bx,bz=-1.75,6.98
    ring=rim(4.8,2.05,.58,6 if near else 3)
    levels=[(-.04,.73,JET),(.04,.81,NICKEL),(.04,.95,CLARET),(0,1.69,RED),(.03,1.78,BRASS),
            (.17,1.82,NICKEL),(.19,1.90,BRASS),(.11,1.965,WALNUT),(-.75,1.965,WALNUT)]
    if not near: levels=[levels[i] for i in (0,2,3,5,7,8)]
    trim(part,ring,levels,bx,bz)
    cap(part,ring,0,1.935,WALNUT,bx,bz)
    for x in [-1.92,-.75,.75,1.92]:
        part.box((bx+x,2.65,bz+.72),(.086,1.39,.10),BRASS)
    part.box((bx,2.60,bz-.72),(4.20,1.21,.10),WALNUT)
    part.box((bx-.72,2.12,bz+.14),(.56,.29,.37),JET)
    if near:
        # Ticket drawer, shaded task light, ticket pad and working ledge inside the hatch.
        part.box((bx-.72,2.29,bz+.18),(.38,.17,.25),NICKEL)
        part.box((bx+.23,1.986,bz+.78),(.26,.028,.18),IVORY)
        part.turn(bx+1.1,bz+.15,[(.16,1.97,BRASS),(.05,2.01,BRASS),(.048,2.50,BRASS),
                                  (.10,2.52,IVORY),(.30,2.39,IVORY),(0,2.39,IVORY)],16)
        for x in [-1.68,-1.42,-1.16,.14,.40,.66]:
            part.box((bx+x,2.80,bz-.64),(.19,.43,.03),IVORY)
    roof=rim(4.95,2.22,.57,6 if near else 3)
    trim(part,roof,[(0,3.17,BRASS),(.07,3.24,CLARET),(.07,3.56,BRASS),(0,3.63,BRASS)],bx,bz)
    cap(part,roof,0,3.62,CLARET,bx,bz)
    board(part,(bx,3.42,bz+1.185),2.74,.34,'front',TICKETS,near)
    # Lit programme cases at eye height, set into bronze housings at the wall. Robot Revue is the billed feature.
    for x,art in [(-6.30,REVUE),(2.61,JUPITER)]:
        part.box((x,2.57,5.87),(1.89,2.67,.96),JET)
        board(part,(x,2.57,6.31),1.62,2.40,'front',art,near)
        if near:
            part.box((x,3.84,6.45),(1.90,.09,.22),BRASS)
    board(part,(-9.09,2.53,-.27),1.51,2.27,'west',REVUE,near)
    if near:
        for x in [-7.75,4.42]:
            board(part,(x,1.91,6.22),.64,.76,'front',GRILLE)
        for x in [-8.48,3.93,8.6]:
            for shift in [0,.13,.26]:
                part.box((x+shift,2.49,6.19),(.057,3.34,.11),BRASS)
    # Three sun-catching decorative reeds step down into the auditorium's cornice.
    for i,dz in enumerate([-.90,-.60,-.30,0,.30,.60,.90]):
        height=4.30-.69*abs(i-3)
        part.box((-9.33,6.0+height*.5,dz),(.30,height,.18),CLARET)
        if near or i%2==0:
            part.box((-9.49,6.07+height*.5,dz),(.045,height-.14,.07),NICKEL)

def main():
    make()
    parts=[]
    for near in [True,False]:
        p=Part('MarqueeNear' if near else 'MarqueeFar')
        canopy(p,near); blade(p,near); lobby(p,near); parts.append(p)
        print(p.name,len(p.indices)//3,'triangles')
    write_glb(GAME/'lyric_marquee.glb',parts)

if __name__=='__main__':main()
