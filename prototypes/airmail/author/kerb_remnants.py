"""Place wind-caught leaves and spent passenger papers on Harbour's rendered pavement.

uv run --python 3.12 --script kerb_remnants.py <massing export> [--source <ImageGen four-up>]
"""
# /// script
# requires-python = ">=3.10"
# dependencies = ["embreex==4.4.0.post1", "numpy", "Pillow"]
# ///
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from harbour_floor_audit import supporting_faces
from roadkit.mesh import Part, write_glb

RECORDS=Path(__file__).resolve().parents[1]/"game/records"


def cut_stock(source):
    """Pad each silhouette independently. One 256 px sheet serves the entire scene."""
    sheet=Image.open(source).convert("RGB")
    w,h=sheet.width//2,sheet.height//2
    atlas=Image.new("RGBA",(256,256))
    for i in range(4):
        x,y=i%2*w,i//2*h
        tile=sheet.crop((x,y,x+w,y+h))
        data=np.asarray(tile).max(axis=2).astype(float)
        mask=Image.fromarray(np.uint8(np.clip((data-12.)/28.,0.,1.)*255))
        box=mask.getbbox()
        tile.putalpha(mask)
        tile=tile.crop(box)
        tile.thumbnail((120,120),Image.Resampling.LANCZOS)
        at=(i%2*128+(128-tile.width)//2,i//2*128+(128-tile.height)//2)
        atlas.paste(tile,at)
    # Extend edge colours underneath the cutout so filtered mips keep their paper and leaf tint.
    rgb=atlas.convert("RGB").filter(ImageFilter.MaxFilter(5))
    rgb.paste(atlas,mask=atlas.getchannel("A"))
    rgb.putalpha(atlas.getchannel("A"))
    rgb.save(RECORDS/"kerb_remnants.png",optimize=True)


def collect(plan,office):
    rng=np.random.default_rng(39521)
    groups={}
    def drift(name,at,spread,kinds):
        pieces=groups.setdefault(name,[])
        for kind in kinds:
            place=np.asarray(at)+np.clip(rng.normal(size=2),-1.8,1.8)*spread
            extent=rng.uniform(.125,.208) if kind!=1 else rng.uniform(.18,.24)
            pieces.append((place,kind,rng.uniform(-np.pi,np.pi),extent,rng.uniform(.007,.025)))

    square=office["plots"]["square"]
    drain=np.array([square[0]+.22*square[2]+1.38,square[1]+square[3]-.37])
    drift("RocketInlet",drain+(-.83,-.17),(.37,.12),[2,3,2,3,3,2,3,0])
    drift("RocketInlet",drain+(.55,.08),(.25,.06),[3,2,3])
    for planter in plan["paving"]["planters"]:
        if planter["area"]=="garden":
            continue
        x,z,w,d=planter["rect"]
        name="CafeTerrace" if planter["area"]=="cafe" else "StationApproach"
        drift(name,(x-.13,z+.34),(.17,.39),[2,3,3,2,3])
    table=plan["cafeTables"][1]
    drift("CafeTerrace",(table["x"]+.38,table["z"]-.42),(.29,.17),[1,3,3])
    x,z,w,d=plan["ticketHall"]["rect"]
    drift("MeridianQueue",(x+.32,z+d+1.48),(.41,.24),[0,3,1,0])
    drift("MeridianQueue",(x+w-.4,z+d+.45),(.29,.13),[0,3])
    x,z,w,d=next(m["rect"] for m in plan["masses"] if m["id"]=="dispatch")
    drift("Dispatch",(x+w+.45,z+.52),(.18,.52),[3,2,1,3,3,2,3])
    places={s["name"]:(s["at"]["x"],s["at"]["z"]) for q in plan["quarters"] for s in q["places"]}
    for group,site,offset,kinds in [
            ("ZephyrWindow","Ticket window",(-1.45,.65),[0,1,0,3]),
            ("ListeningCourt","Listening court",(-5.95,2.38),[3,2,3]),
            ("LidoDeck","Tide dial",(-1.45,1.4),[3,3,2])]:
        drift(group,np.asarray(places[site])+offset,(.32,.21),kinds)
    return groups


def build(directory):
    survey=json.loads((directory/"harbour_plan.json").read_text())
    office=json.loads((RECORDS/"office_precinct.json").read_text())
    groups=collect(survey,office)
    scene,geometry=supporting_faces(directory/"city.meshes")
    parts=[]
    origins={}
    for name,pieces in groups.items():
        centres=np.array([piece[0] for piece in pieces])
        origin=centres.mean(axis=0)
        origins[name]=[origin[0],0.,origin[1]]
        start=np.column_stack((centres[:,0],np.ones(len(pieces))*.38,centres[:,1])).astype("f")
        down=np.zeros_like(start)
        down[:,1]=-1.
        hit=scene.run(start,down,output=1)
        if np.any(hit["primID"]<0):
            raise ValueError(f"{name} contains unsupported pieces")
        part=Part(name)
        for (centre,kind,heading,width,fold),top in zip(pieces,start[:,1]-hit["tfar"]):
            tangent=np.array([np.cos(heading),np.sin(heading)])*width
            cross=np.array([-tangent[1],tangent[0]])
            position=centre-origin
            for left,right in ((0.,.44),(.44,1.)):
                corners=[(left,0.),(left,1.),(right,1.),(right,0.)]
                vs,uv=[],[]
                for u,v in corners:
                    x,z=position+(u-.5)*tangent+(v-.5)*cross
                    y=top+.010+(fold if u==.44 else 0.)
                    vs.append((x,y,z))
                    uv.append(((kind%2+u)*.5,(kind//2+v)*.5))
                part.face(vs,uv=uv,outward=(0,1,0))
        parts.append(part)
    triangles=write_glb(RECORDS/"kerb_remnants.glb",parts,origins)
    print(f"{sum(map(len,groups.values()))} remnants in {len(parts)} batches, {triangles} triangles")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory",type=Path)
    parser.add_argument("--source",type=Path)
    args=parser.parse_args()
    if args.source:
        cut_stock(args.source)
    build(args.directory)
