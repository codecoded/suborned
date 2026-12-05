"""Bake diffuse floor light from the native export. The moving sun shadow remains in Godot.

uv run --script harbour_irradiance.py <city.meshes> <destination.png>
"""
# /// script
# requires-python = ">=3.10"
# dependencies = ["embreex==4.4.0.post1", "numpy", "pillow", "scipy"]
# ///
import argparse
import json
import struct
from pathlib import Path

import numpy as np
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

RECORDS = Path(__file__).resolve().parents[1] / "game/records"
PAD = 4
# Five world-space charts per floor. Materials carry no unique UV2 and the decks overlap in XZ.
CHARTS = ((0,0,1024,512),(1024,0,512,256),(1536,0,512,256),(1024,256,512,256),(1536,256,512,256))
REGIONS = ("civic","boulevard","crown","sunset","park")


def linear(rgb):
    rgb = np.asarray(rgb, dtype="f")
    return np.where(rgb <= .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)


def light_color(record):
    return linear(np.frombuffer(bytes.fromhex(record["color"][1:]), dtype=np.uint8).astype("f")/255.) * record["energy"]


def component(file, name):
    data = (RECORDS/file).read_bytes()
    size = struct.unpack_from("<I",data,12)[0]
    gl = json.loads(data[20:20+size])
    primitive = next(m for m in gl["meshes"] if m["name"]==name)["primitives"][0]
    def attribute(index, dtype, components):
        a = gl["accessors"][index]
        v = gl["bufferViews"][a["bufferView"]]
        offset = 28+size+v.get("byteOffset",0)+a.get("byteOffset",0)
        return np.frombuffer(data,dtype,count=a["count"]*components,offset=offset).reshape(-1,components)
    xyz = attribute(primitive["attributes"]["POSITION"],"<f4",3)
    tags = attribute(primitive["attributes"]["TEXCOORD_1"],"<f4",2)[:,0]
    indices = attribute(primitive["indices"],"<u2",1).reshape(-1,3)
    return xyz,tags,indices


def fixed_fountain():
    # Exclude the turning gold orbits from static bounce under the rim.
    xyz,tags,indices=component("atom_fountain.glb","BodyPlay")
    tags=tags.astype(int)
    static = indices[tags[indices[:,0]]<8]
    x,z = json.loads((RECORDS/"office_precinct.json").read_text())["fountain"]
    colours = linear([[.81,.79,.73],[.17,.44,.41],[.17,.15,.08],[.16,.16,.16],[.58,.83,.77]])
    return xyz[static]+np.array([x,0,z],dtype="f"), colours[tags[static[:,0]]]


def fixed_cabinet():
    site=json.loads((RECORDS.parent/"roadkit/precinct.json").read_text())["controlCabinet"]
    x,z,_,depth=site["rect"]
    xyz,tags,ix=component("records_control.glb","ControlPlay")
    # The operator stands at the western end. Match the native instance's quarter turn.
    points=np.column_stack((x+site["headInset"]-xyz[:,2],xyz[:,1],z+depth*.5+xyz[:,0]))
    dyes=linear([[.48,.55,.56],[.15,.32,.38],[.85,.82,.75],[.64,.46,.23],
                 [.14,.16,.17],[.68,.62,.54],[.13,.24,.29],[.13,.24,.29],[.78,.67,.44],
                 [.22,.19,.16],[.22,.19,.16],[.22,.19,.16],[.27,.23,.19],[.43,.20,.15]])
    return points[ix],dyes[(tags[ix[:,0]]*16).astype(int)]


def read_geometry(path, recipe, additions=()):
    lit_windows = recipe["shopWindows"]
    triangles, receivers, diffuse, emission = [], [], [], []
    with path.open("rb") as stream:
        def count(): return struct.unpack("<I",stream.read(4))[0]
        def take(): return stream.read(count())
        for _ in range(count()):
            kind,section,*_sector = take().decode().split("__")
            p = np.frombuffer(take(),"<f4").reshape(-1,3)
            take()  # geometric normals suffice at diffuse bounce distances
            c = np.frombuffer(take(),"<f4").reshape(-1,4)
            uv = np.frombuffer(take(),"<f4").reshape(-1,2)
            ix = np.frombuffer(take(),"<i4").reshape(-1,3)
            if kind in ("glass", "liftglass", "amberglass", "railnear", "railfar") or section in ("train", "liftcar"):
                continue
            tri = p[ix]
            triangles.append(tri)
            if section in ("sidewalk","carriageway") or kind=="pavers": receivers.append(tri)
            diffuse.append(linear(c[ix,:3].mean(1)))
            # Fixed lit shop glazing is an area emitter. The clear lift panels transmit sky.
            le = np.zeros((len(ix),3),dtype="f")
            if kind=="window" and section in lit_windows:
                h = tri[:,:,1].mean(1)
                le[(h>.48)&(h<3.60)] = .58*linear(lit_windows[section])
            elif kind=="arcade":
                le[:] = .58*linear(recipe["clockGallery"]["glass"])
            elif kind=="opal":
                # Legacy lightboxes have (0,0) UVs. Only the glass half of a fitted optic emits.
                emitting=uv[ix[:,0],1]<.5 if len(uv) else slice(None)
                le[emitting] = light_color(recipe["opalLanterns"])
            emission.append(le)
    for surfaces, reflectance in (fixed_fountain(),fixed_cabinet(),*additions):
        triangles.append(surfaces)
        diffuse.append(reflectance)
        emission.append(np.zeros_like(reflectance))
    def accel(parts):
        scene = EmbreeScene()
        verts = np.concatenate(parts).reshape(-1,3).astype("f",copy=False)
        mesh = TriangleMesh(scene,verts,np.arange(len(verts),dtype="i").reshape(-1,3))
        return scene,mesh
    return accel(triangles), accel(receivers), np.concatenate(diffuse), np.concatenate(emission)


def hemisphere(u,phi):
    radius = np.sqrt(u)
    return np.stack((radius*np.cos(phi),np.sqrt(1.-u),radius*np.sin(phi)),axis=-1).astype("f")


def visibility(scene, origins, directions):
    return scene.run(origins.astype("f",copy=False),directions.astype("f",copy=False)) < 0


def awning_light(points, scene, recipe, door):
    """Diffuse response to the five visible opal lenses. Area approximation for parallel discs."""
    result = np.zeros_like(points)
    radiance = light_color(recipe)
    for x,z in recipe["offsetsFromDoor"]:
        centre = np.array([door["doorX"]+x,recipe["height"],door["doorZ"]+z],dtype="f")
        ray = centre-points
        d2 = (ray*ray).sum(axis=1)
        nearby = (d2 < 24.**2) & (ray[:,1] > .05)
        if not nearby.any(): continue
        dist = np.sqrt(d2[nearby])
        unit = ray[nearby]/dist[:,None]
        hit = scene.run(points[nearby],unit,query="DISTANCE")
        visible = hit>=dist-recipe["radius"]*.2
        # E/pi = Le * (area/pi) * cos(receiver) * cos(emitter) / d^2.
        factor = recipe["radius"]**2 * unit[:,1]**2 / d2[nearby]
        result[nearby] += radiance*(visible*factor)[:,None]
    return result


def irradiance(positions, scene, albedo, radiance, sky, sunlight, sunward, samples):
    """Cosine-weighted samples integrate incident radiance divided by pi. No view direction enters here."""
    result = []
    rnd = np.random.default_rng(1956)
    k = np.arange(samples,dtype="f")[None,:]
    for start in range(0,len(positions),2048):
        point = positions[start:start+2048]
        count = len(point)
        jitter = rnd.random((count,1),dtype="f")
        u = np.broadcast_to((k+.5)/samples,(count,samples))
        phi = 2*np.pi*((k*.618033989 + jitter)%1.)
        dirs = hemisphere(u,phi).reshape(-1,3)
        origins = np.repeat(point,samples,axis=0)
        hit = scene.run(origins,dirs,output=1)
        ix = hit["primID"]
        blocked = ix>=0
        incoming = np.broadcast_to(sky,(len(ix),3)).copy()
        if np.any(blocked):
            n = hit["Ng"][blocked]
            n /= np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1.e-8)
            direction = dirs[blocked]
            n *= np.where(np.sum(n*direction,axis=1)>0.,-1.,1.)[:,None]
            p = origins[blocked] + direction*hit["tfar"][blocked,None] + n*.028
            ndl = np.maximum(n @ sunward,0.)
            sun = np.zeros_like(ndl)
            facing = ndl>.001
            if facing.any():
                sun[facing] = ndl[facing]*visibility(scene,p[facing],np.tile(sunward,(facing.sum(),1)))
            # One secondary sky connection at the hit. A small diffuse fill approximates further bounces.
            tang = np.cross(n,np.where((abs(n[:,1])<.90)[:,None], [0.,1.,0.],[0.,0.,1.]))
            tang /= np.maximum(np.linalg.norm(tang,axis=1,keepdims=True),1.e-8)
            local = hemisphere(rnd.random(len(p),dtype="f"),rnd.random(len(p),dtype="f")*2*np.pi)
            second = (tang*local[:,:1] + n*local[:,1:2] + np.cross(n,tang)*local[:,2:]).astype("f")
            sky_at_hit = visibility(scene,p,second) & (second[:,1]>0)
            faces = ix[blocked]
            incoming[blocked] = albedo[faces]*(sky*(.15+.85*sky_at_hit[:,None]) + sunlight*sun[:,None]) + radiance[faces]
        result.append(incoming.reshape(count,samples,3).mean(axis=1))
    return np.concatenate(result) if result else np.empty((0,3),dtype="f")


def bake(geometry, output, samples, stats, ground_patch=None):
    plan = json.loads((RECORDS/"harbour_plan.json").read_text())
    recipe = json.loads((RECORDS/"harbour_floor_light.json").read_text())
    assert [r["id"] for r in plan["regions"]]==list(REGIONS)
    sun = recipe["sun"]
    pitch,yaw = np.deg2rad([sun["elevation"],sun["heading"]])
    sunward = np.array([np.cos(pitch)*np.sin(yaw),np.sin(pitch),np.cos(pitch)*np.cos(yaw)],dtype="f")
    sky,sunlight = light_color(recipe["sky"]),light_color(sun)
    (scene,world_mesh),(floors,floor_mesh),albedo,emission = read_geometry(geometry,recipe)
    sheet = np.array(Image.open(output).convert("RGB")) if ground_patch else np.zeros((2048,2048,3),dtype=np.uint8)
    counts={}
    for level,h in enumerate(plan["heights"]):
        for region,chart in zip(plan["regions"],CHARTS):
            if ground_patch and level!=0: continue
            ax,az,w,d = chart
            x,z,wx,wz = region["bounds"]
            sx = x+(np.arange(w-2*PAD,dtype="f")+.5)*wx/(w-2*PAD)
            sz = z+(np.arange(d-2*PAD,dtype="f")+.5)*wz/(d-2*PAD)
            if ground_patch:
                x0,z0,x1,z1=ground_patch
                ix=np.flatnonzero((sx>=x0)&(sx<=x1))
                iz=np.flatnonzero((sz>=z0)&(sz<=z1))
                if not len(ix) or not len(iz): continue
                # Solve a border for the Gaussian filter. Never blend with a previous bake.
                left=max(0,ix[0]-PAD); top=max(0,iz[0]-PAD)
                sx=sx[left:ix[-1]+1+PAD]; sz=sz[top:iz[-1]+1+PAD]
            xx,zz=np.meshgrid(sx,sz)
            origins=np.column_stack((xx.ravel(),np.full(xx.size,h+1.7,dtype="f"),zz.ravel()))
            distance=floors.run(origins,np.tile(np.array([0.,-1.,0.],dtype="f"),(len(origins),1)),query="DISTANCE")
            valid=(distance<2.0).reshape(xx.shape)
            colour=np.broadcast_to(sky,(*xx.shape,3)).copy()
            if valid.any():
                points=origins[valid.ravel()].copy()
                points[:,1]-=distance[valid.ravel()]-.036
                colour[valid]=irradiance(points,scene,albedo,emission,sky,sunlight,sunward,samples)
                if region["id"]=="civic" and level==0:
                    colour[valid]+=awning_light(points,scene,recipe["cafeLamps"],plan["cafe"])
                # Dilate across chart boundaries before filtering, avoiding black fringes and cross-storey bleed.
                nearest=distance_transform_edt(~valid,return_distances=False,return_indices=True)
                colour=gaussian_filter(colour[tuple(nearest)],(.85,.85,0),mode="nearest")
            code=np.rint(np.sqrt(np.clip(colour/2.,0.,1.))*255.).astype("uint8")
            if ground_patch:
                target=sheet[az+PAD+iz[0]:az+PAD+iz[-1]+1,ax+PAD+ix[0]:ax+PAD+ix[-1]+1]
                target[:]=code[iz[0]-top:iz[-1]-top+1,ix[0]-left:ix[-1]-left+1]
            else:
                sheet[az+level*512:az+level*512+d,ax:ax+w]=np.pad(code,((PAD,PAD),(PAD,PAD),(0,0)),mode="edge")
            counts[f'{region["id"]}/{level}']=int(valid.sum())
            print(region["id"],level,int(valid.sum()),flush=True)
    Image.fromarray(sheet).save(output,optimize=True)
    if stats:
        stats.write_text(json.dumps({"receivers":sum(counts.values()),"raysPerReceiver":samples,"charts":counts},indent=2)+"\n")


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("geometry",type=Path);cli.add_argument("output",type=Path)
    cli.add_argument("--samples",type=int,default=64);cli.add_argument("--stats",type=Path)
    cli.add_argument("--ground-patch",nargs=4,type=float,metavar=("X0","Z0","X1","Z1"),help="Rebake part of an existing ground-floor chart, in world metres")
    a=cli.parse_args();bake(a.geometry,a.output,a.samples,a.stats,a.ground_patch)
