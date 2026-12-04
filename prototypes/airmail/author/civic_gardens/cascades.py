"""Rooted trailing jasmine, fern fans and the metalwork that holds them above the street."""
from math import cos,sin,pi,tau
from random import Random
import numpy as np
from forms import V,unit,tube,spray,vessel,circle
from stock import uv,WOOD,BRONZE,ENAMEL,SOIL


def trailing(p,root,angle,length,width,plant,rng):
    outward=V([sin(angle),0.,cos(angle)])
    side=V([cos(angle),0.,-sin(angle)])
    reach=.30+.18*length
    root=V(root)
    neck=root+outward*reach+V([0,rng.uniform(.12,.28),0])
    # The stem grows above the lip, bends over it and trails towards gravity.
    p.face([root-side*.015,root+side*.015,neck+side*.009,neck-side*.009],WOOD,
           [uv("bark",u,v) for u,v in ((.47,.4),(.53,.4),(.53,.1),(.47,.1))])
    end=neck+outward*rng.uniform(.24,.54)+side*rng.uniform(-.25,.25)-V([0,length,0])
    spray(p,neck,end,side,width,length*.14,plant,rng.randint(4,13),unit(outward+V([0,.20,0])))


def crown(p,root,angle,width,rng):
    outward=V([sin(angle),0.,cos(angle)])
    side=V([cos(angle),0.,-sin(angle)])
    root=V(root)
    tip=root+outward*width*.69+V([0,width*.54,0])
    spray(p,root,tip,side,width*.56,width*.09,"shoot",rng.randint(5,13),unit(outward*.55+V([0,.94,0])))


def trough(p,seed):
    rng=Random(seed)
    half=1.58
    path=[]
    for x,start in ((half,-pi/2),(-half,pi/2)):
        for i in range(9):
            a=start+i*pi/8
            path.append((x,0.,cos(a),sin(a)))
    vessel(p,path,[(.23,-.17,"bronze",BRONZE),(.30,-.10,"enamel",ENAMEL),
           (.34,.16,"enamel",ENAMEL),(.35,.205,"bronze",BRONZE),
           (.355,.233,"enamel",ENAMEL),(.353,.285,"enamel",ENAMEL),(.307,.285,"bronze",BRONZE),(.302,.245,"soil",SOIL)])
    # Two bronze saddles turn below the body and physically bolt back into the ledge.
    profile=[(-.55,.06),(-.55,-.17),(-.29,-.22),(.22,-.191),(.302,-.10),(.356,.19),(.36,.274)]
    for x in (-1.07,1.07):
        for (z,y),(zz,yy) in zip(profile,profile[1:]):
            p.face([(x-.058,y,z),(x+.058,y,z),(x+.058,yy,zz),(x-.058,yy,zz)],BRONZE,
                   [uv('bronze',u,v) for u,v in ((0,1),(1,1),(1,0),(0,0))])
    for j in range(7):
        x=(j-3)*.48+rng.uniform(-.15,.15)
        z=rng.uniform(-.025,.13)
        for a in (.8,2.42,4.18,5.62):
            crown(p,(x,.25,z),a+rng.uniform(-.33,.33),rng.uniform(.52,.89),rng)
        # The deepest spills have daylight on either side. A few inward fronds
        # cover the crown when the player looks down from the upper concourse.
        long=j in ((1,2,5) if seed%2 else (0,3,4))
        for a in (-.58,.03,.69):
            fern=(j+seed)%4 in ((0,) if seed%2 else (0,1,2))
            length=rng.uniform(1.48,2.31) if long else rng.uniform(.58,1.20)
            trailing(p,(x,.265,z+.04),a+rng.uniform(-.34,.34),length,rng.uniform(.42,.76),"fern" if fern else "jasmine",rng)
        if j%2==0: trailing(p,(x,.27,-.04),pi+rng.uniform(-.56,.56),rng.uniform(.30,.57),.36,"fern",rng)


def basket(p):
    rng=Random(1801)
    vessel(p,circle(24),[(.084,-1.11,"bronze",BRONZE),(.19,-1.07,"enamel",ENAMEL),
           (.36,-.975,"enamel",ENAMEL),(.435,-.82,"bronze",BRONZE),(.45,-.793,"enamel",ENAMEL),
           (.454,-.73,"bronze",BRONZE),(.398,-.725,"bronze",BRONZE),(.39,-.758,"soil",SOIL)])
    tube(p,[(0,-.012,0),(0,.037,0)],[.094,.087],12,'bronze',BRONZE)
    tube(p,[(0,-.155,0),(0,-.014,0)],[.022,.024],8,'bronze',BRONZE)
    for i in range(3):
        a=i*tau/3+.2
        tube(p,[(.014*cos(a),-.14,.014*sin(a)),(.4*cos(a),-.756,.4*sin(a))],[.012,.012],6,'bronze',BRONZE)
    for j in range(10):
        a=j*2.40
        root=(.10*sin(a),-.75,.10*cos(a))
        crown(p,root,a,rng.uniform(.42,.65),rng)
        trailing(p,root,a,rng.uniform(.39,.95),rng.uniform(.27,.43),"fern" if j%3 else "jasmine",rng)
