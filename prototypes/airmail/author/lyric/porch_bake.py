"""Project the public Records porch onto two depth-registered irradiance charts."""
import json
import struct
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from harbour_irradiance import RECORDS


def bowl_lights(city,origin):
    vertices=[]
    with city.open('rb') as stream:
        def size(): return struct.unpack('<I',stream.read(4))[0]
        def take(): return stream.read(size())
        for _ in range(size()):
            name=take().decode()
            xyz=take()
            for _ in range(4):stream.seek(size(),1)
            if not name.startswith('opal__records__'):continue
            p=np.frombuffer(xyz,dtype='<f4').reshape(-1,3)-origin
            select=(abs(p[:,2]-2.25)<.3)&(abs(p[:,1]-3.79)<.36)&(abs(p[:,0])<5.)
            vertices.extend(p[select])
    p=np.asarray(vertices)
    ordered=p[np.argsort(p[:,0])]
    groups=np.split(ordered,np.flatnonzero(np.diff(ordered[:,0])>.6)+1)
    if len(groups)!=5: raise ValueError('Public porch bake could not resolve the five opal ceiling bowls')
    lights=[]
    for pts in groups:
        a,b=pts.min(0),pts.max(0)
        centre=np.array([(a[0]+b[0])/2,b[1],(a[2]+b[2])/2],dtype='f')
        lights.append(('bowl',origin+centre,(b[0]-a[0])/2,(0.,1.)))
    return lights


def bake_porch(city,scene,albedo,sunward,transport):
    plan=json.loads((RECORDS/'harbour_plan.json').read_text())
    site=json.loads((RECORDS/'entrance_fittings.json').read_text())['records']
    r=next(m['rect'] for m in plan['masses'] if m['id']=='records')
    origin=np.array([r[0]+r[2]/2,plan['terraces'][site['terrace']]['h'],r[1]+r[3]],dtype='f')+np.asarray(site['offset'],dtype='f')
    lights=bowl_lights(city,origin)
    for kind,x,y,z,scale,*_ in site['fixtures']:
        if kind=='lantern':
            lights.append(('wall',origin+np.array([x,y,z+.18*scale],dtype='f'),.16*scale,(0.,1.)))
    # 4.7 cm per texel across the canopy. The street chart stores the depth of the visible wall.
    w,h=256,96
    yy,xx=np.mgrid[:h,:w]
    u=((xx.ravel()+.5)/w-.5)*12.
    v=(yy.ravel()+.5)/h
    result=[]
    for ceiling in (True,False):
        points=origin+np.stack((u,np.full_like(u,3.79) if ceiling else v*3.78,
                                -1.19+v*4.57 if ceiling else np.full_like(u,3.55)),axis=1).astype('f')
        if ceiling:
            normals=np.broadcast_to([0.,-1.,0.],points.shape).astype('f')
            valid=np.ones(len(points),dtype=bool)
            # The unused depth channel under the ceiling carries its pressed, rounded brass panels.
            # Five 2.10 m bays run from the rear return out to the original bowl centres.
            dx=abs((u+1.05)%2.10-1.05)-.81
            dz=abs(v*4.57-1.19-1.12)-1.63
            edge=np.hypot(dx.clip(0,None),dz.clip(0,None))+np.minimum(np.maximum(dx,dz),0.)-.10
            rebate=-.40*np.exp(-(edge/.033)**2)+.20*np.exp(-((edge+.063)/.043)**2)
            depth=.5+np.where(abs(u)<5.24,rebate,0.)
        else:
            ray=np.broadcast_to([0.,0.,-1.],points.shape).astype('f')
            hit=scene.run(points,ray,output=1)
            valid=(hit['primID']>=0)&(hit['tfar']<7.8)
            depth=hit['tfar'].clip(0,8)/8
            normals=hit['Ng'][valid].copy()
            normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-7)
            normals*=np.where(normals[:,2:3]<0,-1,1)
            points=points+ray*(8*depth[:,None])
        rgba=np.zeros((len(points),4),dtype='f')
        rgba[:,0]=1.;rgba[:,3]=depth
        rgba[valid,:3]=transport(points[valid],normals,scene,albedo,lights,sunward)
        layer=rgba.reshape(h,w,4)
        layer[:,:,:3]=gaussian_filter(layer[:,:,:3],(.6,.6,0),mode='nearest')
        result.append(layer)
    # Guard rows separate the two charts. Power-of-two page with 128 rows per chart.
    page=np.concatenate([np.pad(a,((16,16),(0,0),(0,0)),mode='edge') for a in result])
    Image.fromarray(np.uint8(np.rint(page.clip(0.,1.)*255))).save(RECORDS/'records_porch_light.png',optimize=True)
