"""Metalwork and print fittings in surveyed metres, Y up."""
from math import cos, sin, pi, hypot
from stock import address, BRASS, JET
from roadkit.mesh import unit

# The model origin is the centre of the auditorium parcel in orbit-plan.js.
def rim(width,depth,r,steps):
    points=[]
    for corner,(cx,cz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(steps+1):
            a=(corner+i/steps)*pi/2; nx,nz=cos(a),sin(a)
            points.append((cx*(width/2-r)+r*nx,cz*(depth/2-r)+r*nz,nx,nz))
    return points

def trim(part, ring, levels, cx=0, cz=0):
    """Sections of rolled metal, sized from the same centreline, including curved returns."""
    for (offset,y,slot),(out,top,_) in zip(levels,levels[1:]):
        dy,dr=top-y,out-offset
        length=0.
        for a,b in zip(ring,ring[1:]+ring[:1]):
            span=hypot(b[0]-a[0],b[1]-a[1])
            def pos(q,dist,height):
                x,z,nx,nz=q
                return cx+x+nx*dist,height,cz+z+nz*dist
            normals=[unit((dy*q[2],-dr,dy*q[3])) for q in (a,b,b,a)]
            face=[pos(a,offset,y),pos(b,offset,y),pos(b,out,top),pos(a,out,top)]
            v0=-y if abs(dy)>abs(dr) else -offset
            v1=-top if abs(dy)>abs(dr) else -out
            u0,u1=length/1.1,(length+span)/1.1
            uv=[(u0,v0),(u1,v0),(u1,v1),(u0,v1)]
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
    elif side=='west': axis=(0,1);outward=(-1,0,0)
    else: axis=(0,-1);outward=(1,0,0)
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
