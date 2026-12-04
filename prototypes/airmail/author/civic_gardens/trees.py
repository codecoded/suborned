"""Lateral scaffold limbs hold independent overlapping sprays and open crown windows."""
import json,struct
from math import cos,sin,pi,tau
from random import Random
import numpy as np
from forms import V,unit,tube,spray,foot
from stock import GAME,uv,PALM


def direction(a):
    return V([cos(a),0.,sin(a)])


def foliage(p, root, angle, size, lift, r, height):
    side=direction(angle+pi/2)
    forward=direction(angle)
    normal=unit(forward*.84+V([0.,.71,0.]))
    tip=root+forward*size+V([0.,lift,0.])
    spray(p,root,tip,side,size*r.uniform(.58,.89),size*.18,
          "carob" if r.random()<.78 else "shoot",int(np.clip(6+(height-4)*2+r.uniform(-2,3),1,14)),normal)


def carob(p, seed, raised=False):
    r=Random(seed)
    h=foot(p,raised)
    base=V([0.,h,0.])
    spine=base+np.array([(0,-.065,0),(.02,.24,.02),(.13,.98,-.03),(.23,1.74,-.05),
                         (.07,2.43,.13),(-.24,3.15,.22),(-.18,3.72,.12),(.08,4.26,.09)])
    if seed%2:spine[:,0]*=-1
    tube(p,spine,[.32,.265,.213,.188,.158,.115,.082,.028],10,root=True)
    # Three buried shoulders blend the lower stem into the exposed earth.
    for a in (.12,2.41,4.53):
        d=direction(a+seed*.13)
        tube(p,[base+V([0,.26,0]),base+d*.17+V([0,.08,0]),base+d*.32-V([0,.01,0])],[.115,.095,.032],6)
    for j in range(7):
        a=j*2.395+r.uniform(-.22,.22)
        d=direction(a); across=direction(a+pi/2)
        trunk=spine[3+j//2]
        span=(2.34-.12*j)*r.uniform(.88,1.18)
        elbow=trunk+d*(span*.47)+across*r.uniform(-.32,.32)+V([0,.80+.12*r.random(),0])
        end=elbow+d*(span*.53)+across*r.uniform(-.36,.36)+V([0,.56+.47*r.random(),0])
        tube(p,[trunk,elbow,end],[.137-.008*j,.086,.045],7)
        for k,off in enumerate((-.88,.06,.86)):
            ang=a+off+r.uniform(-.15,.15)
            start=elbow*.27+end*.73 if k!=1 else end
            mid=start+direction(ang)*r.uniform(.34,.65)+V([0,r.uniform(.18,.48),0])
            tip=mid+direction(ang+.20)*r.uniform(.28,.59)+V([0,r.uniform(.02,.34),0])
            tube(p,[start,mid,tip],[.048,.031,.012],5)
            for l,twist in enumerate((-.76,.1,.86)):
                s=r.uniform(.98,1.45)
                at=tip if l==1 else mid+.35*(tip-mid)
                lift=r.uniform(-.26,.37) if l==0 and j%3!=2 else r.uniform(.47,.99)
                foliage(p,at,ang+twist,s,lift,r,at[1])
            if k==1:
                foliage(p,mid,ang+pi*.66,r.uniform(.70,.94),1.20,r,mid[1]+.6)
    for j in range(7):
        a=j*2.37
        start=spine[-1]
        tip=start+direction(a)*r.uniform(.47,.83)+V([0,r.uniform(.55,1.02),0])
        tube(p,[start,tip],[.033,.012],4)
        foliage(p,tip,a,1.08,.66,r,tip[1])


def coconut(p):
    """Carry the October kit's actual model and UVs into the shared town atlas."""
    foot(p,False)
    raw=(GAME/'assets/palm.glb').read_bytes()
    size=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+size]);data=raw[28+size:]
    def arrays(index):
        a=doc['accessors'][index];v=doc['bufferViews'][a['bufferView']]
        n={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
        dtype={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        stride=v.get('byteStride',n*np.dtype(dtype).itemsize)
        return np.ndarray((a['count'],n),dtype,buffer=data,offset=v.get('byteOffset',0)+a.get('byteOffset',0),
                          strides=(stride,np.dtype(dtype).itemsize))
    for mesh in doc['meshes']:
        for item in mesh['primitives']:
            at=item['attributes']
            pos,normal,tex=[arrays(at[k]) for k in ('POSITION','NORMAL','TEXCOORD_0')]
            for a,b,c in arrays(item['indices']).reshape(-1,3):
                ids=(a,b,c)
                p.face([pos[k] for k in ids],PALM,[uv("palm",*tex[k]) for k in ids],normals=[normal[k] for k in ids])
