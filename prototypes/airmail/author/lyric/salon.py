"""Built-in lobby finishes. The cabinet, floor and light wells occupy three different depth planes."""
from math import pi,cos,sin
from frontage import opal
from metalwork import board,cap,rim,trim
from stock import NICKEL,BRASS,IVORY,WALNUT,CLARET,GLASS,JET,GRILLE

def salon(p,near):
    # Flush, framed terrazzo at the road entrance. Its Art Deco fan leads the eye to the wicket.
    def floor(x,z,u,v,h,slot):
        p.face([(x,h,z),(u,h,z),(u,h,v),(x,h,v)],slot,outward=(0,1,0),signal=5)
    floor(-9.16,-5.57,-4.55,2.98,.023,IVORY)
    for width,channel,h in [(.13,JET,.027),(.026,BRASS,.030)]:
        x,z,u,v=-9.08,-5.47,-4.62,2.91
        for row in [(x,z,u,z+width),(x,v-width,u,v),(x,z+width,x+width,v-width),(u-width,z+width,u,v-width)]:
            floor(*row,h,channel)
    if near:
        x,z=-6.91,-.22
        for j in range(16):
            a=j*pi/8
            def med(rad,offset):return (x+rad*cos(a+offset),.031,z+rad*sin(a+offset))
            p.face([med(.18,0),med(.41,-.13),med(1.09 if j%2==0 else .70,0),med(.41,.13)],BRASS if j%2==0 else WALNUT,outward=(0,1,0))
    # Honey onyx above a dark walnut dado. A wall-width cove washes the gilded fan and the cases.
    for x,z,w,d in [(-4.63,-1.42,.10,8.56),(-6.84,-5.57,4.49,.11),(1.43,3.10,12.78,.10)]:
        top_y=4.27 if z< -5. else 5.51
        p.box((x,(top_y+1.97)/2,z),(w,top_y-1.97,d),IVORY,signal=7)
        p.box((x,2.00,z),(w+.035,.10,d+.035),BRASS,signal=2)
    if near:
        for zz in (-5.30,-3.05,1.15,2.70):
            p.box((-4.725,4.05,zz),(.055,2.81,.046),BRASS,signal=2)
    # Oyster-glass fanlight recessed between the two pairs of auditorium doors.
    wx,z0,y0=-4.72,-.62,2.65
    seg=24 if near else 12
    for i in range(seg):
        a=pi*i/seg;b=pi*(i+1)/seg
        def point(rad,theta,xoff=0):return (wx+xoff,y0+rad*sin(theta),z0+rad*cos(theta))
        p.face([point(.36,a),point(2.00,a),point(2.00,b),point(.36,b)],IVORY,outward=(-1,0,0),signal=6)
        p.face([point(1.91,a,-.013),point(2.02,a,-.013),point(2.02,b,-.013),point(1.91,b,-.013)],BRASS,outward=(-1,0,0))
        if near and i>0:
            p.face([point(.33,a-.025,-.024),point(1.94,a-.011,-.024),point(1.94,a+.011,-.024),
                    point(.33,a+.025,-.024)],BRASS,outward=(-1,0,0))
    # Fluted backlit panels and pilasters bring the light all the way down to the counter.
    for zz in (-2.35,1.11):
        p.box((-4.83,1.71,zz),(.21,3.38,.50),BRASS,signal=2)
        p.box((-4.955,1.72,zz),(.052,3.13,.34),IVORY,signal=6)
    for zz in (-5.12,2.63):
        board(p,(-4.98,3.37,zz),.60,.52,'west',GRILLE,False)
    # A shaded table lamp and a short row of rolled ticket stock live in the open booth.
    if near:
        for zz in (-1.36,1.03):
            p.turn(-5.27,zz,[(.15,1.24,BRASS),(.10,1.27,BRASS),(.04,1.32,BRASS),
                   (.04,1.64,BRASS),(.24,1.68,IVORY),(.11,1.88,IVORY),(0,1.88,IVORY)],12,2)
        for dz in (-.83,-.56,-.29):
            p.box((-5.56,1.26,dz),(.29,.075,.20),IVORY,signal=2)
    # Brass stiles rise into a continuous lintel; actual bright transoms return around the corner.
    glazing=[(-9.03,-5.60,4.10),(-9.03,-2.71,4.46),(-9.03,2.13,5.22),(-8.70,4.32,5.53),
             (-7.80,5.18,5.66),(-6.42,5.76,5.77),(-4.03,5.76,5.80),(1.65,5.76,5.83),(7.31,5.76,5.56),(8.95,5.76,5.24)]
    for a,b in zip(glazing,glazing[1:]):
        x,z,top=a;u,v,h=b
        dx,dz=u-x,v-z
        nx,nz=-dz,dx
        length=(nx*nx+nz*nz)**.5
        nx,nz=nx/length,nz/length
        for lo,hi,offset,slot in [(0,.14,.05,BRASS),(.14,.50,.025,GLASS),(.48,.55,.05,BRASS)]:
            p.face([(x+offset*nx,top-lo,z+offset*nz),(u+offset*nx,h-lo,v+offset*nz),
                    (u+offset*nx,h-hi,v+offset*nz),(x+offset*nx,top-hi,z+offset*nz)],slot,outward=(nx,0,nz),signal=6 if slot==GLASS else 2)
        sill=4.84 if z>5.6 else (3.24 if x< -8.95 else 4.76)
        if top>sill+.5:
            p.box((x,(top+sill)/2,z),(.078,top-sill,.078),BRASS,signal=2)
