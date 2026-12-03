"""Batch Harbour's existing skyline LODs and sky vehicles into single-surface game meshes."""

import math
import re
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

SOURCES = {
    "Needle": "Highrise/DK_Tower_Needle_L2",
    "Starburst": "Highrise/DK_Tower_Starburst_L2",
    "Terrace": "Highrise/DK_Tower_Terrace_L2",
    "Skyport": "Skyport/DK_Skyport_Tower_L1",
    "Lookout": "Landmarks/DK_DiscTower_L1",
    "Planetarium": "Landmarks/DK_SphereStation_L2",
    "StepSpire": "Horizon/DK_Horizon_Spire_A_L1",
    "CivicFins": "Horizon/DK_Horizon_Spire_C_L1",
    "RailHead": "Sky/DK_SkyRail_Car_Head",
    "RailCoach": "Sky/DK_SkyRail_Car_Mid",
    "RailFoot": "Sky/DK_SkyRail_Pylon_Foot",
    "RailColumn": "Sky/DK_SkyRail_Pylon_Shaft",
    "RailSaddle": "Sky/DK_SkyRail_Pylon_Head",
    "CoralCab": "Sky/DK_AirCar_Coral",
    "TealCab": "Sky/DK_AirCar_Teal",
}


def finish(material, kit):
    name = re.sub(r"\.\d+$", "", material.name)
    path = kit / "Materials" / (name + ".mat")
    rgb = (0.84, 0.82, 0.72)
    if path.is_file():
        source = path.read_text()
        m = re.search(
            r"- _BaseColor: \{r: ([\d.e+-]+), g: ([\d.e+-]+), b: ([\d.e+-]+)", source
        )
        if m:
            rgb = tuple(min(1.0, max(0.0, float(c))) for c in m.groups())
    n = name.lower()
    kind = 0
    if any(k in n for k in ("window", "glass", "pool_water")):
        rgb, kind = (0.33, 0.49, 0.57), 1
    elif any(k in n for k in ("gold", "brass")):
        rgb, kind = (0.90, 0.74, 0.44), 2
    elif any(k in n for k in ("chrome", "nickel", "brightwork")):
        rgb, kind = (0.77, 0.83, 0.82), 2
    elif any(k in n for k in ("lamp", "beacon", "headlight", "signal", "exhaust")):
        kind = 3
    elif any(k in n for k in ("limestone", "far_stone", "concrete")):
        rgb = (0.89, 0.84, 0.73)
    elif "far_shade" in n:
        rgb = (0.52, 0.64, 0.66)
    elif any(k in n for k in ("enamel", "hull", "teal", "coral", "ivory", "paint")):
        kind = 4
    return (*rgb, 1.0), kind


SHORE_MODELS = {
    # The old L1 Sphere devotes 61 triangles to its hull and 4,509 to the steel.
    # Keep the intact hull and replace only its lattice with the distant mesh.
    "SphereStation": "Landmarks/DK_SphereStation",
    "CrownTerminal": "Landmarks/DK_SpaceHQ",
    "GateDisc": "Landmarks/DK_DiscTower@crown-vista_L1",
    "AvenueArch": "Landmarks/DK_ParabolicArch@crown-avenue_L1",
    "HarbourSkyport": "Skyport/DK_Skyport_Tower_L1",
    "OceanLiner": "Landmarks/DK_OceanLiner",
    "ShoreMassif": "Horizon/DK_Horizon_Massif",
    "NeedleTrio": "Horizon/DK_Horizon_Spire_D",
}


def harbour_finish(material, kit, piece):
    # These colours were applied per instance in Unity's DecoKitColourways.
    name = re.sub(r"\.\d+$", "", material.name)
    if piece == "SphereStation" and name == "DK_Hull_Ivory":
        return (156/255, 46/255, 43/255, 1), 7
    if name == "DK_Steel_Ivory":
        return (184/255, 67/255, 46/255, 1), 4
    if name in ("DK_Crown_Gold", "DK_Gold"):
        return (242/255, 193/255, 78/255, 1), 2
    if name.startswith("DK_Far_"):
        colour = {"Shade": (.49,.57,.64), "Band": (.57,.64,.68),
                  "Gold": (.86,.76,.58), "Stone": (.83,.83,.81)}
        if name[7:] in colour:
            return (*colour[name[7:]],1), 0
    return finish(material, kit)


def keep_sphere_parts(obj, steel):
    import bmesh
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    remove = [face for face in bm.faces if
              mesh.materials[face.material_index].name.startswith("DK_Steel_Ivory") != steel]
    bmesh.ops.delete(bm, geom=remove, context="FACES")
    bm.to_mesh(mesh)
    bm.free()


def build(kit, output, sources=SOURCES):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shared = bpy.data.materials.new("Harbour skyline finishes")
    shared.use_nodes = True
    shared.use_backface_culling = True
    colors = shared.node_tree.nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Harbour paint"
    shared.node_tree.links.new(
        colors.outputs["Color"],
        shared.node_tree.nodes.get("Principled BSDF").inputs["Base Color"],
    )
    products = []
    for title, stem in sources.items():
        before = set(bpy.context.scene.objects)
        bpy.ops.import_scene.fbx(filepath=str(kit / "Models" / (stem + ".fbx")))
        imported = set(bpy.context.scene.objects) - before
        if sources is SHORE_MODELS and title == "SphereStation":
            for obj in imported:
                if obj.type == "MESH":
                    keep_sphere_parts(obj, False)
            bpy.ops.import_scene.fbx(filepath=str(kit / "Models" / (stem + "_L1.fbx")))
            steel = set(bpy.context.scene.objects) - before - imported
            for obj in steel:
                if obj.type == "MESH":
                    keep_sphere_parts(obj, True)
            imported |= steel
        parts = [o for o in imported if o.type == "MESH"]
        helpers = [o for o in imported if o.type != "MESH"]
        for ob in parts:
            transform = ob.matrix_world.copy()
            ob.parent = None
            ob.matrix_world = Matrix.Identity(4)
            mesh = ob.data
            mesh.transform(transform)
            vehicle_budget = {
                "RailHead": 1400,
                "RailCoach": 1100,
                "CoralCab": 750,
                "TealCab": 750,
            }
            if title in vehicle_budget:
                mesh.calc_loop_triangles()
                limit = vehicle_budget[title] / len(parts)
                if len(mesh.loop_triangles) > limit:
                    bpy.context.view_layer.objects.active = ob
                    reduce = ob.modifiers.new("Horizon silhouette", "DECIMATE")
                    reduce.ratio = limit / len(mesh.loop_triangles)
                    bpy.ops.object.modifier_apply(modifier=reduce.name)
                    mesh = ob.data
            slots = [harbour_finish(m, kit, title) if sources is SHORE_MODELS else finish(m, kit)
                     for m in mesh.materials]
            while mesh.uv_layers:
                mesh.uv_layers.remove(mesh.uv_layers[0])
            while mesh.color_attributes:
                mesh.color_attributes.remove(mesh.color_attributes[0])
            uv = mesh.uv_layers.new(name="Finish")
            facade = mesh.uv_layers.new(name="Tower coordinates")
            mesh.uv_layers.active_index = 0
            uv.active_render = True
            color = mesh.color_attributes.new(
                name="Harbour paint", type="BYTE_COLOR", domain="CORNER"
            )
            bounds = [
                [
                    min(v.co[i] for v in mesh.vertices),
                    max(v.co[i] for v in mesh.vertices),
                ]
                for i in range(3)
            ]
            cx, cy = [(low + high) * 0.5 for low, high in bounds[:2]]
            is_tower = title in {
                "Needle",
                "Starburst",
                "Terrace",
                "Skyport",
                "Lookout",
                "Planetarium",
                "StepSpire",
                "CivicFins",
            }
            for face in mesh.polygons:
                rgb, kind = slots[face.material_index]
                if is_tower and kind in (0, 4) and min(rgb[:3]) > 0.36:
                    kind = (
                        5
                        if title in {"Terrace", "Lookout", "Skyport", "Planetarium"}
                        else 6
                    )
                longitudes = []
                for corner in face.loop_indices:
                    co = mesh.vertices[mesh.loops[corner].vertex_index].co
                    longitudes.append(math.atan2(co.y - cy, co.x - cx) / math.tau + 0.5)
                    color.data[corner].color_srgb = rgb
                    uv.data[corner].uv = ((kind + 0.5) / 8, 0.5)
                seam = max(longitudes) - min(longitudes) > 0.5
                for corner, u in zip(face.loop_indices, longitudes):
                    z = mesh.vertices[mesh.loops[corner].vertex_index].co.z
                    height = (z - bounds[2][0]) / max(
                        0.001, bounds[2][1] - bounds[2][0]
                    )
                    facade.data[corner].uv = (
                        u + (1.0 if seam and u < 0.5 else 0.0),
                        1.0 - height,
                    )
                face.material_index = 0
            mesh.materials.clear()
            mesh.materials.append(shared)
        bpy.ops.object.select_all(action="DESELECT")
        for ob in parts:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = obj.data.name = title
        products.append(obj)
        for ob in helpers:
            bpy.data.objects.remove(ob, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in products:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(output),
        use_selection=True,
        export_animations=False,
        export_yup=True,
    )


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :]
    kit, output = (Path(value).resolve() for value in args[:2])
    build(kit, output, SHORE_MODELS if "--harbour-shore" in args[2:] else SOURCES)
