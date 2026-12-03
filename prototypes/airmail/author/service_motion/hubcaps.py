"""Pressed wheel covers in the unused lower-right tile of the shared service atlas."""
import io
import numpy as np
from PIL import Image

RADII={"Runner":.150,"Porter":.35175,"Clerk":.0891}


def insert(image, surface):
    image=image.convert("RGB")
    axis=(np.arange(256)+.5-128)/124
    x,y=np.meshgrid(axis,axis)
    r=np.hypot(x,y)
    angle=np.arctan2(y,x)
    grain=np.sin(r*380)*1.4+np.sin(angle*2.0+r*.9)*3
    if surface=="paint":
        tile=np.clip(np.array([176.,184.,180.])+grain[:,:,None],0,255)
        brass,groove,rim,rubber=[187,151,92],[44,53,53],[207,211,201],[44,43,43]
    else:
        tile=np.broadcast_to([223,86,70],(256,256,3)).copy()
        brass,groove,rim,rubber=[218,97,44],[125,150,22],[236,67,79],[0,196,12]
    tile[r>.77]=rubber
    tile[(r>.711)&(r<.739)]=rim
    tile[r<.31]=brass
    tile[(r>.285)&(r<.306)]=rim
    tile[r<.14]=rim
    # Two unequal pressed vents and a valve show wheel phase without a strobing spoke pattern.
    for centre,length in ((-.82,.49),(2.12,.34)):
        diff=np.angle(np.exp(1j*(angle-centre)))
        dist=np.hypot((r-.505),.505*np.maximum(np.abs(diff)-length,0.))
        tile[dist<.068]=rim
        tile[dist<.045]=groove
    valve=np.hypot(x-.15,y+.638)
    tile[valve<.048]=rim
    tile[valve<.033]=groove
    width=image.width//4
    patch=Image.fromarray(np.uint8(tile)).resize((width,width),Image.Resampling.LANCZOS)
    image.paste(patch,(3*width,3*width))
    return image


def paint_bytes(source):
    encoded=io.BytesIO()
    insert(Image.open(io.BytesIO(source)), "paint").save(encoded, format="PNG",optimize=True)
    return encoded.getvalue()


def unwrap(attrs, indices, bindings, names, origins):
    # Duplicate UV seams only. Every painted triangle keeps its winding and its joint.
    tris=indices.reshape(-1,3)
    v=attrs["POSITION"]
    face_bones=bindings[tris[:,0],0]
    new_verts=[]
    projected=[]
    result=indices.copy().reshape(-1,3)
    vertex_count=len(v)
    for j,name in enumerate(names):
        if not ("Wheel" in name or "Caster" in name):continue
        radius=RADII[name.split("_")[0]]
        if name in ("Porter_NoseWheel","Runner_Caster"):continue
        center=origins[j]
        sign=-1 if center[0]<0 else 1
        rows=np.flatnonzero(face_bones==j)
        if not len(rows):continue
        faces=tris[rows]
        radial=np.linalg.norm(v[faces][:,:,[1,2]]-center[[1,2]],axis=2)
        facing=attrs["NORMAL"][faces][:,:,0].mean(axis=1)*sign
        faces_out=(facing>.38)&(radial.max(axis=1)<radius*.91)&((v[faces][:,:,0].mean(axis=1)-center[0])*sign>0)
        rows=rows[faces_out]
        if not len(rows):continue
        selected,remap=np.unique(tris[rows],return_inverse=True)
        delta=v[selected]-center
        uv=np.stack((delta[:,2]*sign,-delta[:,1]),axis=1)/radius
        projected.append((.875+uv*(.125*124./128.)).astype("<f4"))
        new_verts.append(selected)
        result[rows]=remap.reshape(-1,3)+vertex_count
        vertex_count+=len(selected)
    if not new_verts:return attrs,indices,bindings
    extra=np.concatenate(new_verts)
    out={k:np.concatenate((a,a[extra])) for k,a in attrs.items()}
    out["TEXCOORD_0"][len(v):]=np.concatenate(projected)
    return out,result.ravel(),np.concatenate((bindings,bindings[extra]))
