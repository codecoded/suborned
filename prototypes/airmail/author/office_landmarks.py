"""Convert the original civic block for Godot. Run in Blender with -- STORE KIT OUTPUT.glb."""

from pathlib import Path
import json
import sys
import bmesh
import bpy
from mathutils import Matrix

store, kit, output = [Path(x).resolve() for x in sys.argv[sys.argv.index("--") + 1 :]]
# Authored metre-scale architecture and its original dressing. Small repeat pieces use the game's LODs.
sources = {
    "RecordsTower": ("Landmarks/DK_RecordsTower_TB.fbx", 1),
    "PublicPortal": ("Plaza/DK_RecordsEntrance.fbx", 1),
    "MotorPortal": ("Plaza/DK_RecordsEntrance_Official_L1.fbx", 1),
    "TowerGarden": ("Landmarks/DK_RecordsTower_Planting_L3.fbx", 0.52),
    "CornerCafe": (store / "cafe-3d/cafe-3d.glb", 1),
    "AtomFountain": ("Plaza/DK_AtomFountain_Testbed.fbx", 0.18),
    "FlowerBed": ("Plants/DK_FlowerBed.fbx", 0.12),
    "ShrubMound": ("Plants/DK_ShrubMound.fbx", 0.12),
    "FanPalm": ("Plants/DK_FanPalm_Play_L2.fbx", 1),
    "Cypress": ("Plants/DK_Cypress_Play_L1.fbx", 1),
    "TulipTable": ("Furnish/DK_CafeSet_Tulip_Play_L1.fbx", 1),
    "Parasol": ("Furnish/DK_Parasol_Stripe_L1.fbx", 1),
    "PlazaLamp": ("Signals/DK_PlazaSphereLamp_Play_L1.fbx", 1),
    "FlowerTrough": ("Plaza/DK_PlanterRun_2_A_TB_L2.fbx", 1),
    "CrownTerminal": ("Landmarks/DK_SpaceHQ_Portal_L2.fbx", 1),
    "CrownMonument": ("Skyport/DK_CircusMonument_L2.fbx", 1),
    "GateDisc": ("Landmarks/DK_DiscTower_L2.fbx", 1),
    "Skylon": ("Landmarks/DK_Skylon.fbx", 0.45),
    "LinerBerth": ("Landmarks/DK_LinerDock@liner-berth_L2.fbx", 1),
    "OceanLiner": ("Landmarks/DK_OceanLiner_L2.fbx", 1),
    "Patrol104": ("Robots/DK_PatrolBot104_L1.fbx", 1),
    "AvenueArch": ("Landmarks/DK_ParabolicArch@crown-avenue_L2.fbx", 1),
    "CivicCabinet": ("Booths/DK_CivicCabinet_L1.fbx", 1),
    "PoleCamera": ("Signals/DK_CCTVPole_L1.fbx", 1),
    "SquareMast": ("Signals/DK_MastCamera_Lamp_L1.fbx", 1),
    "BoardingShelter": ("Structures/DK_TramCanopy_Play_L2.fbx", 1),
    "CornerTurret": ("Facades/DK_CornerTower_12_L1.fbx", 1),
    "BalconyBay": ("Facades/DK_BalconyBay_8_L2.fbx", 1),
    "GetawaySedan": ("Vehicles/DK_Sedan_Getaway.fbx", 0.72),
    "OfficialSedan": ("Vehicles/DK_Sedan_Official.fbx", 0.72),
    "HarbourTram": ("Vehicles/DK_Tram_L2.fbx", 1),
    "PortWindow": ("Facades/DK_PortholeBay_7_L2.fbx", 1),
}
bpy.ops.wm.read_factory_settings(use_empty=True)
shared = bpy.data.materials.new("Civic surface atlas")
shared.use_nodes = True
vertex_colour = shared.node_tree.nodes.new("ShaderNodeVertexColor")
vertex_colour.layer_name = "Civic tint"
shared.node_tree.links.new(
    vertex_colour.outputs["Color"],
    shared.node_tree.nodes.get("Principled BSDF").inputs["Base Color"],
)
products = []

# The heritage model had glazing across the playable October entrance. Cut the
# opening into its actual room, frame and glass once, keeping the counter behind it.
plan = json.loads((Path(__file__).resolve().parents[1]/"game/records/harbour_plan.json").read_text())["cafe"]
along = plan["rect"][3] / 18.4
door_u = 9.4 + (plan["rect"][1]-plan["doorZ"]) / along
door_bounds = [(door_u-1.32/along, door_u+1.32/along), (1.68, 2.30), (.991, 3.66)]

def open_cafe_door(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    def near(face):
        return all(max(v.co[i] for v in face.verts) >= lo and min(v.co[i] for v in face.verts) <= hi
                   for i, (lo, hi) in enumerate(door_bounds))
    for i, bounds in enumerate(door_bounds):
        for edge in bounds:
            faces = [f for f in bm.faces if near(f) and min(v.co[i] for v in f.verts) < edge < max(v.co[i] for v in f.verts)]
            if not faces: continue
            verts = {v for f in faces for v in f.verts}
            edges = {e for f in faces for e in f.edges}
            point, normal = [0.]*3, [0.]*3
            point[i], normal[i] = edge, 1.
            bmesh.ops.bisect_plane(bm, geom=[*verts,*edges,*faces], plane_co=point, plane_no=normal, dist=1e-6)
    hidden = [f for f in bm.faces if all(lo < f.calc_center_median()[i] < hi for i,(lo,hi) in enumerate(door_bounds))]
    bmesh.ops.delete(bm, geom=hidden, context="FACES")
    bm.to_mesh(mesh)
    bm.free()


def finish(name):
    n = name.lower()
    if any(x in n for x in ("clear glazing", "skylight glass")):
        return 7, (1, 1, 1)
    if "glass" in n:
        return 7, (0.86, 0.95, 1)
    if any(
        x in n
        for x in ("light", "opal", "glow", "lamp", "emitter", "illuminated", "foam")
    ):
        return 12, (1, 1, 1)
    if any(x in n for x in ("water", "jet")):
        return 15, (0.74, 0.97, 1)
    if any(x in n for x in ("silver", "nickel", "chrome")):
        return 3, (1, 1, 1)
    if any(x in n for x in ("champagne", "brass", "gold")):
        return 2, (1, 1, 1)
    if any(x in n for x in ("banner", "cloth", "stripe", "parasol")):
        return (
            (6, (0.80, 0.39, 0.26))
            if "parasol" in n and "coral" in n
            else (8, (1, 1, 1))
        )
    if any(x in n for x in ("petal", "flower")):
        return 13, (1, 0.42, 0.27)
    if any(x in n for x in ("cypress", "leaf", "foliage", "needle", "green", "frond")):
        return 13, (0.42, 0.62, 0.39)
    if any(x in n for x in ("shared live", "furniture")):
        return 9, (1, 1, 1)
    if any(x in n for x in ("straight back wall", "botanical mural", "counter enamel")):
        return 10, (1, 1, 1)
    if any(x in n for x in ("slate", "roof panel")):
        return 11, (1, 1, 1)
    if any(x in n for x in ("coral", "red", "wine", "rose")):
        return 6, (1, 0.38, 0.26)
    if any(x in n for x in ("mint", "seafoam", "turquoise")):
        return 6, (0.40, 0.82, 0.73)
    if any(x in n for x in ("wood", "walnut", "trunk", "bark", "soil")):
        return 4, (0.85, 0.58, 0.40)
    if any(
        x in n for x in ("dark", "charcoal", "bakelite", "bronze", "rubber", "black")
    ):
        return 4, (1, 1, 1)
    if any(x in n for x in ("teal", "petrol", "velvet")):
        return 1, (1, 1, 1)
    if any(x in n for x in ("marble", "ceramic")):
        return 14, (1, 1, 1)
    if any(x in n for x in ("ivory", "cream", "porcelain", "plaster", "white")):
        return 5, (1, 1, 1)
    return 0, (1, 1, 1)


def join(pieces, name):
    bpy.ops.object.select_all(action="DESELECT")
    for piece in pieces:
        piece.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    if len(pieces) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = obj.data.name = name
    products.append(obj)
    return obj


for title, (source, ratio) in sources.items():
    path = source if isinstance(source, Path) else kit / source
    before = set(bpy.context.scene.objects)
    if path.suffix == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(path), use_anim=False)
    else:
        bpy.ops.import_scene.gltf(filepath=str(path))
    imported = set(bpy.context.scene.objects) - before
    roof = []
    opaque = []
    glass = []
    for ob in sorted(imported, key=lambda x: x.name):
        if ob.type != "MESH":
            continue
        reduction = ratio
        if title == "CornerCafe" and ob.name.startswith("room ") and len(ob.data.polygons)>400:
            # The pendants, mouldings, chair legs and counter trim now stay in
            # view outdoors. Simplify those repeated profiles before Godot LODs.
            reduction = .44
        if reduction < 1 and len(ob.data.polygons) > 240:
            mod = ob.modifiers.new("Gameplay reduction", "DECIMATE")
            mod.ratio = reduction
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.modifier_apply(modifier=mod.name)
        transform = ob.matrix_world.copy()
        ob.parent = None
        mesh = ob.data = ob.data.copy()
        mesh.transform(transform)
        ob.matrix_world = Matrix.Identity(4)
        if title == "CornerCafe" and ob.name.startswith("room Cafe ") and any(
            s in ob.name for s in ("clear glazing", "dark bronze frame", "champagne bronze", "limestone PBR", "petrol enamel")
        ):
            open_cafe_door(mesh)
        if title == "CornerCafe" and ob.name.startswith("room "):
            # Stretch the clerestory up to the awning. Keep the seats, counter
            # and register at their original human scale below the spring line.
            for v in mesh.vertices:
                v.co.z += .82 * max(0., min(1., (v.co.z-2.72)/.96))
        originals = [m.name if m else "" for m in mesh.materials]
        # Preserve furniture, artwork and textile UVs; the other surfaces use metre-scale projection.
        if not mesh.uv_layers:
            mesh.uv_layers.new(name="UVMap")
        while len(mesh.uv_layers) > 1:
            mesh.uv_layers.remove(mesh.uv_layers[-1])
        mesh.uv_layers[0].name = "UVMap"
        codes = mesh.uv_layers.new(name="Finish")
        original_colors = mesh.color_attributes.active_color
        source_colors = None
        if original_colors and original_colors.domain == "CORNER":
            source_colors = [tuple(c.color_srgb[:3]) for c in original_colors.data]
        for attribute in list(mesh.color_attributes):
            mesh.color_attributes.remove(attribute)
        colours = mesh.color_attributes.new(
            name="Civic tint", type="BYTE_COLOR", domain="CORNER"
        )
        mesh.color_attributes.active_color = colours
        codes = mesh.uv_layers["Finish"]
        kind_cache = [finish(n) for n in originals] or [(0, (1, 1, 1))]
        for face in mesh.polygons:
            kind, col = kind_cache[face.material_index]
            for loop in face.loop_indices:
                rgb = col
                if (
                    kind == 13
                    and source_colors
                    and max(source_colors[loop]) - min(source_colors[loop]) > 0.08
                ):
                    rgb = source_colors[loop]
                codes.data[loop].uv = ((kind + 0.5) / 16, 0.5)
                colours.data[loop].color_srgb = (*rgb, 1)
            face.material_index = 0
        mesh.materials.clear()
        mesh.materials.append(shared)
        if title == "CornerCafe" and ob.name.lower().startswith("roof "):
            roof.append(ob)
        elif title == "CornerCafe" and all(x[0] == 7 for x in kind_cache):
            glass.append(ob)
        else:
            opaque.append(ob)
    for ob in imported:
        if ob.type != "MESH":
            bpy.data.objects.remove(ob, do_unlink=True)
    join(opaque, title)
    if roof:
        join(roof, title + "Roof")
    if glass:
        join(glass, title + "Glass")
bpy.ops.object.select_all(action="DESELECT")
for ob in products:
    ob.select_set(True)
    print("CIVIC MESH", ob.name, sum(len(f.vertices) - 2 for f in ob.data.polygons))
bpy.context.view_layer.objects.active = products[0]
bpy.ops.export_scene.gltf(
    filepath=str(output),
    use_selection=True,
    export_materials="EXPORT",
    export_all_vertex_colors=True,
    export_texcoords=True,
    export_animations=False,
    export_yup=True,
)
