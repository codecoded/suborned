"""Lay the four outer forecourts around their actual pools, approaches and arcades."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

from harbour_weather import district_wear
from wear_transfers import PrintBed

RECORDS = Path(__file__).resolve().parents[1]/"game/records"
SIZE, PAD = 768, 4


def stroke(distance, half_width, pixel):
    return np.clip(.5+(half_width-abs(distance))/pixel,0,1)


def line(x,z,a,b):
    dx,dz=b[0]-a[0],b[1]-a[1]
    t=np.clip(((x-a[0])*dx+(z-a[1])*dz)/(dx*dx+dz*dz),0,1)
    return np.hypot(x-a[0]-t*dx,z-a[1]-t*dz)


def bake():
    plan=json.loads((RECORDS/"harbour_plan.json").read_text())
    places={p["name"]:(p["at"]["x"],p["at"]["z"]) for q in plan["quarters"] for p in q["places"]}
    atlas=np.zeros((SIZE*2,SIZE*2,3),dtype="uint8")
    for i,region in enumerate(plan["regions"][1:]):
        x0,z0,w,d=region["bounds"]
        u=(np.arange(SIZE-2*PAD,dtype="f")+.5)/(SIZE-2*PAD)
        x,z=np.meshgrid(x0+u*w,z0+u*d)
        px=max(w,d)/(SIZE-2*PAD)
        damp=np.zeros_like(x)
        if region["id"]=="boulevard":
            cx,cz=places["Listening court"]
            r=np.hypot(x-cx,z-cz)
            inner=stroke(r-5.5,.67,px)
            margin=stroke(r-6.25,.08,px)
            # A straight marble runner enters the circular listening court from the station.
            runner=line(x,z,(cx,cz+5.5),(cx,cz+20.))
            inner=np.maximum(inner,stroke(runner,1.32,px))
            margin=np.maximum(margin,stroke(runner-1.43,.065,px)*(r>6.3))
        elif region["id"]=="crown":
            cx,cz=plan["paving"]["clockArc"]
            r=np.hypot(x-cx,z-cz)
            inner=np.maximum(stroke(r-17.,.86,px),stroke(r-29.3,1.03,px))
            margin=np.maximum(stroke(r-18.08,.10,px),stroke(r-30.54,.10,px))
        elif region["id"]=="sunset":
            # The pool-edge mesh now carries the ceramic. Swimmers leave the small
            # bath at its southern return; the rest of the sandblasted deck is dry.
            inner,margin=np.zeros_like(x),np.zeros_like(x)
            ring=np.asarray(plan["paving"]["poolEdges"][1])
            centre=ring.mean(axis=0)
            outer=centre+1.216*(ring-centre)
            entry=next(q["entry"] for q in plan["quarters"] if q["name"]=="Tidal Quarter")
            toward=np.array([entry["x"],entry["z"]])
            lip=outer[np.linalg.norm(outer-toward,axis=1).argmin()]
            direction=(toward-lip)/np.linalg.norm(toward-lip)
            dx,dz=x-lip[0],z-lip[1]
            along=dx*direction[0]+dz*direction[1]
            across=dz*direction[0]-dx*direction[1]
            spread=.54+.14*np.cos(along*3.1)
            trail=np.exp(-(across/spread)**2)*np.clip(1.-along/2.85,0.,1.)
            damp=.43*trail*np.clip(1.+along/.48,0.,1.)
            for side,step in ((-.28,1.24),(.08,1.69),(-.31,2.18)):
                heel=np.exp(-((across-side)/.14)**2-((along-step)/.24)**2)
                damp=np.maximum(damp,(.40-.075*step)*heel)
        else:
            nave=places["Zephyr nave"]
            entry=plan["quarters"][-1]["entry"]
            start=(entry["x"],entry["z"])
            bend=(nave[0],start[1]+7.)
            aisle=np.minimum(line(x,z,start,bend),line(x,z,bend,nave))
            aisle=np.minimum(aisle,line(x,z,nave,places["Ticket window"]))
            inner=stroke(aisle-1.92,.34,px)
            margin=stroke(aisle-2.39,.082,px)
        bed=PrintBed(x[0],z[:,0])
        wear=district_wear(bed,region["id"],plan,places)
        if region["id"]=="sunset":
            # RGB565 can represent blue 16/31 exactly. Above it is wet stone, below it
            # is dry salt. Suppress dry deposits where spray is still falling.
            neutral=16/31
            damp=neutral+(1-neutral)*damp/.47-neutral*wear*(1-np.clip(damp/.06,0,1))
        else:
            damp=wear
        rgb=np.uint8(np.clip(np.stack([inner,margin,damp],axis=-1),0,1)*255.+.5)
        col,row=i%2,i//2
        atlas[row*SIZE:(row+1)*SIZE,col*SIZE:(col+1)*SIZE]=np.pad(rgb,((PAD,PAD),(PAD,PAD),(0,0)),mode="edge")
    Image.fromarray(atlas).save(RECORDS/"district_inlays.png",optimize=True)


if __name__=="__main__":
    bake()
