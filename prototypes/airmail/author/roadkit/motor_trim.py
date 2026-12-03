"""Metric surface charts, fitted wheel rings and the visible passenger compartment."""
from math import cos, sin, tau, copysign
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Charts are shared across liveries. Fore/aft in the source glTF is -Y in Blender.
def material_chart(key, slot):
    if slot in (3,4): return 5
    if slot==2: return 2
    if 'leather' in key: return 6
    if 'rubber' in key or 'whitewall' in key or 'controls' in key or 'reveal' in key: return 3
    return 0


def replaced_fitting(key, centre):
    x,y,z=centre
    if 'opal' in key: return True
    if 'chrome' in key and abs(x)<.75 and abs(y)>1.90 and z>.46: return True
    if not (.83<abs(x) and z<.74 and min(abs(y-1.30),abs(y+1.32))<.37): return False
    return 'rubber' in key or 'whitewall' in key or ('chrome' in key and abs(x)>1.026)


def coordinates(chart, pos, normal):
    x,y,z=pos
    if chart==1: return ((y+2.32)/4.46, (.91-z)/.69)
    if chart==4: return (.5+(y-(1.30 if y>0 else -1.32))*copysign(1.,x)/.40, .5-(z-.35)/.40)
    if chart==5: scale=.16
    elif chart==6: scale=.40
    elif chart==3: scale=.35
    else: scale=.52
    ax,ay,az=map(abs,normal)
    if az>=ax and az>=ay: return (y/scale,x/scale)
    if ax>=ay: return (y/scale,-z/scale)
    return (x/scale,-z/scale)


def fit_sedan(lod,coords,faces,colours,slots,charts):
    def tri(a,b,c,key):
        rgb,part,chart=key
        faces.append((a,b,c));colours.append(rgb);slots.append(part);charts.append(chart)
    def strip(a,b,key,reverse=False):
        for i in range(len(a)):
            j=(i+1)%len(a)
            if reverse:
                tri(a[i],b[j],a[j],key);tri(a[i],b[i],b[j],key)
            else:
                tri(a[i],a[j],b[j],key);tri(a[i],b[j],b[i],key)
    def ring(vertices):
        begin=len(coords);coords.extend(vertices);return list(range(begin,len(coords)))
    black=((.028,.033,.036),6,3)
    white=((.79,.74,.61),6,3)
    rim=((.67,.66,.59),2,2)
    hub=((.80,.80,.78),2,4)
    near=lod=='Near'
    shell=BVHTree.FromPolygons(coords,[f for f,p in zip(faces,slots) if p==7],all_triangles=True)
    def mounted(x,h,side,out):
        hit=shell.ray_cast(Vector((x,-3.*side,h)),Vector((0,side,0)),2.)[0]
        if hit is None: raise ValueError(f'Sedan fitting outside body at {x}, {h}')
        return (x,hit.y-side*out,h)
    def lens(x,h,w,r,side,key,profile,steps):
        last=None
        for size,raise_by in profile:
            contour=[mounted(x+w*size*cos(tau*i/steps),h+r*size*sin(tau*i/steps),side,raise_by) for i in range(steps)]
            loop=ring(contour)
            if last: strip(last,loop,rim,side<0)
            last=loop
        centre=ring([mounted(x,h,side,profile[-1][1]+.008)])[0]
        for i in range(steps):
            a,b=last[i],last[(i+1)%steps]
            tri(centre,a,b,key) if side>0 else tri(centre,b,a,key)
    for side in (-1,1):
        optic=((1.,.86,.60),4,5) if side>0 else ((.69,.026,.011),3,5)
        for x in (-.635,.635):
            lens(x,.667,.139,.108 if side>0 else .065,side,optic,[(1.,.009),(.91,.031),(.79,.026)],20 if near else 10)
    grille=((.030,.033,.036),6,3)
    lens(0.,.525,.45,.080,1,grille,[(1.,.007),(.955,.025),(.91,.018)],24 if near else 12)
    if near:
        for offset in (-.034,-.009,.019,.043):
            extent=.38 if abs(offset)<.025 else .29
            upper=ring([mounted(x,.525+offset,1,.035) for x in (-extent,-extent*.5,0,extent*.5,extent)])
            lower=ring([mounted(x,.518+offset,1,.036) for x in (-extent,-extent*.5,0,extent*.5,extent)])
            for i in range(4):
                tri(lower[i],lower[i+1],upper[i+1],rim);tri(lower[i],upper[i+1],upper[i],rim)
    count=28 if near else 12
    profile=[(.865,.298,black),(.889,.337,black),(.925,.350,black),(1.00,.345,black),
             (1.025,.300,black),(1.031,.269,black),(1.036,.222,white),(1.041,.207,black),
             (1.061,.202,rim),(1.079,.185,hub)]
    if not near: profile=[profile[i] for i in (0,2,4,5,6,8,9)]
    for sign in (-1,1):
        for axle in (-1.32,1.30):
            last=None
            for x,r,key in profile:
                loop=ring([(sign*x,axle+r*cos(tau*i/count),.35+r*sin(tau*i/count)) for i in range(count)])
                if last: strip(last,loop,key,sign<0)
                last=loop
            centre=ring([(sign*1.088,axle,.35)])[0]
            for i in range(count):
                a,b=last[i],last[(i+1)%count]
                tri(centre,a,b,hub) if sign>0 else tri(centre,b,a,hub)
    if not near: return
    # Wrap each backrest from shoulders to base. Both are visible through the clear canopy.
    upholstery=((.43,.15,.096),6,6)
    dash=((.052,.051,.046),6,3)
    def squab(y,stacks,finish):
        first=last=None
        for z,w,half,shift in stacks:
            contour=[]
            for i in range(16):
                a=tau*i/16
                squircle=lambda v:copysign(abs(v)**.42,v)
                contour.append((w*squircle(cos(a)),y+shift+half*squircle(sin(a)),z))
            loop=ring(contour)
            if last: strip(last,loop,finish)
            else: first=loop
            last=loop
        for i in range(1,len(loop)-1):
            tri(last[0],last[i],last[i+1],finish)
            tri(first[0],first[i+1],first[i],finish)
    for y in (.59,-.20):
        squab(y,[(.908,.62,.075,0),(.94,.66,.083,0),(1.14,.63,.056,.044),(1.165,.59,.041,.047)],upholstery)
    squab(-.77,[(.91,.66,.10,0),(.97,.69,.13,0),(1.006,.63,.10,.012)],dash)
    # Upright steering wheel with a thin real rim, in front of the driver.
    wheel=[]
    for i in range(16):
        a=tau*i/16
        wheel.append(ring([(-.36+(.132+.012*cos(tau*j/5))*cos(a),-.58+.012*sin(tau*j/5),
                           1.032+(.132+.012*cos(tau*j/5))*sin(a)) for j in range(5)]))
    for i in range(16):strip(wheel[i],wheel[(i+1)%16],dash)
