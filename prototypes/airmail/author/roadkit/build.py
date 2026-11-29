# /// script
# dependencies = ["numpy","pillow","shapely>=2.1,<2.2"]
# ///
"""Compile the snap kit and its Harbour installation with uv run build.py."""
import json
from pathlib import Path
from shapely.geometry import box
from mesh import Assembly, Part, write_glb
from road import build, fill
from lanes import lane_data, lane_loop
from arcades import architecture
from halls import shelter, east_overpass
from cornerwork import block
import finishes

game=Path(__file__).resolve().parents[2]/"game"
out=game/"roadkit"; modules=out/"modules";modules.mkdir(exist_ok=True)
cfg=json.loads((out/"precinct.json").read_text()); roads=json.loads((game/"records/office_precinct.json").read_text())["roads"]
network=lane_data(roads,cfg)
(out/"lanes.json").write_text(json.dumps(network,separators=(',',':'))+'\n')
finishes.build(out,game);finishes.wear(out,network)
city=Assembly(96)
paving=(-104,-61,32,24)
shape=build(city,roads,cfg["crossings"],(-115,-72,46,34),tram=network["tram"],quay=(cfg["stop"]["at"][0],6),bay=cfg['publicBay'],paving=paving)
fill(city,shape.buffer(2.4).difference(shape).difference(box(*paving)).intersection(box(-148,-90,127,63)),"Sidewalk",0,uv_fn=lambda x,z:(x/7.,z/7.))
print("Carriageway triangles",write_glb(out/"harbour.glb",list(city.parts.values())))
print("Architecture triangles",write_glb(out/"arcades.glb",architecture(cfg)+[east_overpass()]+shelter((cfg["stop"]["at"][0],3.45))))
write_glb(out/"front_bays.glb",[block(False),block(True)])
# Every asset has its own local origin; sockets use outward headings measured from +Z.
def straight(width,axis="z",length=18,ident="local"):
    v=length/2
    return {"width":width,"id":ident,"path":[[0,-v],[0,v]] if axis=="z" else [[-v,0],[v,0]]}
main=straight(13,length=30); branch=straight(12,"x",30);turn={"width":12,"id":"corner","path":[[-15,0],[0,0],[0,15]]}
kit=[
 ("straight_12",[straight(12,length=12)],{}),("straight_13",[straight(13,length=12)],{}),
 ("junction_t",[main,{"width":12,"id":"branch","path":[[-15,0],[0,0]]}],{}),
 ("junction_four",[main,branch],{}),("corner_return",[turn],{}),
 ("stud_crossing",[main],{"crossings":[{"at":[0,0],"width":4,"span":13,"axis":"x","phase":0}]}),
 ("tram_stop",[straight(12,"x",24,"rocket-lane")],{"tram":{"x":[-12,12],"z":-2.55},"quay":(0,-6)}),
 ("tram_track",[straight(12,"x",12,"rocket-lane")],{"tram":{"x":[-6,6],"z":-2.55}}),
 ("tram_junction",[main,straight(12,"x",30,"rocket-lane")],{"tram":{"x":[-15,15],"z":-2.55}}),
 ("boarding_bay",[straight(12,"x",30,"rocket-lane")],{"bay":[0,-7.8]})]
catalogue={}
class Module(Assembly):
    def get(self,kind,x,z,prefix=""):
        if kind not in self.parts:self.parts[kind]=Part(kind,kind)
        return self.parts[kind]
for name,segments,opts in kit:
    sockets=[];open_ends=[]
    for s in segments:
        for pt,next_pt in [(s['path'][0],s['path'][1]),(s['path'][-1],s['path'][-2])]:
            if pt==[0,0]:continue
            dx,dz=pt[0]-next_pt[0],pt[1]-next_pt[1]
            axis=0 if dx else 1;open_ends.append((axis,pt[axis]))
            sockets.append({"at":[pt[0],-.15,pt[1]],"heading":90 if dx>0 else -90 if dx<0 else 0 if dz>0 else 180,"width":s["width"]})
    m=Module(); options=dict(opts)
    geom=build(m,segments,options.pop('crossings',[]),(-40,-40,40,40),open_ends=open_ends,**options)
    # Trim the pavement at each connection face so neighbouring pieces butt flush.
    from shapely.geometry import LineString
    perimeter=geom.buffer(2.0).difference(geom)
    for axis,edge in open_ends:
        if axis==0:perimeter=perimeter.intersection(box(edge if edge<0 else -50,-50,edge if edge>0 else 50,50))
        else:perimeter=perimeter.intersection(box(-50,edge if edge<0 else -50,50,edge if edge>0 else 50))
    fill(m,perimeter,"Sidewalk",0,uv_fn=lambda x,z:(x/7.,z/7.))
    m.parts["Road"].sockets=sockets
    triangles=write_glb(modules/(name+".glb"),list(m.parts.values()))
    catalogue[name]={"sockets":sockets,"triangles":triangles}
(out/"modules/catalogue.json").write_text(json.dumps(catalogue,indent=2)+'\n')
demo={"routes":[{"name":"Workshop block","points":lane_loop([[0,0],[54,0],[54,-60],[0,-60]])}],
      "tram":{"z":-2.55,"stops":[-46.,-27.,32.]},"junctions":[[0,0]],
      "crossings":[{"at":[0,-30],"phase":0,"span":13,"width":4},{"at":[54,-30],"phase":0,"span":13,"width":4}]}
(modules/"workshop_lane.json").write_text(json.dumps(demo,separators=(',',':'))+'\n')
