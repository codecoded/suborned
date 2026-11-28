"""Build nine modular paving pieces at two LODs on two shared material atlases."""

from pathlib import Path
from math import cos, sin, pi
import json, sys
import bpy
import bmesh

# (atlas x, atlas y, tile pixels, X metres, Y metres)
TILES = {"Swallow":(0,0,1024,3.38,3.38),"PneumaticCover":(1024,0,512,1.22,1.22),
         "Channel":(1536,0,512,1.48,.36),"VaultLights":(1024,512,512,1.42,.43),
         "DoorSaddle":(1536,512,512,1.82,.72)}


COURSES = {name: ((i % 2)*512, (i // 2)*512, 512, 2.4, 2.4)
           for i, name in enumerate(("FieldStone", "RibbonStraight", "RibbonReturn", "DoorFan"))}
PARTS = {**TILES, **COURSES}



def circle(r,n,ox=0,oy=0):
    return [(ox+r*cos(i*2*pi/n),oy+r*sin(i*2*pi/n)) for i in range(n)]


def rounded(w,d,r,n=5):
    pts=[]
    for k,(ox,oy) in enumerate([(w/2-r,d/2-r),(-w/2+r,d/2-r),(-w/2+r,-d/2+r),(w/2-r,-d/2+r)]):
        for j in range(n+1):
            a=(k+j/n)*pi/2
            pts.append((ox+cos(a)*r,oy+sin(a)*r))
    return pts


class Piece:
    def __init__(self,name,lod,mat):
        self.name=name;self.lod=lod;self.mat=mat;self.verts=[];self.faces=[]

    def profile(self,rings):
        # Top and bottom remain closed on single-sided materials.
        first=len(self.verts);count=len(rings[0][0])
        for points,z in rings:
            self.verts.extend((x,y,z) for x,y in points)
        self.faces.append(tuple(first+k for k in reversed(range(count))))
        for level in range(len(rings)-1):
            a=first+count*level
            for i in range(count):
                j=(i+1)%count
                self.faces.append((a+i,a+j,a+count+j,a+count+i))
        end=first+count*(len(rings)-1)
        self.faces.append(tuple(end+i for i in range(count)))

    def flat(self,w,d,r):
        n=5 if self.lod==0 else 2
        self.profile([(rounded(w,d,r,n),-.014),(rounded(w,d,r,n),-.001),(rounded(w-.008,d-.008,r-.003,n),.001)])

    def mesh(self):
        name=self.name+f'_L{self.lod}'
        data=bpy.data.meshes.new(name);data.from_pydata(self.verts,[],self.faces);data.update()
        bm=bmesh.new();bm.from_mesh(data);bmesh.ops.triangulate(bm,faces=bm.faces[:],quad_method='FIXED',ngon_method='EAR_CLIP')
        bm.to_mesh(data);bm.free()
        uv=data.uv_layers.new(name='Casting atlas')
        left,top,n,w,d=PARTS[self.name]
        atlas_width=1024 if self.name in COURSES else 2048
        for face in data.polygons:
            for loop in face.loop_indices:
                v=data.vertices[data.loops[loop].vertex_index].co
                u=max(.001,min(.999,.5+v.x/w));v0=max(.001,min(.999,.5-v.y/d))
                # Vertical cut edges get their own narrow, non-degenerate projection.
                if abs(face.normal.z)<.2:
                    inset=max(0.,.001-v.z)*.16
                    u=.5+(u-.5)*(1.-inset);v0=.5+(v0-.5)*(1.-inset)
                uv.data[loop].uv=((left+2+u*(n-4))/atlas_width,1-(top+2+v0*(n-4))/1024)
        obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj);data.materials.append(self.mat)
        data.calc_loop_triangles();return obj,len(data.loop_triangles)


def make(name,lod,mat):
    _,_,_,w,d=PARTS[name];p=Piece(name,lod,mat)
    if name in COURSES:
        base=[(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]
        face=[(x*.9992,y*.9992) for x,y in base]
        p.profile([(base,-.038),(base,-.003),(face,.0)] if lod==0 else [(base,-.038),(face,.0)])
    elif name=='PneumaticCover':
        seg=52 if lod==0 else 24
        p.profile([(circle(r,seg),z) for r,z in [(.61,-.014),(.61,-.001),(.595,.006),(.574,.006),(.557,.002),(.421,.002),(.412,.006),(.399,.006),(.391,.002)]])
        if lod==0:
            p.profile([(circle(.221,32),.0021),(circle(.208,32),.009),(circle(.195,32),.010)])
    else:
        p.flat(w,d,.10 if name=='Swallow' else .023)
        if name=='VaultLights' and lod==0:
            for i in range(8):
                for row in range(2):
                    cx=(i-3.5)*.163;cy=(row-.5)*.164
                    rim=[(cx+x,cy+y) for x,y in rounded(.136,.136,.024,1)]
                    cap=[(cx+x,cy+y) for x,y in rounded(.119,.119,.019,1)]
                    p.profile([(rim,.0011),(rim,.004),(cap,.010)])
        if name=='Channel' and lod==0:
            for i in range(-6,7):
                cx=i*.092-.025
                for sign in [-1,1]:
                    y=.119*sign
                    rib=[(cx-.014,0),(cx+.014,0),(cx+.014-.76*abs(y),y),(cx-.014-.76*abs(y),y)]
                    if sign<0:rib.reverse()
                    p.profile([(rib,.0012),(rib,.007)])
        if name=='DoorSaddle' and lod==0:
            for j in range(-7,8):
                cy=j*.041+.003
                bar=[(-.854,cy-.005),(.854,cy-.005),(.854,cy+.005),(-.854,cy+.005)]
                p.profile([(bar,.0011),(bar,.005)])
    return p.mesh()


def material(directory, label, prefix):
    mat=bpy.data.materials.new(label);mat.use_nodes=True;mat.use_backface_culling=True
    tree=mat.node_tree;principled=tree.nodes.get('Principled BSDF')
    def tex(filename,colour=True):
        im=bpy.data.images.load(str(directory/filename));im.colorspace_settings.name='sRGB' if colour else 'Non-Color';im.pack()
        node=tree.nodes.new('ShaderNodeTexImage');node.image=im;return node
    albedo=tex(prefix+'.jpg');tree.links.new(albedo.outputs['Color'],principled.inputs['Base Color'])
    normal=tree.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.73
    tree.links.new(tex(prefix+'_n.png',False).outputs['Color'],normal.inputs['Color'])
    tree.links.new(normal.outputs['Normal'],principled.inputs['Normal'])
    orm=tex(prefix+'_orm.png',False);sep=tree.nodes.new('ShaderNodeSeparateColor');tree.links.new(orm.outputs['Color'],sep.inputs[0])
    tree.links.new(sep.outputs['Green'],principled.inputs['Roughness']);tree.links.new(sep.outputs['Blue'],principled.inputs['Metallic'])
    group=bpy.data.node_groups.get('glTF Material Output')
    if group is None:
        group=bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
        group.interface.new_socket(name='Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
    node=tree.nodes.new('ShaderNodeGroup');node.node_tree=group;tree.links.new(sep.outputs['Red'],node.inputs['Occlusion'])
    return mat


def export(path,objects):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objects:ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_tangents=True,export_animations=False,
                              export_cameras=False,export_lights=False,export_extras=True)


def run(assets,kit):
    kit.mkdir(parents=True,exist_ok=True);bpy.ops.wm.read_factory_settings(use_empty=True)
    cast=material(assets,'Meridian municipal castings','paving_cast')
    course=material(assets,'Meridian stone courses','paving_course')
    blank=bpy.data.materials.new('External paving atlas');blank.use_backface_culling=True
    objects=[];counts={}
    for name, dimensions in PARTS.items():
        for lod in (0,1):
            ob,n=make(name,lod,blank);counts[ob.name]=n
            ob['lod']=lod;ob['dimensions_m']=list(dimensions[3:]);objects.append(ob)
    # Godot loads each mesh in its local coordinates and binds the correct external atlas.
    export(assets/'court_castings.glb',objects)
    for j,name in enumerate(PARTS):
        for lod in (0,1):
            ob=bpy.data.objects[name+f'_L{lod}']
            ob.data.materials[0]=course if name in COURSES else cast
            ob.location=(3.65*(j%3),-3.65*(j//3),0)
    bpy.context.view_layer.update()
    for lod,filename in [(0,'Meridian pavement kit.glb'),(1,'Meridian pavement kit LOD1.glb')]:
        export(kit/filename,[ob for ob in objects if ob['lod']==lod])
    for ob in objects:
        ob.hide_set(ob['lod']==1);ob.hide_render=ob['lod']==1
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(kit/'Meridian pavement kit.blend'))
    (kit/'triangle-counts.json').write_text(json.dumps(counts,indent=2)+'\n')
    print('Pavement kit:',counts)

if __name__=='__main__':run(*[Path(x).resolve() for x in sys.argv[sys.argv.index('--')+1:]])
