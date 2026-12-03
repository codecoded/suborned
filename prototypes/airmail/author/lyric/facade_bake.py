"""Bake sky access, diffuse interreflection and fixed practicals into separate linear channels."""
import json
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from harbour_irradiance import RECORDS, hemisphere, read_geometry, visibility
from frontage import PLAN
from light_charts import SIZE, PAD, ReceiverPart

# Diffuse reflectance of the theatre's two material libraries in daylight, in linear light.
PALACE=(.54,.69,.13,.07,.18,.82,.46,.19,.43,.38,.36,.25,.25,.25,.25,.14,.48,.55,.09,.18,.40)
FRONT=(.13,.21,.48,.53,.73,.08,.18,.20,.59,.40,.46,.44,.39,.37,.43,.12)
RAYS=48


def lamp_wash(points,normals,lights,scene):
    output=np.zeros(len(points),dtype='f')
    for kind,location,r,axis in lights:
        wall=kind=='wall'
        slot=kind in ('upslot','downslot')
        vertical=1. if kind=='upslot' else -1.
        normal=np.array([axis[0],0.,axis[1]] if wall else [0.,vertical,0.],dtype='f')
        mid=location+normal*r*(.10 if slot else (.60 if wall else .45))
        close=np.sum((points-mid)**2,axis=1)<(5.5 if wall else 3.7)**2
        if not close.any(): continue
        p,n=points[close],normals[close]
        light=np.zeros(len(p),dtype='f')
        across=np.array([axis[1],0.,-axis[0]],dtype='f')
        if wall:
            # Sample both flanks of the fluted half-cylinder as well as its forward face.
            samples=[location+r*(normal*.90*np.sin(a)+across*.90*np.cos(a)+[0.,h,0.])
                     for a in np.deg2rad([14.,50.,90.,130.,166.]) for h in (-1.13,.0,1.13)]
        elif slot:
            samples=[mid+across*s*r for s in (-.88,-.44,0.,.44,.88)]
        else:
            # Light that reaches the mounting sheet leaves the exposed reeded perimeter of the bowl.
            samples=[mid+np.array([np.cos(a)*r*.93,0.,np.sin(a)*r*.93],dtype='f')
                     for a in np.arange(8)*np.pi/4.]
        for end in samples:
            delta=end-p
            d2=(delta*delta).sum(1)
            distance=np.sqrt(np.maximum(d2,1e-6))
            direction=delta/distance[:,None]
            cos_receiver=np.maximum(0.,(direction*n).sum(1))
            facing=cos_receiver>.001
            if not facing.any(): continue
            hit=scene.run(p[facing],direction[facing].astype('f'),query='DISTANCE')
            clear=hit>=distance[facing]-r*.55
            # The caps shield the ends of the wall lamp; its fluted sides give the grazing pool a soft edge.
            if wall:
                emission=.50+.50*np.sqrt(np.maximum(0.,1.-direction[facing,1]**2))
            elif kind=='bowl':
                # The fluted perimeter also throws light sideways onto its satin mounting sheet.
                emission=.28+.72*np.maximum(0.,direction[facing,1])
            else:
                emission=np.maximum(0.,-vertical*direction[facing,1])
            light[facing]+=clear*cos_receiver[facing]*emission/(.11+d2[facing])
        output[close]+=light/len(samples)*(r/.15)**2*(2.3 if slot else (1.08 if wall else .95))
    return output


def transport(points,normals,scene,diffuse,lamps,sunward):
    step=np.arange(RAYS,dtype='f')+.5
    basis=hemisphere(step/RAYS,step*2.39996323)
    output=np.empty((len(points),3),dtype='f')
    for at in range(0,len(points),2048):
        n=normals[at:at+2048]
        p=points[at:at+len(n)]+n*.023
        tangent=np.cross(n,np.where((abs(n[:,1])<.9)[:,None],[0.,1.,0.],[0.,0.,1.])).astype('f')
        tangent/=np.maximum(np.linalg.norm(tangent,axis=1,keepdims=True),1e-6)
        d=(tangent[:,None]*basis[:,:1]+n[:,None]*basis[:,1:2]+np.cross(n,tangent)[:,None]*basis[:,2:]).reshape(-1,3)
        src=np.repeat(p,RAYS,axis=0)
        hit=scene.run(src,d,output=1)
        distance=hit['tfar']
        # Two radii retain the moulding contact and the broader penumbra of an arcade.
        free=.68*np.clip(distance/2.8,0.,1.)+.32*np.clip(distance/.40,0.,1.)
        bounced=np.zeros(len(d),dtype='f')
        near=(hit['primID']>=0)&(distance<22.)
        if near.any():
            normal=hit['Ng'][near].copy()
            normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-7)
            normal*=np.where(np.sum(normal*d[near],axis=1)>0.,-1.,1.)[:,None]
            sample=src[near]+d[near]*distance[near,None]+normal*.035
            angle=np.maximum(normal@sunward,0.)
            toward=angle>.001
            sun=np.zeros(len(angle),dtype='f')
            if toward.any():
                sun[toward]=visibility(scene,sample[toward],np.broadcast_to(sunward,(toward.sum(),3)).copy())
            reflectance=diffuse[hit['primID'][near]] @ np.array([.22,.69,.09],dtype='f')
            bounced[near]=reflectance*(.08+.18*np.maximum(normal[:,1],0.)+1.35*angle*sun)
        artificial=lamp_wash(p,n,lamps,scene)
        output[at:at+len(n),0]=free.reshape(-1,RAYS).mean(1)
        output[at:at+len(n),1]=np.sqrt(np.clip(bounced.reshape(-1,RAYS).mean(1),0.,1.))
        output[at:at+len(n),2]=artificial/(1.+artificial)
    return output


def bake(city,parts,charts,destination):
    x,z,w,d=PLAN['parcel']
    centre=np.array([x+w/2,0.,z+d/2],dtype='f')
    added=[]
    lights=[]
    for part in parts:
        if not isinstance(part,ReceiverPart) or not part.name.endswith('Near'): continue
        vertices=np.asarray(part.vertices,dtype='f')
        ids=np.asarray(part.indices).reshape(-1,3)
        xyz=vertices[:,:3]+centre
        tag=(vertices[ids[:,0],8]*16.).astype(int)
        stock=np.asarray(FRONT if part.name.startswith('Marquee') else PALACE,dtype='f')
        diffuse=np.repeat(stock[tag,None],3,axis=1)
        added.append((xyz[ids],diffuse))
        lights.extend((kind,centre+np.asarray(pos,dtype='f'),r,axis) for kind,pos,r,axis in part.lamps)
    recipe=json.loads((RECORDS/'harbour_floor_light.json').read_text())
    (scene,world_mesh),_,albedo,_=read_geometry(city,recipe,added)
    sun=recipe['sun']
    pitch,yaw=np.deg2rad([sun['elevation'],sun['heading']])
    sunward=np.array([np.cos(pitch)*np.sin(yaw),np.sin(pitch),np.cos(pitch)*np.cos(yaw)],dtype='f')
    points=[]; normals=[]
    for c in charts:
        w,h=c.pixels
        yy,xx=np.mgrid[:h,:w]
        # Sample just within each surface at the edge, avoiding the coplanar neighbour's winding.
        uu=np.clip(xx.ravel()/(w-1),.003,.997)*c.size[0]
        vv=np.clip(yy.ravel()/(h-1),.003,.997)*c.size[1]
        points.append((centre+c.origin+uu[:,None]*c.u+vv[:,None]*c.v).astype('f'))
        normals.append(np.broadcast_to(c.normal,(w*h,3)).astype('f'))
    data=transport(np.concatenate(points),np.concatenate(normals),scene,albedo,lights,sunward)
    sheet=np.zeros((SIZE,SIZE,3),dtype=np.uint8)
    sheet[:,:,0]=255
    count=0
    for c in charts:
        w,h=c.pixels;x,y=c.xy
        tile=data[count:count+w*h].reshape(h,w,3)
        count+=w*h
        tile=gaussian_filter(tile,(.65,.65,0),mode='nearest')
        tile[:,:,2]=gaussian_filter(tile[:,:,2],.70,mode='nearest')
        colour=np.uint8(np.round(np.clip(tile,0,1)*255))
        sheet[y:y+h+2*PAD,x:x+w+2*PAD]=np.pad(colour,((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
    Image.fromarray(sheet).save(destination,optimize=True)
    print(f'{len(charts)} light charts, {count:,} receiving texels, {len(lights)} fixed lamps, {RAYS} rays per texel',flush=True)
    from porch_bake import bake_porch
    bake_porch(city,scene,albedo,sunward,transport)
