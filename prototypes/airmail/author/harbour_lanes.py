"""Bake wheel paths, gutter deposits, drain water and tram grooves on Harbour's roads."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

from harbour_weather import wheel_turn
from wear_transfers import PrintBed

RECORDS=Path(__file__).resolve().parents[1]/"game/records"


def corner_tyres(bed, wheels, path, width):
    for a,b,c in zip(path,path[1:],path[2:]):
        incoming,outgoing=b-a,c-b
        d0,d1=np.linalg.norm(incoming),np.linalg.norm(outgoing)
        if min(d0,d1)<3.:
            continue
        along,away=incoming/d0,outgoing/d1
        if abs(np.dot(along,away))>.96:
            continue
        approach=min(width*.85,d0*.40,d1*.40)
        for side in (-1,1):
            start=b-along*approach+np.array([-along[1],along[0]])*side*width*.235
            end=b+away*approach+np.array([-away[1],away[0]])*side*width*.235
            wheel_turn(bed,wheels,[start,start+along*approach*.65,end-away*approach*.65,end],
                       gauge=1.56,load=.87,contact=.28)


def asphalt_patch(bed, layer, centre, along, length, width, finish):
    # A gang saws out a rectangle. Its bitumen joint is still visible after rolling.
    normal=np.array([-along[1],along[0]])
    extent=.5*(abs(along)*length+abs(normal)*width)+.6
    window,x,z=bed.window(centre,extent)
    u,v=x*along[0]+z*along[1],x*normal[0]+z*normal[1]
    cut=np.maximum(abs(u)-length*.5,abs(v)-width*.5+.055*np.sin(u*2.9))
    fill=np.clip(.5-cut/bed.pitch,0.,1.)
    seam=np.maximum(0.,1.-abs(cut+.08)/(.14+bed.pitch*.5))
    np.maximum(layer[window],fill*(finish+.25*seam),out=layer[window])


def bake():
    office=json.loads((RECORDS/"office_precinct.json").read_text())
    plan=json.loads((RECORDS/"harbour_plan.json").read_text())
    x0,z0,x1,z1=plan["surveyBounds"]
    size=1536
    xs=x0+(np.arange(size,dtype="f")+.5)*(x1-x0)/size
    zs=z0+(np.arange(size,dtype="f")+.5)*(z1-z0)/size
    lanes=np.zeros((size,size,3),dtype="f")
    bed=PrintBed(xs,zs)
    rng=np.random.default_rng(395130)
    for road in office["roads"]:
        width=road["width"]
        corner_tyres(bed,lanes[:,:,0],np.array(road["path"],dtype=float),width)
        for (x,z),(end_x,end_z) in zip(road["path"],road["path"][1:]):
            dx,dz=end_x-x,end_z-z
            length=np.hypot(dx,dz)
            if length==0: continue
            half=width*.5
            a,b=np.searchsorted(xs,[min(x,end_x)-half,max(x,end_x)+half])
            c,d=np.searchsorted(zs,[min(z,end_z)-half,max(z,end_z)+half])
            if a==b or c==d: continue
            xx,zz=np.meshgrid(xs[a:b]-x,zs[c:d]-z)
            along=np.clip((xx*dx+zz*dz)/length,0,length)
            dist=np.hypot(xx-along*dx/length,zz-along*dz/length)
            # Two tyres per running lane. Slight lateral drift keeps wear aligned with traffic.
            centre=width*.235+.11*np.sin(along*.094)
            wheels=np.exp(-((abs(dist-centre)-.78)/.41)**2)
            gutter=np.exp(-((dist-half+.38)/.48)**2)*(.14+.04*np.sin(along*.14))
            patch=lanes[c:d,a:b]
            patch[:,:,0]=np.maximum(patch[:,:,0],wheels)
            patch[:,:,1]=np.maximum(patch[:,:,1],gutter)
            tangent=np.array([dx,dz])/length
            normal=np.array([-tangent[1],tangent[0]])
            if length>31.:
                pos=np.array([x,z])+tangent*(rng.uniform(.26,.72)*length)+normal*width*.245
                asphalt_patch(bed,lanes[:,:,2],pos,tangent,rng.uniform(4.8,12.),rng.uniform(2.0,3.4),.58)
            for side in (-1,1):
                at=rng.uniform(1.4,5.8)
                while at<length-1.:
                    pos=np.array([x,z])+tangent*at+side*(half-.43)*normal
                    bed.stamp(lanes[:,:,1],"silt",pos,(rng.uniform(2.2,5.6),rng.uniform(.92,1.65)),
                              np.arctan2(dz,dx),rng.uniform(.47,.88))
                    at+=rng.uniform(3.9,10.7)
    # The lower green range holds dry road dust. Only the inlet throat crosses into standing water.
    gutter=lanes[:,:,1]
    np.minimum(gutter,.70,out=gutter)
    x,z,w,d=office["plots"]["square"]
    window,xx,zz=bed.window((x+.22*w+1.38,z+d+.12),(2.4,1.25))
    pool=np.exp(-((xx/1.18)**2+(zz/.48)**2)**2)
    gutter[window]+=(1.-gutter[window])*pool
    asphalt_patch(bed,lanes[:,:,2],(x+.22*w+1.65,z+d+.45),np.array([1.,0.]),5.65,.76,.68)
    asphalt_patch(bed,lanes[:,:,2],(x+.42*w,z+d+8.92),np.array([1.,0.]),8.52,2.37,.61)
    xx,zz=np.meshgrid(xs,zs)
    tracks=np.exp(-((abs(zz-9.45)-.718)/.23)**2)
    tram_band=(abs(zz-9.45)<2.60)&(abs(xx+22.)<90.)
    lanes[:,:,2]=np.where(tram_band,tracks*np.clip(88.-abs(xx+22.),0.,1.),lanes[:,:,2])
    Image.fromarray(np.uint8(np.clip(lanes,0.,1.)*255.+.5)).save(RECORDS/"harbour_lane_wear.png",optimize=True)


if __name__=="__main__":
    bake()
