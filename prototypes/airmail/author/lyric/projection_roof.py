"""Formed champagne roof, occupied amber lantern and stepped film-palace crown."""
from math import cos,sin,pi,hypot
from frontage import PLAN
from palace_forms import Elevation,band,bar,course,cross,mix,top,unit
from palace_stock import GOLD,STONE,RUBY,TAR,BRONZE,OPAL,PLASTER,TIMBER

def projection_fins(p,s,near):
    cx,cz=s['throat'];cs,sn=cos(s['turn']),sin(s['turn'])
    def at(u,y,v):
        return (cx+u*cs-v*sn,y,cz+u*sn+v*cs)
    facing=(-sn,0,cs)
    for u,w,h in s['blades']:
        half=w/2
        bottom=s['neckHeight']-.12
        # The toes enter the crown at the cowl's last section, where no detached sheet ends are visible.
        profile=[(bottom,.73),(bottom+.30,.63),(bottom+.71,.52),(h-half,.49)]
        profile=sorted({(y,v) for y,v in profile if y<=h-half+.001})
        for (y0,v0),(y1,v1) in zip(profile,profile[1:]):
            for side in (-1,1):
                a,b=u+side*half,u+side*(half-.083)
                p.face([at(a,y0,v0),at(a,y1,v1),at(b,y1,v1+.042),at(b,y0,v0+.042)],GOLD,outward=facing)
                p.face([at(a,y0,-.46),at(a,y1,-.46),at(a,y1,v1),at(a,y0,v0)],STONE,
                       outward=(side*cs,0,side*sn))
            p.face([at(u-half+.08,y0,v0),at(u+half-.08,y0,v0),
                    at(u+half-.08,y1,v1),at(u-half+.08,y1,v1)],GOLD,outward=facing)
        # Continuous rounded coping with a recessed amber opal channel on both elevations.
        curve=[(-half,bottom)]+[(half*cos(pi-i*pi/(10 if near else 5)),h-half+half*sin(pi-i*pi/(10 if near else 5)))
                                for i in range((10 if near else 5)+1)]+[(half,bottom)]
        for side,depth in [(1,.50),(-1,-.47)]:
            p.face([at(u+x,y,depth) for x,y in curve],GOLD if side==1 else STONE,
                   outward=tuple(side*v for v in facing))
            inner_w=half*.59
            inset=[(-inner_w,bottom+1.00)]+[(inner_w*cos(pi-i*pi/8),h-half+inner_w*sin(pi-i*pi/8))
                                          for i in range(9)]+[(inner_w,bottom+1.)]
            p.face([at(u+x,y,depth+.022*side) for x,y in inset],BRONZE,
                   outward=tuple(side*v for v in facing))
            if side==1:
                narrow=[(ix*.49,iy-.11) for ix,iy in inset]
                p.face([at(u+ix,iy,depth+.036) for ix,iy in narrow],OPAL,outward=facing,signal=3)
        for (ax,ay),(bx,by) in zip(curve[1:-2],curve[2:-1]):
            p.face([at(u+ax,ay,-.47),at(u+bx,by,-.47),at(u+bx,by,.5),at(u+ax,ay,.5)],
                   GOLD,outward=((ay-by)*cs,bx-ax,(ay-by)*sn))

def folded_cowl(p,lower,neck,near):
    # Form individual sheet pans on a continuous concave roof. Smooth normals carry a broad,
    # travelling reflection across a pan; the folded standing seams interrupt it at real joints.
    slices=(0.,.26,.54,.76,.92,1.) if near else (0.,.55,.86,1.)
    rows=[]
    for t in slices:
        row=[]
        for a,b in zip(lower,neck):
            x,_,z=mix(a,b,t)
            row.append((x,a[1]+(b[1]-a[1])*(t**2.34),z))
        rows.append(row)
    count=len(lower)
    def normal(i,k):
        row=rows[k]; along=tuple(row[(i+1)%count][c]-row[(i-1)%count][c] for c in range(3))
        inner=rows[min(k+1,len(rows)-1)][i];outer=rows[max(0,k-1)][i]
        return unit(cross(tuple(inner[c]-outer[c] for c in range(3)),along))
    length=0.;last_rib=-2.
    for i,a in enumerate(lower):
        j=(i+1)%count
        span=hypot(lower[j][0]-a[0],lower[j][2]-a[2])
        seam=length-last_rib>=1.0 and (i!=count-1 or span>1.)
        if seam:last_rib=length
        for k,(lo,hi) in enumerate(zip(rows,rows[1:])):
            pts=[lo[i],lo[j],hi[j],hi[i]]
            normals=[normal(i,k),normal(j,k),normal(j,k+1),normal(i,k+1)]
            # Use physical sheet distance for the grain. A small crossfall turns the highlight across each pan.
            dr=slices[k]*3.9;dt=slices[k+1]*3.9
            coords=[(length,dr),(length+span,dr),(length+span,dt),(length,dt)]
            p.face(pts,GOLD,coords,normals[0],signal=6,normals=normals)
            if seam:
                p0,p1=lo[i],hi[i]
                if near:
                    bar(p,(p0[0],p0[1]+.036,p0[2]),(p1[0],p1[1]+.036,p1[2]),.098,.105,GOLD)
                else:
                    # At 54 metres the raised seam is subpixel; a flush ribbon holds its colour and direction.
                    aim=unit((p1[2]-p0[2],0.,p0[0]-p1[0]))
                    def edge(at,s):return (at[0]+aim[0]*s,at[1]+.034,at[2]+aim[2]*s)
                    p.face([edge(p0,-.051),edge(p0,.051),edge(p1,.051),edge(p1,-.051)],GOLD,outward=(0,1,0))
        length+=span

def roof(p,glass,near):
    s=PLAN['lantern'];centre=s['centre'];w,d,r=s['eave'];waist=s['waist']
    seg=5 if near else 2;div=(6,3) if near else (3,1)
    def ring(size,c,y,ang=0):return course(size,c,y,seg,ang,div)
    def lower(off,y):return ring((w+2*off,d+2*off,r+off),centre,y)
    y=s['sill']
    foot=lower(-.21,y-.12); bevel=lower(.03,y+.09); edge=lower(.04,y+.28); toe=lower(-.105,y+.39)
    band(p,foot,bevel,STONE);band(p,bevel,edge,RUBY);band(p,edge,toe,GOLD)
    sill=lower(-.18,y+.44)
    band(p,toe,sill,BRONZE)
    head=ring(waist,centre,s['glassTop']);lip=ring((waist[0]+.035,waist[1]+.035,waist[2]),centre,s['glassTop']+.15)
    for i,a in enumerate(sill):
        j=(i+1)%len(sill)
        height=tuple(head[i][k]-a[k] for k in range(3))
        tangent=tuple(sill[j][k]-a[k] for k in range(3))
        glass.face([a,sill[j],head[j],head[i]],GOLD,outward=cross(height,tangent),signal=1 if i%4==0 else 4)
    band(p,head,lip,GOLD)
    neck=ring(s['neck'],s['throat'],s['neckHeight'],s['turn'])
    folded_cowl(p,lip,neck,near);top(p,neck,BRONZE)
    for i in range(len(sill)):
        # Parallel formed seams run from the gutters into the narrow throat like a folding fan.
        bar(p,sill[i],lip[i],.13,.095,GOLD)
    top(p,lower(-.19,y+.09),TAR)
    top(p,ring((w-3.0,d-2.9,r-1.),centre,y+.105),RUBY)
    # Set back from the glazing: a small gallery, an inner wall and a suspended cluster of real opals.
    lit_wall=Elevation(centre[0],centre[1]-1.72,0,1)
    lit_wall.box(p,0,y+1.18,0,6.98,2.16,.22,TIMBER)
    for u in [-2.34,0,2.34]:
        lit_wall.face(p,u,y+1.33,2.27,1.73,.119,PLASTER,8)
        lit_wall.box(p,u,y+.39,.31,2.0,.54,.54,RUBY)
    # The crystal cluster is level with the front panes, backed by dark velvet and the lit back wall.
    lamp_z=centre[1]+2.14
    for i in range(5 if near else 3):
        a=i*2*pi/(5 if near else 3);x=centre[0]+1.14*cos(a);z=lamp_z+.74*sin(a)
        # Mount the hanger below the lowest metal roof course, even on the shallow front pan.
        bar(p,(x,y+1.61,z),(centre[0],s['glassTop']+.09,lamp_z),.054,.06,BRONZE)
        p.turn(x,z,[(.035,y+1.24,OPAL),(.24,y+1.38,OPAL),(.25,y+1.57,OPAL),(.085,y+1.68,GOLD)],8 if near else 5,2)
    projection_fins(p,s,near)
