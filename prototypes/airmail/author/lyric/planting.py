"""Three pruned street trees. Forked trunks and bent sprays share one small cutout from Harbour's art kit."""
from math import cos, sin, pi
from random import Random
from roadkit.mesh import unit
from metalwork import rim, trim, cap
from stock import WALNUT, IVORY, BRASS, JET
from frontage import PLAN

def branch(p,a,b,start,end,segments):
    axis=unit(tuple(u-v for v,u in zip(a,b)))
    right=unit((axis[1],-axis[0],0))
    up=(axis[1]*right[2]-axis[2]*right[1], axis[2]*right[0]-axis[0]*right[2],axis[0]*right[1]-axis[1]*right[0])
    def side(i):
        t=2*pi*i/segments
        return tuple(right[j]*cos(t)+up[j]*sin(t) for j in range(3))
    for i in range(segments):
        n,m=side(i),side(i+1)
        pts=[tuple(c[j]+r*d[j] for j in range(3)) for c,r,d in [(a,start,n),(a,start,m),(b,end,m),(b,end,n)]]
        p.face(pts,WALNUT,outward=n,normals=[n,m,m,n])

def bough(p,leaves,x,y,z,size,theta,rng,near):
    # Bent sprays give volume in an orbit; the top and bottom silhouettes come from the cutout.
    for k in range(3 if near else 2):
        angle=theta+k*pi/(3 if near else 2)
        dx,dz=cos(angle),sin(angle)
        n=(-dz,0,dx)
        pts=[]; normals=[]
        for row in range(3):
            for col in range(3):
                u=col-1;v=row-1
                bulge=(1.-abs(u))*.28+(1.-abs(v))*.18
                pts.append((x+size*(u*dx+n[0]*bulge),y+size*(v*.82+.09*(1.-abs(u))),
                            z+size*(u*dz+n[2]*bulge)))
                normals.append(unit((n[0]*.60+u*dx*.47,.58+v*.19,n[2]*.60+u*dz*.47)))
        variant=rng.randrange(4)
        for row in range(2):
            for col in range(2):
                ids=[row*3+col,row*3+col+1,(row+1)*3+col+1,(row+1)*3+col]
                uv=[((i%3)/2,1-(i//3)/2) for i in ids]
                leaves.face([pts[i] for i in ids],0,uv,n,signal=variant,normals=[normals[i] for i in ids])

def trees(p,leaves,near):
    left,back,w,d=PLAN['parcel']
    for i,(px,pz,base,s) in enumerate(PLAN['trees']):
        x,z=px-left-w/2,pz-back-d/2
        if i==0:
            foot=rim(1.69,1.69,.68,5 if near else 2)
            trim(p,foot,[(0,0,JET),(.04,.08,IVORY),(.02,.47,IVORY),(.06,.52,BRASS),(-.14,.54,JET)],x,z)
            cap(p,foot,-.13,.51,JET,x,z)
        def pos(dx,dy,dz):return(x+dx*s,base+dy*s,z+dz*s)
        crotch=pos(.12,2.12,-.05)
        branch(p,pos(0,.29,0),crotch,.147*s,.105*s,7 if near else 5)
        for j in range(7):
            a=j*2.4+i*1.17
            mid=pos(.73*cos(a),2.80+.13*(j%2),.73*sin(a))
            radial=1.15+.26*(j%2)
            tip=pos(radial*cos(a+.09),3.50+.35*(j%3),radial*sin(a+.09))
            if near:
                branch(p,crotch,mid,.081*s,.058*s,5)
                branch(p,mid,tip,.058*s,.022*s,5)
            else:
                branch(p,crotch,tip,.085*s,.025*s,4)
            rng=Random(179*i+43*j)
            bough(p,leaves,*tip,(1.05+.18*rng.random())*s,a,rng,near)
        bough(p,leaves,*pos(.10,4.54,0),1.21*s,i,Random(119+i),near)
