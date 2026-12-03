"""Bake the original Harbour fleet with a shared coachwork and glazing finish at both ranges."""
import math
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

root = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).resolve().parent))
from atomic.traction import add_to_fleet
from motor_trim import material_chart, coordinates, replaced_fitting, fit_sedan

store = Path.home() / "Projects/the-suborned-store/testbed-art/mobility"
models = {
    "Taxi": "Ground/RFM_CivilianStreamlineTaxiV1", "Micro": "Ground/RFM_CivilianBubbleMicroV1",
    "Wagon": "Ground/RFM_CivilianFamilyWagonV1", "Delivery": "Ground/RFM_ServiceDeliveryVanV1",
    "Tram": "Rail/RFK_RailStreetTramV1",
    "Sedan": "../civic-street-props/civic-sedan-v1",
}
bpy.ops.wm.read_factory_settings(use_empty=True)
finish = bpy.data.materials.new("Harbour fleet enamel and glass")
finish.use_nodes = True
shader = finish.node_tree.nodes.get("Principled BSDF")
colour = finish.node_tree.nodes.new("ShaderNodeVertexColor")
colour.layer_name = "Coachwork"
finish.node_tree.links.new(colour.outputs["Color"], shader.inputs["Base Color"])

glass=finish.copy()
glass.name="Harbour glazing"

for name, asset in models.items():
    bpy.ops.import_scene.gltf(filepath=str(store / (asset + ".glb")))
    source = [obj for obj in bpy.context.selected_objects if obj.type == "MESH"]
    # The archived glTF has split normals and UV seams. Weld the geometric shell
    # before collapsing edges, otherwise each side of a window or body panel can vanish.
    for item in source:
        bm=bmesh.new()
        bm.from_mesh(item.data)
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00006)
        bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(.8),verts=list(bm.verts),edges=list(bm.edges),use_dissolve_boundaries=False)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        if name=="Tram" and not any(word in item.data.materials[0].name.lower() for word in ["cream ceramic","signature color"]):
            # Connected running-gear islands only: the original shell, belt, glazing
            # and seats are registered to the original vehicle origin on both LODs.
            mark=bm.faces.layers.int.new("archived_running_gear")
            remaining=set(bm.verts)
            while remaining:
                start=remaining.pop();component=[start];queue=[start]
                while queue:
                    v=queue.pop()
                    for edge in v.link_edges:
                        other=edge.other_vert(v)
                        if other in remaining:
                            remaining.remove(other);component.append(other);queue.append(other)
                heights=[(item.matrix_world@v.co).z for v in component]
                if max(heights)<.97 and min(heights)<.83:
                    for vert in component:
                        for face in vert.link_faces:face[mark]=1
        bm.to_mesh(item.data)
        bm.free()
        item.data.update()
    bpy.ops.object.select_all(action="DESELECT")
    for lod in ["Near","Far"]:
        # A metric error bound preserves the longitudinal body shell. A percentage
        # decimator gives a broad windscreen the same budget as a tiny wiper bracket.
        grid = (.085 if lod=="Near" else .255) if name=="Tram" else (.059 if lod=="Near" else .158)
        coords, faces, colours, slots, charts = [], [], [], [], []
        for obj in source:
            mesh=obj.data
            kinds=[]
            for mat in mesh.materials:
                key=mat.name.lower()
                bsdf=next((n for n in mat.node_tree.nodes if n.type=="BSDF_PRINCIPLED"),None)
                rgb=list(bsdf.inputs["Base Color"].default_value)[:3] if bsdf else list(mat.diffuse_color)[:3]
                slot=1 if "glass" in key or "glazing" in key else 2 if any(k in key for k in ["chrome","metal","steel"]) else 3 if "red" in key and "lamp" in key else 4 if any(k in key for k in ["lamp","emiss","light"]) else 5 if "enamel" in key else 0
                if any(k in key for k in ("rubber","whitewall","leather")): slot=6
                if name=="Sedan":
                    # Opaque smoked glazing, chrome spears and ivory whitewalls are separate finishes in this archive.
                    if "teal" in key: slot=5
                    if "opal" in key: slot=4
                kinds.append((key,rgb,slot))
            clusters={}; remap=[]; ids={}
            for vertex in mesh.vertices:
                v=obj.matrix_world@vertex.co
                # The sedan's thin windscreen pillars and roof lip share a shell.
                # A 16 cm weld can swallow a pillar into the glass during the swap.
                step=.059 if name=="Sedan" and v.z>.82 and abs(v.y)<1.30 else grid
                cell=(step, *(round(c/step) for c in v))
                if cell not in clusters:clusters[cell]=[Vector(),0]
                clusters[cell][0]+=v;clusters[cell][1]+=1;remap.append(cell)
            for cell,(acc,count) in clusters.items():
                ids[cell]=len(coords);coords.append(tuple(acc/count))
            seen=set()
            archived=mesh.attributes.get("archived_running_gear") if name=="Tram" else None
            for face in mesh.polygons:
                if archived and archived.data[face.index].value: continue
                key,rgb,slot=kinds[face.material_index]
                centre=obj.matrix_world@face.center
                if name=="Sedan" and replaced_fitting(key,centre): continue
                tri=[ids[remap[i]] for i in face.vertices]
                fingerprint=tuple(sorted(tri))
                if len(set(tri))<3 or fingerprint in seen:continue
                seen.add(fingerprint)
                faces.append(tri)
                chart=material_chart(key,slot)
                if name=="Sedan" and "prop paint" in key and centre.z<.904:
                    slot=7 # Two-tone main shell, registered to the original chrome belt.
                    normal=obj.matrix_world.to_3x3()@face.normal
                    if abs(normal.x)>.68:chart=1
                colours.append(rgb);slots.append(slot);charts.append(chart)
        # Keep the existing datum even where an original contact face is replaced.
        bottom = min(v[2] for v in coords)
        if name=="Tram":
            add_to_fleet(lod,coords,faces,colours,slots,bottom)
            charts=[7]*len(faces)
        elif name=="Sedan":
            fit_sedan(lod,coords,faces,colours,slots,charts)
        data = bpy.data.meshes.new(name+lod)
        data.from_pydata([(x,y,z-bottom) for x,y,z in coords], [], faces)
        data.materials.append(finish)
        data.materials.append(glass)
        for face,slot in zip(data.polygons,slots):
            face.use_smooth=True
            if slot==1:face.material_index=1
        data.set_sharp_from_angle(angle=math.radians(38))
        col = data.color_attributes.new(name="Coachwork",type="BYTE_COLOR",domain="CORNER")
        data.uv_layers.new(name="Finish")
        stock = data.uv_layers.new(name="SurfaceMetres")
        uv = data.uv_layers["Finish"]
        for face, rgb, slot, chart in zip(data.polygons,colours,slots,charts):
            for idx in face.loop_indices:
                col.data[idx].color = (*rgb,1.)
                uv.data[idx].uv = ((slot+.5)/8.,1.-(chart+.5)/8.)
                pos=data.vertices[data.loops[idx].vertex_index].co
                u,v=coordinates(chart,pos,face.normal) if name!="Tram" else (0.,0.)
                stock.data[idx].uv=(u,1.-v)
        obj = bpy.data.objects.new(name+lod, data)
        bpy.context.collection.objects.link(obj)
        print("FLEET",name,lod,len(faces),flush=True)
    for obj in source: bpy.data.objects.remove(obj,do_unlink=True)
bpy.ops.export_scene.gltf(filepath=str(root/"game/roadkit/fleet.glb"), export_format="GLB",export_yup=True,
    export_all_vertex_colors=True,export_animations=False)
