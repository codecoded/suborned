# /// script
# dependencies = ["numpy"]
# ///
"""Build three single-surface Harbour landmarks from the AtomicAge and Blocks paintings."""
from math import cos, sin, tau, pi
from pathlib import Path
import numpy as np
from mesh import Part, write_glb, PEARL, GLASS, ENAMEL, STEEL, WARM, ROSE, BEZEL, OPAL

def shell(p,x,z,levels,sides=24):
    """A tiered elliptical volume. Each level supplies the finish above its cornice."""
    for (rx,rz,y,kind),(nx,nz,top,_) in zip(levels,levels[1:]):
        for j in range(sides):
            a,b=tau*j/sides,tau*(j+1)/sides
            def point(r,s,h,t):return (x+r*cos(t),h,z+s*sin(t))
            q=[point(rx,rz,y,a),point(rx,rz,y,b),point(nx,nz,top,b),point(nx,nz,top,a)]
            if nx==0:q=q[:3]
            outward=((top-y)*cos((a+b)/2),(rx-nx+rz-nz)/2,(top-y)*sin((a+b)/2))
            p.face(q,kind,outward=outward)

def collar(p,x,z,rx,rz,y,depth,kind):
    shell(p,x,z,[(rx*.94,rz*.94,y,kind),(rx,rz,y+depth*.24,kind),
                 (rx,rz,y+depth*.78,kind),(rx*.92,rz*.92,y+depth,kind)])

def strut(p,a,b,r,kind,sides=6):
    a,b=np.asarray(a),np.asarray(b)
    v=b-a
    side=np.cross(v,[0.,1.,0.] if abs(v[1])<.99*np.linalg.norm(v) else [1.,0.,0.])
    side=side/np.linalg.norm(side)*r
    other=np.cross(v,side)/np.linalg.norm(v)
    ring=[side*cos(j*tau/sides)+other*sin(j*tau/sides) for j in range(sides)]
    for j,n in enumerate(ring):
        m=ring[(j+1)%sides]
        p.face([a+n,a+m,b+m,b+n],kind,outward=n+m)

def fins(p,x,z,rx,rz,y,crown,count,width,depth):
    for j in range(count):
        a=tau*j/count
        radial=np.array([cos(a),0.,sin(a)])
        across=np.array([-sin(a),0.,cos(a)])
        def tier(h,w,d):
            o=np.array([x+rx*cos(a),h,z+rz*sin(a)])
            return [o+across*t*w+radial*k*d for t,k in [(-1,-.38),(-1,.64),(-.44,1),(.44,1),(1,.64),(1,-.38)]]
        bottom=tier(y,width,depth)
        top=tier(crown-5,width,depth*.9)
        tip=tier(crown,width*.43,depth*.39)
        for low,high in [(bottom,top),(top,tip)]:
            for k in range(5):
                p.face([low[k],low[k+1],high[k+1],high[k]],WARM if k==2 and j%2==0 else PEARL,
                       outward=radial+(k-2)*.8*across)
        p.face(tip,PEARL,outward=(0,1,0))

def halo(p,x,z,y,r):
    # A through-ring with visible daylight and triangulated struts, like the power-spire plate.
    for rr,yy,th in [(r,y, .80),(.89*r,y-2.5,.58),(r*.57,y-3.1,.67)]:
        shell(p,x,z,[(rr-th,rr-th,yy-th,WARM),(rr+th,rr+th,yy-th,WARM),
                     (rr+th,rr+th,yy+th,WARM),(rr-th,rr-th,yy+th,WARM),(rr-th,rr-th,yy-th,WARM)],40)
    for i in range(16):
        a=i*tau/16
        b=a+pi/16
        strut(p,(x+r*.57*cos(b),y-3.1,z+r*.57*sin(b)),(x+r*cos(a),y,z+r*sin(a)),.24,WARM)
        if i%2==0:
            strut(p,(x+2.1*cos(b),y-10,z+2.1*sin(b)),(x+r*.89*cos(b),y-2.5,z+r*.89*sin(b)),.36,STEEL)

def power():
    p=Part('PowerSpire')
    shell(p,0,0,[(19,16,0,PEARL),(19,16,6,GLASS),(18,15,17,PEARL),(13,12,20,GLASS),
                   (12,11,63,PEARL),(10,9,68,GLASS),(9,8,128,PEARL),(7,6,135,GLASS),
                   (6,5,150,WARM),(3.8,3.8,154,PEARL),(2,2,165,WARM),(.7,.7,172,WARM),(0,0,181,PEARL)])
    fins(p,0,0,10,9,15,133,10,1.15,2.6)
    fins(p,0,0,6.1,5.6,69,153,8,.70,1.5)
    for x,z,top in [(-12,1,81),(12,-1,95),(1,-10,60)]:
        shell(p,x,z,[(6,5,0,PEARL),(6,5,22,GLASS),(4.8,4.5,top-4,PEARL),(4,3.8,top,STEEL),(0,0,top+.3,PEARL)],16)
        fins(p,x,z,5,4.6,12,top-2,6,.64,1.5)
    halo(p,0,0,162,15.6)
    return p

def hotel():
    p=Part('StarlightHotel')
    for x,z,rx,rz,top in [(-13,1,10,9,47),(12,-.6,11,9,63),(0,0,12,10,99)]:
        shell(p,x,z,[(rx+1,rz+1,0,PEARL),(rx+1,rz+1,7,GLASS),(rx,rz,top-4,PEARL),
                       (rx*.86,rz*.86,top,PEARL),(0,0,top+.2,PEARL)])
        for y in range(12,top-5,10): collar(p,x,z,rx+.9,rz+.9,y,1.4,PEARL)
    fins(p,0,0,9,8,39,106,8,1.22,2.1)
    shell(p,0,0,[(6,6,95,GLASS),(5,5,110,WARM),(8,8,112,PEARL),
                   (15.5,15.5,114,WARM),(17,17,115,GLASS),(16.2,16.2,119,PEARL),
                   (14.5,14.5,120,ENAMEL),(10,10,121.8,WARM),(4,4,122.8,GLASS),
                   (3.4,3.4,124,PEARL),(.65,.65,125,WARM),(0,0,133,WARM)],36)
    for j in range(10):
        a=tau*j/10
        strut(p,(4*cos(a),108,4*sin(a)),(13.7*cos(a),114.5,13.7*sin(a)),.42,WARM)
    return p

def observatory():
    p=Part('HarbourObservatory')
    for x,z,r,h in [(-12,2,8,108),(11,1,8,124),(0,-2,10,167)]:
        shell(p,x,z,[(r+2,r+1,0,PEARL),(r+2,r+1,12,GLASS),(r,r,37,PEARL),
                       (r*.87,r*.87,42,GLASS),(r*.84,r*.84,h-13,ROSE),(r*.68,r*.68,h-9,PEARL),
                       (r*.60,r*.6,h-4,WARM),(r*.41,r*.41,h,ENAMEL),(0,0,h+7,PEARL)],20)
        fins(p,x,z,r*.89,r*.89,21,h-8,8,.85,1.65)
    for j in range(3):
        a=j*pi/3
        u=np.array([cos(a),0.,sin(a)])
        v=np.array([-sin(a)*.43,.903,cos(a)*.43])
        def point(t):return np.array([0,181,-2])+10.5*cos(t)*u+10.5*sin(t)*v
        for k in range(32):strut(p,point(k*tau/32),point((k+1)*tau/32),.40,WARM,5)
    p.turn(0,-2,[(0,172,STEEL),(2.2,176,WARM),(3.55,179.4,WARM),(3.7,181,WARM),(3.2,183.2,WARM),(1.8,184.2,WARM),(0,184.9,WARM)],20)
    return p

if __name__=='__main__':
    destination=Path(__file__).resolve().parents[2]/'game/records/flagships.glb'
    models=[power(),hotel(),observatory()]
    write_glb(destination,models)
    print([(model.name,len(model.indices)//3) for model in models])
