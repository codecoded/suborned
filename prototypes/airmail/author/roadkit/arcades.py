"""Street wall, viaduct bays and hydraulic lift frames. Independent nodes permit whole-span occlusion."""
import math
from mesh import Part, PEARL, STEEL, ENAMEL, GUTTER, OPAL, GRATE, BED, GLASS, WARM, BEZEL, RULE, ROSE, WALNUT

from halls import display, dome, public_halls

def clock_face(p,x,y,z,r):
    circle=[(x+math.sin(i*math.tau/48)*r,y+math.cos(i*math.tau/48)*r,z) for i in range(48)]
    for i,v in enumerate(circle):p.face([(x,y,z),v,circle[(i+1)%48]],OPAL,outward=(0,0,1))
    def hand(a,length,width,yoff,slot):
        s,c=math.sin(a),math.cos(a);u,v=c*width*.5,-s*width*.5
        p.face([(x+u,y+v,z+yoff),(x+s*length+u,y+c*length+v,z+yoff),(x+s*length-u,y+c*length-v,z+yoff),(x-u,y-v,z+yoff)],slot,outward=(0,0,1))
    for i in range(12):
        a=i*math.pi/6;s,c=math.sin(a),math.cos(a)
        p.box((x+r*.84*s,y+r*.84*c,z+.025),(.050 if i%3 else .095,.16,.05),BEZEL)
    hand(1.05,r*.74,.09,.065,ENAMEL);hand(-1.3,r*.53,.13,.085,BEZEL)

def facade(b,i):
    p=Part("Front_"+b["name"]);x,z,w,d=b['rect'];cx=x+w/2;cz=z+d/2;h=b['height'];face=z+d
    accent=[ENAMEL,ROSE,ENAMEL,ENAMEL,ROSE][i]
    p.box((cx,h*.5,cz),(w,h,d),PEARL)
    # Glazed spandrels wrap the returns. Vertical stone piers continue across the setbacks.
    floors=int((h-3.25)/3.05)
    for k in range(floors):
        y=5.08+k*3.05
        p.box((cx,y,cz),(w+.025,1.78,d+.03),GLASS)
        p.box((cx,y-.98,cz),(w+.22,.20,d+.21),accent)
        p.box((cx,y+.99,cz),(w+.16,.095,d+.14),STEEL)
    for sign in [-1,1]:
        px=cx+sign*(w*.5-.28)
        p.box((px,h*.51,face+.10),(.30,h*.98,.29),PEARL)
        p.box((px,h*.51,face+.254),(.053,h*.91,.037),STEEL)
    for j in range(max(2,round(w/2))):
        n=max(2,round(w/2));sx=x+(j+.5)*w/n;wide=w/n-.13
        p.box((sx,1.72,face+.055),(wide,2.86,.11),GLASS)
        p.box((sx,.42,face+.095),(wide,.66,.13),WALNUT)
        p.box((sx,2.94,face+.17),(wide,.10,.14),WARM)
        p.box((sx,1.59,face+.13),(.066,2.0,.10),STEEL)
        if j and j<n-1:p.box((sx,3.3+(h-3.3)*.5,face+.08),(.12,h-3.3,.16),PEARL)
    # Recessed shop displays come from the archive's hand-dressed ticket and print rooms.
    for k in [-1,1]:
        display(p,cx+w*.235*k,1.81,face+.20,w*.40,1.84,[3,7,5,3,8][i])
        for sx in [-1,1]:
            p.box((cx+w*.235*k+sx*w*.204,1.81,face+.22),(.087,1.98,.16),ENAMEL)
    p.box((cx,3.61,face+.48),(w+.28,.48,1.26),accent)
    p.box((cx,3.88,face+.48),(w+.31,.09,1.31),STEEL)
    p.box((cx,3.34,face+.50),(w-.18,.042,1.06),WARM)
    p.box((cx,h+.12,cz),(w+.34,.24,d+.32),STEEL)
    p.box((cx,h+.33,cz),(w+.18,.22,d+.18),PEARL)
    p.box((cx,h+.63,cz),(w*.81,.50,d*.77),BEZEL)
    p.box((cx,h+1.,cz),(w*.72,.38,d*.73),accent)
    if i in [0,1,4]:
        dome(p,cx,h+1.20,cz,w*.62,d*.58)
        for k in [-1,1]:
            px=cx+w*.35*k
            p.turn(px,cz+d*.26,[(.35,h+.93,BEZEL),(.27,h+1.66,STEEL),(.43,h+1.68,ENAMEL),(.42,h+1.78,STEEL),(.11,h+1.92,STEEL),(0,h+1.92,STEEL)],12)
    if b['name']=="clock_hall":
        p.box((cx,h+2.1,cz),(4.15,3.75,4.6),ENAMEL)
        p.box((cx,h+4.26,cz),(3.28,.67,3.75),PEARL)
        clock_face(p,cx,h+2.33,cz+2.31,1.48)
        for s in [-1,1]:
            p.box((cx+s*2.22,h+1.77,cz),(.34,5.29,3.34),PEARL)
        p.turn(cx,cz,[(.43,h+4.6,BEZEL),(.34,h+5.5,STEEL),(.16,h+5.7,WARM),(.09,h+8.1,STEEL),(0,h+9.4,STEEL)],12)
    return p

def span(rect,index,level,start,end,lifts):
    x,z,w,d=rect; along_x=w>d; h=[9.43,24.][level-1]; half=(d if along_x else w)*.5
    p=Part(f"Span_{level}_{index:02}")
    def coord(u,v,y):return (u,y,z+half+v) if along_x else (x+half+v,y,u)
    def bar(u,v,y,l,across,depth,slot):
        cx,_,cz=coord(u,v,y);width,thick=(l,across) if along_x else (across,l)
        rectangles=[(cx-width*.5,cz-thick*.5,cx+width*.5,cz+thick*.5)]
        if y<=h+.025:
            for lift in lifts:
                if level not in lift['levels']:continue
                lx,lz=lift['at'];remaining=[]
                for a,b,c,d in rectangles:
                    e,f,g,k=max(a,lx-1.09),max(b,lz-1.09),min(c,lx+1.09),min(d,lz+1.09)
                    if e>=g or f>=k:remaining.append((a,b,c,d));continue
                    remaining.extend([(a,b,e,d),(g,b,c,d),(e,b,g,f),(e,k,g,d)])
                rectangles=remaining
        for a,b,c,d in rectangles:
            if c-a>.002 and d-b>.002:p.box(((a+c)/2,y,(b+d)/2),(c-a,depth,d-b),slot)
    mid=(start+end)*.5;length=end-start
    bar(mid,0,h-.50,length,half*2-.29,.59,PEARL)
    bar(mid,0,h-.165,length,half*2,.26,ENAMEL)
    # Directional, stone-set deck has a nickel threshold at the expansion joint.
    bar(mid,0,h-.019,length-.015,half*2-.18,.038,BED)
    bar(start+.048,0,h+.005,.07,half*2-.16,.012,STEEL)
    for s in [-1,1]:
        v=s*(half-.11)
        bar(mid,v,h-.42,length,.17,.1,STEEL)
        bar(mid,v,h-.33,length,.105,.045,OPAL)
        bar(mid,v,h+.13,length,.19,.26,PEARL)
        # End landings remain open straight along the axis. Two narrow rods retain a street view.
        for up,r,colour in [(.54,.051,STEEL),(.97,.105,ENAMEL),(1.025,.059,STEEL)]:
            bar(mid,v,h+up,length,r,r,colour)
        for j in range(max(2,round(length/1.9))):
            u=start+j*length/max(2,round(length/1.9))
            bar(u,v,h+.52,.094,.135,1.,ENAMEL)
    for u in [start+.54,mid,end-.54]:
        bar(u,0,h-.86,.15,half*2-.52,.17,STEEL)
        for s in [-1,1]:bar(u,s*half*.68,h-.958,.42,.31,.052,WARM)
    return p

def architecture(cfg):
    parts=[facade(b,i) for i,b in enumerate(cfg['buildings'])]
    spans={}
    for level,rect in enumerate(cfg["decks"],1):
        x,z,w,d=rect;near=x if w>d else z;length=max(w,d);n=math.ceil(length/9.)
        for i in range(n):
            piece=span(rect,i,level,near+i*length/n,near+(i+1)*length/n,cfg["lifts"])
            spans[level,i]=piece
            parts.append(piece)
    for i,(x,z) in enumerate(cfg['piers']):
        level=1 if i<6 else 2;h=[0.,9.43,24.][level]
        rx,rz,w,d=cfg["decks"][level-1];length=max(w,d);count=math.ceil(length/9.)
        coordinate=x-rx if w>d else z-rz
        p=spans[level,max(0,min(count-1,int(coordinate/length*count)))]
        p.turn(x,z,[(.37,.0,BEZEL),(.48,.10,PEARL),(.47,.38,ENAMEL),(.32,.75,PEARL),(.25,h-1.72,STEEL),(.53,h-1.30,PEARL),(.57,h-.85,ENAMEL),(0,h-.82,PEARL)],12)
    for i, lift in enumerate(cfg['lifts']):
        x,z=lift['at'];h=[0,9.43,24.][max(lift['levels'])];p=Part(f"Shaft_{i}")
        for sign in [-1,1]:
            px=x+sign*1.09
            p.box((px,h*.5+.77,z-.92),(.29,h+1.54,.32),PEARL)
            p.box((px,h*.5+.77,z-.665),(.12,h+1.54,.19),STEEL)
            for level in lift['levels']:
                y=[0,9.43,24.][level];p.box((px,y+1.6,z-.53),(.42,.36,.15),WARM)
        for k in range(int(h/3)+1):
            y=min(h+.82,.40+3*k);p.box((x,y,z-1.12),(2.31,.15,.23),ENAMEL)
        p.box((x,h+2.49,z-.09),(2.95,.24,2.23),ENAMEL)
        p.box((x,h+2.64,z-.09),(2.81,.074,2.11),STEEL)
        for level in lift['levels']:
            y=[0,9.43,24.][level]
            p.badge([(x+1.24,y+.93,z-.74),(x+1.94,y+.93,z-.74),(x+1.94,y+1.92,z-.74),(x+1.24,y+1.92,z-.74)],RULE)
        parts.append(p)
    car=Part("CabinCar")
    car.box((0,-.075,0),(2.09,.15,2.09),ENAMEL)
    car.box((0,.005,0),(1.99,.025,1.99),PEARL)
    for side in [-1,1]:
        car.box((side*.98,1.05,-.93),(.06,2.10,.066),STEEL)
        car.box((side*.98,.86,-.32),(.07,.07,1.18),STEEL)
    car.box((0,.95,-.94),(2.,.10,.065),ENAMEL)
    car.box((0,2.14,-.34),(2.03,.12,1.27),PEARL)
    return parts+[car]+public_halls(cfg)
