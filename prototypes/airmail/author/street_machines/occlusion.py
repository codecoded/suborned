"""Bake short-range skylight visibility for the cabinets and their wheel/plinth footprints.

Run build.py with uv run --with numpy --with pillow --with trimesh --with embreex.
All lighting is in object space. The same footprint follows a turning robot in either LOD.
"""
import json
import math
import numpy as np
from PIL import Image
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene


def model_rays(triangles):
    scene=EmbreeScene()
    vertices=np.ascontiguousarray(triangles,dtype='f').reshape(-1,3)
    mesh=TriangleMesh(scene,vertices,np.arange(len(vertices),dtype='i').reshape(-1,3))
    return scene,mesh


def visibility(scene,positions,normals,count,reach):
    """Cosine-weighted sky visibility, with distance falloff to keep large forms readable."""
    positions=np.asarray(positions,dtype='f')
    normals=np.asarray(normals,dtype='f')
    helper=np.zeros_like(normals)
    helper[:,0]=1
    helper[np.abs(normals[:,0])>.8]=[0,0,1]
    side=np.cross(normals,helper)
    side/=np.maximum(1.e-8,np.linalg.norm(side,axis=1,keepdims=True))
    forward=np.cross(side,normals)
    origins=np.ascontiguousarray(positions+normals*.0015,dtype='f')
    blocked=np.zeros(len(origins),dtype='f')
    for i in range(count):
        u=(i+.5)/count
        phi=i*math.pi*(3-math.sqrt(5))
        rays=side*(math.sqrt(u)*math.cos(phi))+forward*(math.sqrt(u)*math.sin(phi))+normals*math.sqrt(1-u)
        d=scene.run(origins,np.ascontiguousarray(rays,dtype='f'),query='DISTANCE')
        blocked+=np.maximum(0.,1.-d/reach)**1.3
    return 1.-blocked/count


def vertex_cavities(mesh,scene):
    verts=np.asarray(mesh.vertices)
    # Inset samples slightly towards their face centres. Coincident vertices on a
    # sharp rim otherwise miss the shelter from its rebate on the very first ray.
    indices=np.asarray(mesh.indices).reshape(-1,3)
    centres=verts[indices,:3].mean(axis=1)
    inside=np.zeros((len(verts),3))
    uses=np.zeros(len(verts))
    for corner in indices.T:
        np.add.at(inside,corner,centres)
        np.add.at(uses,corner,1)
    points=verts[:,:3]+(inside/np.maximum(uses[:,None],1)-verts[:,:3])*.035
    vis=visibility(scene,points,verts[:,3:6],64,.70)
    verts[:,8]=(np.floor(verts[:,8]*16)+.125+.75*vis)/16
    # The open newsstand already has three small opal canopy lamps. Bake their
    # visibility into both tiers, including the warm pool over the print rack.
    lamp_fill=np.zeros(len(verts))
    if mesh.name.startswith('Newsstand'):
        for x in (-.95,0.,.95):
            to_lamp=np.array([x,2.107,.59])-points
            distance=np.maximum(.055,np.linalg.norm(to_lamp,axis=1))
            direction=to_lamp/distance[:,None]
            hit=scene.run(np.ascontiguousarray(points+.003*verts[:,3:6],dtype='f'),
                          np.ascontiguousarray(direction,dtype='f'),query='DISTANCE')
            up=np.clip(direction[:,1],0,1)
            facing=np.maximum(0,(direction*verts[:,3:6]).sum(axis=1))
            lamp_fill+=(hit>=distance-.035)*up*(.16+.84*facing)/(.55+distance**2)
    verts[:,9]=(np.floor(verts[:,9]*16)+.125+.75*np.clip(lamp_fill,0,1))/16
    mesh.vertices=verts.tolist()


def robot_geometry(path,only=None):
    import trimesh
    source=trimesh.load_scene(path,process=False)
    triangles=[]
    for node in source.graph.nodes_geometry:
        if only and node!=only:continue
        matrix,mesh_name=source.graph[node]
        mesh=source.geometry[mesh_name]
        pts=trimesh.transform_points(mesh.vertices,matrix)
        triangles.append(pts[mesh.faces])
    return np.concatenate(triangles)


def bake(pieces,game):
    models={}
    for i in range(0,len(pieces),2):
        near,play=pieces[i:i+2]
        tri=np.asarray(near.vertices)[:,:3][np.asarray(near.indices).reshape(-1,3)]
        scene,holder=model_rays(tri)
        vertex_cavities(near,scene)
        vertex_cavities(play,scene)
        models[near.name.removesuffix('Near')]=tri
    for kind,file in [('Runner','capsule_1'),('Porter','porter_1'),('Clerk','clerk_1'),('Patrol','civic_landmarks')]:
        models[kind]=robot_geometry(game/(file+'.glb'),'Patrol104' if kind=='Patrol' else None)
    atlas=Image.new('L',(512,256))
    placement={}
    for index,(kind,tri) in enumerate(models.items()):
        scene,holder=model_rays(tri)
        pts=tri.reshape(-1,3)
        low=pts.min(axis=0)
        high=pts.max(axis=0)
        # Each footprint reserves an unpainted perimeter even at the coarsest useful mip.
        start=low[[0,2]]-.70
        size=high[[0,2]]-start+.70
        z,x=np.mgrid[:128,:128]
        samples=np.stack([start[0]+(x+.5)*size[0]/128,np.full_like(x,low[1]-.004,dtype=float),
                          start[1]+(z+.5)*size[1]/128],axis=-1).reshape(-1,3)
        normals=np.broadcast_to([0.,1.,0.],samples.shape)
        vis=visibility(scene,samples,normals,96,.67)
        opacity=np.clip((1-vis)*.77,0,.75).reshape(128,128)
        opacity[[0,-1],:]=0
        opacity[:,[0,-1]]=0
        atlas.paste(Image.fromarray(np.rint(opacity*255).astype('uint8')),(index%4*128,index//4*128))
        placement[kind]={'tile':index,'bottom':round(float(low[1]),5),'rect':np.round([*start,*size],5).tolist()}
    atlas.save(game/'street_contact.png',optimize=True)
    (game/'street_contact.json').write_text(json.dumps(placement,indent=2)+'\n')
