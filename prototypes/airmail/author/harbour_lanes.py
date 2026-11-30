"""Bake wheel paths, gutter moisture and tram grooves from the twenty Harbour road centrelines."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

RECORDS=Path(__file__).resolve().parents[1]/"game/records"


def bake():
    office=json.loads((RECORDS/"office_precinct.json").read_text())
    plan=json.loads((RECORDS/"harbour_plan.json").read_text())
    x0,z0,x1,z1=plan["surveyBounds"]
    size=1536
    xs=x0+(np.arange(size,dtype="f")+.5)*(x1-x0)/size
    zs=z0+(np.arange(size,dtype="f")+.5)*(z1-z0)/size
    lanes=np.zeros((size,size,3),dtype="f")
    for road in office["roads"]:
        width=road["width"]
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
            gutter=np.exp(-((dist-half+.38)/.41)**2)*(.68+.22*np.sin(along*.14)+.10*np.cos(along*.31))
            patch=lanes[c:d,a:b]
            patch[:,:,0]=np.maximum(patch[:,:,0],wheels)
            patch[:,:,1]=np.maximum(patch[:,:,1],gutter)
    xx,zz=np.meshgrid(xs,zs)
    tracks=np.exp(-((abs(zz-9.45)-.718)/.23)**2)
    lanes[:,:,2]=tracks*np.clip(88.-abs(xx+22.),0.,1.)
    Image.fromarray(np.uint8(np.clip(lanes,0.,1.)*255.+.5)).save(RECORDS/"harbour_lane_wear.png",optimize=True)


if __name__=="__main__":
    bake()
