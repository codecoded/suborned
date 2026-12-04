"""Branch sections, curved foliage sprays and rolled civic containers in metres."""
from math import cos, sin, tau, pi, floor
import numpy as np
from stock import uv, WOOD, LEAF, BRONZE, SOIL, ENAMEL, STONE

V=np.array


def unit(a):
    return a / max(float(np.linalg.norm(a)),.00001)


def tube(p, path, radii, sides=8, tile="bark", slot=WOOD, root=False):
    path=np.asarray(path,dtype=float)
    lengths=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
    pitch=1.18 if tile=="bark" else max(.25,lengths[-1]+.01)
    stops=np.unique(np.r_[lengths,np.arange(pitch,lengths[-1]-.0001,pitch)])
    points=np.array([np.interp(stops,lengths,path[:,k]) for k in range(3)]).T
    rings=[]; norms=[]
    for i,(point,distance) in enumerate(zip(points,stops)):
        axis=unit(points[min(i+1,len(points)-1)]-points[max(i-1,0)])
        if i==0:
            ref=V([0.,0.,1.]) if abs(axis[2])<.85 else V([1.,0.,0.])
            tangent=unit(np.cross(axis,ref))
        else:
            tangent=unit(tangent-axis*np.dot(axis,tangent))
        cross=unit(np.cross(axis,tangent))
        radius=np.interp(distance,lengths,radii)
        normals=[tangent*cos(tau*k/sides)+cross*sin(tau*k/sides) for k in range(sides)]
        rings.append([point+radius*n*(1.+(.22*max(0.,1-distance/.90) if root else .035)*sin(k*2.40+.3)) for k,n in enumerate(normals)])
        norms.append(normals)
    for i in range(len(stops)-1):
        loop=floor((stops[i]+stops[i+1])*.5/pitch)
        va,vb=[1.-(d/pitch-loop) for d in stops[i:i+2]]
        for j in range(sides):
            k=(j+1)%sides
            p.face([rings[i][j],rings[i][k],rings[i+1][k],rings[i+1][j]],slot,
                   [uv(tile,u,v) for u,v in [(j/sides,va),((j+1)/sides,va),((j+1)/sides,vb),(j/sides,vb)]],
                   outward=norms[i][j]+norms[i][k],normals=[norms[i][j],norms[i][k],norms[i+1][k],norms[i+1][j]])


def spray(p, base, tip, side, radius, bow, tile, shade, normal):
    """Clip empty corners of the photograph and fold its midrib through space."""
    base,tip,side,normal=map(lambda a:np.asarray(a,dtype=float),(base,tip,side,normal))
    hanging=tile in ("jasmine","fern")
    limits=[(0,.83),(.42,1.),(1.,.52)] if hanging else [(0,.24),(.52,1.),(1.,.76)]
    rows=[]
    for t,w in limits:
        row=[]
        for s in (-w,0.,w):
            mid=sin(pi*t)
            pos=base+(tip-base)*t+side*s*radius+normal*bow*mid*(1.-.6*abs(s))
            if hanging: pos[1]+=.27*mid
            n=unit(normal+side*s*.33+V([0.,.15*mid,0.]))
            row.append((pos,uv(tile,(s+1.)*.5,t if hanging else 1.-t),n))
        rows.append(row)
    for a,b in zip(rows,rows[1:]):
        for i in (0,1):
            face=[a[i],a[i+1],b[i+1],b[i]]
            p.face([v[0] for v in face],LEAF,[v[1] for v in face],normal,signal=shade,normals=[v[2] for v in face])


def vessel(p, path, shape):
    """Loft a rounded perimeter. Consecutive profile rows define the metal hems."""
    for (a,y,tile,slot),(b,z,_,_) in zip(shape,shape[1:]):
        for i,(cx,cz,nx,nz) in enumerate(path):
            dx,dz,mx,mz=path[(i+1)%len(path)]
            face=[(cx+nx*a,y,cz+nz*a),(dx+mx*a,y,dz+mz*a),
                  (dx+mx*b,z,dz+mz*b),(cx+nx*b,z,cz+nz*b)]
            p.face(face,slot,[uv(tile,u,v) for u,v in ((0,1),(1,1),(1,0),(0,0))],
                   outward=((z-y)*(nx+mx),2*(a-b),(z-y)*(nz+mz)))
    r,h,_,_=shape[-1]
    ring=[(x+n*r,h,z+m*r) for x,z,n,m in path]
    w=max(x for x,y,z in ring)-min(x for x,y,z in ring)
    d=max(z for x,y,z in ring)-min(z for x,y,z in ring)
    centre=(0,h,0)
    for i,v in enumerate(ring):
        pts=[centre,v,ring[(i+1)%len(ring)]]
        p.face(pts,SOIL,[uv("soil",.5+x/w,.5+z/d) for x,_,z in pts],outward=(0,1,0))


def circle(n):
    return [(0,0,cos(tau*i/n),sin(tau*i/n)) for i in range(n)]


def foot(p, raised):
    if raised:
        vessel(p,circle(24),[(.68,-.03,"limestone",STONE),(.79,.13,"enamel",ENAMEL),
               (.86,.48,"bronze",BRONZE),(.87,.53,"enamel",ENAMEL),(.85,.575,"enamel",ENAMEL),(.74,.575,"bronze",BRONZE),(.73,.525,"soil",SOIL)])
        return .52
    vessel(p,circle(32),[(.91,-.024,"soil",SOIL),(.91,.012,"bronze",BRONZE),
           (.88,.017,"bronze",BRONZE),(.85,.010,"soil",SOIL),(.36,.008,"bronze",BRONZE),(.34,.006,"soil",SOIL)])
    # Curved cast ribs span the dark soil between the outer ring and trunk.
    for i in range(20):
        a=tau*i/20
        points=[(r*cos(a+t),.016,r*sin(a+t)) for r,t in ((.35,-.02),(.85,.17),(.85,.209),(.35,.105))]
        p.face(points,BRONZE,[uv("bronze",u,v) for u,v in ((0,1),(1,1),(1,0),(0,0))],outward=(0,1,0))
    return .018
