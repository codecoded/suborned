"""Prefilter paired Godot cube captures into a single octahedral GGX lookup.

python3 harbour_prefilter.py <probe directory> <destination.png>
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

TILE, BORDER = 160, 2
ROUGHNESS = (0.,.12,.28,.55,1.)
FORWARD = np.array([(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)], dtype="f")
UP = np.array([(0,1,0),(0,1,0),(0,0,-1),(0,0,1),(0,1,0),(0,1,0)], dtype="f")
RIGHT = np.cross(FORWARD, UP)
RECIPE = Path(__file__).resolve().parents[1] / "game/records/harbour_floor_light.json"


def linear(rgb):
    rgb = rgb.astype("f") / 255.
    return np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)


def load_cube(directory):
    faces = []
    for face in range(6):
        bright, dark, hot = [linear(np.asarray(Image.open(directory / f"{stop}-{face}.png").convert("RGB"))) for stop in range(3)]
        if bright.shape[0] != bright.shape[1] or dark.shape != bright.shape or hot.shape != bright.shape:
            raise ValueError(f"{directory}: expected six aligned square faces")
        # Recover the clipped channel from the second exposure, in linear light.
        mix = np.clip((bright.max(axis=2, keepdims=True) - .78) / .18, 0, 1)
        hot_mix = np.clip((dark.max(axis=2,keepdims=True) - .78) / .18, 0, 1)
        unbounded = dark * 4. * (1 - hot_mix) + hot * 32. * hot_mix
        rgb = bright * (1 - mix) + unbounded * mix
        faces.append(rgb)
    return np.stack(faces)


def sample_cube(cube, directions):
    d = directions.reshape(-1,3)
    axis = np.argmax(abs(d), axis=1)
    side = 2 * axis + (d[np.arange(len(d)), axis] < 0)
    denom = np.max(abs(d), axis=1)
    unit_x = (d * RIGHT[side]).sum(1) / denom
    unit_y = (d * UP[side]).sum(1) / denom
    n = cube.shape[1]
    x = np.clip((unit_x * .5 + .5) * n - .5, 0., n - 1.)
    y = np.clip((.5 - unit_y * .5) * n - .5, 0., n - 1.)
    x0, y0 = x.astype(int), y.astype(int)
    x1, y1 = np.minimum(x0 + 1, n - 1), np.minimum(y0 + 1, n - 1)
    ax, ay = (x - x0)[:,None], (y - y0)[:,None]
    top = cube[side,y0,x0] * (1 - ax) + cube[side,y0,x1] * ax
    low = cube[side,y1,x0] * (1 - ax) + cube[side,y1,x1] * ax
    return (top * (1 - ay) + low * ay).astype("f").reshape(*directions.shape[:-1],cube.shape[-1])


def octahedron(tile=TILE):
    grid = np.linspace(-1,1,tile-2*BORDER,dtype="f")
    x,y = np.meshgrid(grid,grid)
    z = 1. - abs(x) - abs(y)
    fold_x = (1.-abs(y)) * np.where(x<0,-1.,1.)
    fold_y = (1.-abs(x)) * np.where(y<0,-1.,1.)
    v = np.stack([np.where(z<0,fold_x,x),np.where(z<0,fold_y,y),z],axis=-1).astype("f")
    return v / np.linalg.norm(v,axis=-1,keepdims=True)


def prefilter(cube, normals, roughness, samples):
    if roughness == 0: return sample_cube(cube,normals)
    # Split-sum IBL uses N = V = R for the prefilter. The player's renderer applies the BRDF.
    n = normals.reshape(-1,3)
    tangent = np.cross(n,np.where((abs(n[:,1])<.98)[:,None],[0.,1.,0.],[0.,0.,1.])).astype("f")
    tangent /= np.linalg.norm(tangent,axis=1,keepdims=True)
    bitangent = np.cross(n,tangent)
    k = np.arange(samples,dtype="f")
    u = (k+.5)/samples
    phi = 2.*np.pi*((k*.618033989)%1.)
    a = roughness**2
    ct = np.sqrt((1.-u)/(1.+(a*a-1.)*u))
    st = np.sqrt(1.-ct*ct)
    # Reflecting -N in the half vector gives this local incident direction.
    lx, ly, lz = 2.*ct*st*np.cos(phi), 2.*ct*st*np.sin(phi), 2.*ct*ct-1.
    valid = lz>0.
    weights = lz[valid] / lz[valid].sum()
    chunks=[]
    for start in range(0,len(n),320):
        s = slice(start,start+320)
        dirs = tangent[s,None,:]*lx[None,valid,None] + bitangent[s,None,:]*ly[None,valid,None] + n[s,None,:]*lz[None,valid,None]
        chunks.append((sample_cube(cube,dirs)*weights[None,:,None]).sum(axis=1))
    return np.concatenate(chunks).reshape(*normals.shape[:-1],cube.shape[-1])


def water_sheet(directory, output, recipe):
    grid, tile = recipe["waterGrid"], 128
    basins = recipe["waterBasins"]
    normals = octahedron(tile)
    sheet = np.zeros((grid*tile,len(basins)*grid*tile,4),dtype="uint8")
    for i,basin in enumerate(basins):
        for z in range(grid):
            for x in range(grid):
                capture = directory / f"{basin['name']}-{x}-{z}"
                faces = []
                for face in range(6):
                    raw = np.asarray(Image.open(capture / f"0-{face}.png").convert("RGBA"),dtype="f")
                    alpha = raw[:,:,3:4]/255.
                    rgb = linear(raw[:,:,:3]/np.maximum(alpha,.01))*alpha/.32
                    faces.append(np.concatenate((rgb,alpha),axis=2))
                # The reference mirror uses a single colour lookup on water. Band-limit
                # the sharper near-field capture before reducing it to 124 angular texels.
                light = prefilter(np.stack(faces),normals,.075,16)
                light[:,:,:3] = np.sqrt(np.clip(light[:,:,:3]/4.,0.,1.))
                encoded = np.rint(np.clip(light,0.,1.)*255.).astype("uint8")
                col = (i*grid+x)*tile
                sheet[z*tile:(z+1)*tile,col:col+tile] = np.pad(encoded,((BORDER,BORDER),(BORDER,BORDER),(0,0)),mode="edge")
        print(basin["name"],flush=True)
    Image.fromarray(sheet).save(output,optimize=True)


def build(directory, output, samples, water=False):
    recipe=json.loads(RECIPE.read_text())
    if water:
        water_sheet(directory,output,recipe)
        return
    probes=recipe["probes"]+recipe["skylines"]
    sheet = np.zeros((len(ROUGHNESS)*TILE,len(probes)*TILE,3),dtype="uint8")
    normals = octahedron()
    for i,probe in enumerate(probes):
        cube = load_cube(directory/probe["name"])
        for band,r in enumerate(ROUGHNESS):
            rgb = prefilter(cube,normals,r,samples)
            encoded = np.rint(np.sqrt(np.clip(rgb/4.,0.,1.))*255.).astype("uint8")
            sheet[band*TILE:(band+1)*TILE,i*TILE:(i+1)*TILE] = np.pad(encoded,((BORDER,BORDER),(BORDER,BORDER),(0,0)),mode="edge")
        print(probe["name"],flush=True)
    Image.fromarray(sheet).save(output,optimize=True)


def panorama(directory,output,subject):
    # Invert the shader's atan(z,x) longitude exactly. Pack quasi-HDR light
    # in RGB using sqrt, as on the floor probes, to retain the bright sky.
    width,height=(1024,512) if subject=="skytrain" else (512,256)
    y,x=np.mgrid[:height,:width]+.5
    longitude=(x/width-.5)*2*np.pi; latitude=y/height*np.pi
    rays=np.stack((np.cos(longitude)*np.sin(latitude),np.cos(latitude),
                   np.sin(longitude)*np.sin(latitude)),axis=-1).astype('f')
    light=prefilter(load_cube(directory/subject),rays,.050 if subject=="skytrain" else .095,20)
    encoded=np.sqrt(np.clip(light/4.,0,1))
    Image.fromarray(np.uint8(np.rint(encoded*255))).save(output,quality=95,subsampling=0)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--samples",type=int,default=128)
    parser.add_argument("--water",action="store_true",help="Bake the local water reflection field from static street captures")
    parser.add_argument("--skytrain",action="store_true",help="Bake the elevated Rocket Market reflection")
    parser.add_argument("--tickets",action="store_true",help="Bake the static Quay panorama for the clock pavilion")
    parser.add_argument("--lyric",action="store_true",help="Bake the Lyric's street and railway panorama")
    args=parser.parse_args()
    if args.tickets or args.skytrain or args.lyric:
        panorama(args.captures,args.output,"skytrain" if args.skytrain else ("lyric" if args.lyric else "tickets"))
    else: build(args.captures,args.output,args.samples,args.water)
