"""Bake the original DecoKit planet and moon, and a wheel station, for the daytime sky.

The atlas uses tangent-plane views, independent of the resolution of the cloud panorama.
Only the lit artwork and coverage ship. Intersections, cast shadows and station geometry
are all evaluated here, once. The sky shader places these views in world space.
"""
from math import cos, sin, tau
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
SKY = ROOT / "unity/Assets/Suborned/OldTownArt/DecoKit/Textures/Sky"
OUTPUT = ROOT / "prototypes/airmail/game/records/harbour_orbits.png"


def unit(v):
    return v / np.linalg.norm(v)


def texture(name):
    return np.asarray(Image.open(SKY / name), dtype=np.float32) / 255


def sample(pixels, u, v):
    h, w = pixels.shape[:2]
    x, y = (u % 1)*w-.5, np.clip(v*h-.5, 0, h-1)
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x-ix)[...,None], (y-iy)[...,None]
    a, b = ix % w, (ix+1) % w
    lo = pixels[iy,a]*(1-fx)+pixels[iy,b]*fx
    j = np.minimum(iy+1,h-1)
    return lo*(1-fy)+(pixels[j,a]*(1-fx)+pixels[j,b]*fx)*fy


def sphere(w, h, span, ringed):
    y, x = np.indices((h,w), dtype=np.float32)
    x = ((x+.5)/w-.5)*span
    y = (.5-(y+.5)/h)*span*h/w
    z = np.sqrt(np.maximum(0,1-x*x-y*y))
    solid = x*x+y*y <= 1
    n = np.stack((x,y,z),axis=-1)
    axis = unit(np.array([.37,.86,.35])) if ringed else unit(np.array([.13,.98,.08]))
    east = unit(np.cross(axis,[0,0,1]))
    north = np.cross(axis,east)
    u = np.arctan2(n@north,n@east)/tau + .70
    v = .5 - np.arcsin(np.clip(n@axis,-1,1))/np.pi
    light = unit(np.array([.73,.55,.32]))
    sun = np.maximum(0,n@light)
    source = texture("DK_Planet_Bands.png" if ringed else "DK_Moon.png")
    albedo = sample(source,u,v)[...,:3]
    illumination = .12 + .88*np.sqrt(sun)
    cover = solid.astype(float)
    if ringed:
        ring = texture("DK_Planet_Ring.png")[0]
        def ring_sample(radius):
            t = (radius-1.27)/(2.23-1.27)
            width = ring.shape[0]
            i = np.clip(t*(width-1),0,width-1).astype(int)
            return ring[i,:3], ring[i,3]*((t>=0)&(t<=1))
        # The fraction of light the rings intercept on the sunward hemisphere.
        to_plane = -(n@axis)/(light@axis)
        hit = n+to_plane[...,None]*light
        _, shadow = ring_sample(np.linalg.norm(hit,axis=-1))
        illumination *= 1-.69*shadow*(to_plane>0)
        # Golden-age ivory bands, lit through Harbour's daylight atmosphere.
        luminance = albedo @ np.array([.30,.59,.11])
        albedo = (.50*albedo+.50*luminance[...,None])*[1.065,1.015,.90]
    colour = albedo*illumination[...,None]
    if ringed:
        ring_z = -(x*axis[0]+y*axis[1])/axis[2]
        p = np.stack((x,y,ring_z),axis=-1)
        ink, a = ring_sample(np.linalg.norm(p,axis=-1))
        a *= (~solid | (ring_z>z))*.78
        t = -(p@light)
        dark = (t>0) & (np.linalg.norm(p+t[...,None]*light,axis=-1)<1)
        ink = ink*np.where(dark,.20,.94)[...,None]
        # Straight alpha preserves the colours of the translucent outer ring.
        alpha = cover + a*(1-cover)
        colour = (colour*(cover*(1-a))[...,None]+ink*a[...,None])/np.maximum(.001,alpha)[...,None]
        cover = alpha
    rgba = np.dstack((colour,cover))
    return Image.fromarray(np.uint8(np.clip(rgba,0,1)*255+.5))


def wheel_station():
    # A foreshortened, spoked orbital habitat, seen from below its docking spindle.
    # Sort the lit solid faces in view depth before filtering the subpixel trusses.
    size = 768
    faces = []
    nickel = np.array([201,201,182])
    gold = np.array([224,171,97])
    ceramic = np.array([244,234,207])
    windows = np.array([72,112,125])
    c,s = cos(.51),sin(.51)
    def view(p):
        x,y,z=p
        a,b=x,.48*y+.877*z
        return np.array([c*a-s*b,s*a+c*b,-.877*y+.48*z])
    def face(vertices,paint):
        q=np.array([view(p) for p in vertices])
        n=unit(np.cross(q[1]-q[0],q[2]-q[0]))
        shade=.49+.51*max(0.,n@unit(np.array([.48,.66,.58])))
        pts=[(size*(.5+.435*x),size*(.5-.435*y)) for x,y,_ in q]
        faces.append((q[:,2].mean(),pts,tuple(np.uint8(np.minimum(255,paint*shade)))))
    def tube(a,b,r,color,segments=8):
        a,b=np.array(a),np.array(b)
        d=unit(b-a)
        u=unit(np.cross(d,([0,1,0] if abs(d[1])<.88 else [1,0,0])))
        v=np.cross(d,u)
        ring=[r*(cos(i*tau/segments)*u+sin(i*tau/segments)*v) for i in range(segments)]
        for i,p in enumerate(ring):
            q=ring[(i+1)%segments]
            face([a+p,a+q,b+q,b+p],color)
        face([b+p for p in ring],color)
    def polar(r,a,z):
        return np.array([r*cos(a),r*sin(a),z])
    for i in range(96):
        a,b=tau*i/96,tau*(i+1)/96
        for r,rr,z,zz,col in [(.91,.91,.072,-.065,nickel),(.91,1.,-.065,-.065,nickel),
                (1.,1.,-.065,-.025,ceramic),(1.,1.,-.025,.025,windows),
                (1.,1.,.025,.072,ceramic),(1.,.91,.072,.072,ceramic)]:
            face([polar(r,a,z),polar(r,b,z),polar(rr,b,zz),polar(rr,a,zz)],gold if i%12==0 else col)
    for i in range(8):
        a=i*tau/8
        tube(polar(.09,a,.05),polar(.93,a,.012),.022,ceramic)
        tube(polar(.13,a,.15),polar(.80,a+.082,.04),.010,nickel,5)
        tube(polar(.91,a,-.07),polar(.99,a,-.09),.064,gold)
    tube([0,0,-.32],[0,0,.28],.13,ceramic,18)
    tube([0,0,.17],[0,0,.24],.154,gold,20)
    tube([0,0,.27],[0,0,.61],.051,nickel)
    tube([0,0,.59],[0,0,.80],.016,gold)
    img=Image.new("RGBA",(size,size))
    draw=ImageDraw.Draw(img)
    for _,points,ink in sorted(faces,key=lambda item:item[0]):
        draw.polygon(points,fill=ink+(255,))
    return img.resize((256,256),Image.Resampling.LANCZOS)


if __name__ == "__main__":
    atlas=Image.new("RGBA",(1024,512))
    atlas.paste(sphere(1536,1024,4.85,True).resize((768,512),Image.Resampling.LANCZOS),(0,0))
    atlas.paste(sphere(512,512,2.24,False).resize((256,256),Image.Resampling.LANCZOS),(768,0))
    atlas.paste(wheel_station(),(768,256))
    atlas.save(OUTPUT,optimize=True)
