"""Export the approved Capsule Post Runner with its original indexed paint and amber display."""
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[3]
source = root/"unity/Assets/Suborned/Scenery/HarbourRobots"
out = root/"prototypes/airmail/game/records"
for lod in (1,2):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(source/f"Runner-L{lod}.fbx"))
    for m in bpy.data.materials:
        face = "display" in m.name.lower()
        m.use_nodes = True
        tree = m.node_tree
        bsdf = tree.nodes.get("Principled BSDF")
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(source/("PorterDisplay.png" if face else "ServiceColour.png")),check_existing=True)
        tree.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = .43 if face else .55
        if face:
            tree.links.new(tex.outputs["Color"],bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = .8
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or not obj.data.uv_layers.active: continue
        for poly in obj.data.polygons:
            if poly.material_index >= len(obj.material_slots): continue
            material = obj.material_slots[poly.material_index].material
            if not material or "display" not in material.name.lower(): continue
            for i in poly.loop_indices:
                uv = obj.data.uv_layers.active.data[i].uv
                uv.x = uv.x*.25
                uv.y = .5+uv.y*.5
    bpy.ops.export_scene.gltf(filepath=str(out/f"capsule_{lod}.glb"), export_format="GLB",export_animations=False,
                             export_cameras=False,export_lights=False,export_texcoords=True)
