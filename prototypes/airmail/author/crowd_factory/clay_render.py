"""Render an exact 16:9 4-view orthographic untextured clay turnaround (Front | Right | Back | Left) for NB3 costume painting."""
from __future__ import annotations

import json
from pathlib import Path
import sys
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from mesh_kit import fix_d5c_boot  # noqa: E402


def render_clay_views(fbx_path: Path, out_dir: Path, figure_name: str, panel_w: int = 512, panel_h: int = 1152) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = panel_w
    scene.render.resolution_y = panel_h
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("ClayWorld")
    scene.world = world
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.88, 0.88, 0.88, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    bpy.ops.import_scene.fbx(filepath=str(fbx_path))
    meshes = [o for o in scene.objects if o.type == "MESH"]
    body = next((o for o in meshes if "LOD0" in o.name), meshes[0])
    for o in list(scene.objects):
        if o.type == "MESH" and o != body:
            bpy.data.objects.remove(o, do_unlink=True)

    if figure_name == "d5c":
        fix_d5c_boot(body, z_cut=0.432)

    mat = bpy.data.materials.new("NeutralClay")
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.58, 0.57, 0.55, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78
    body.data.materials.clear()
    body.data.materials.append(mat)
    for p in body.data.polygons:
        p.material_index = 0

    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = body.evaluated_get(deps)
    corners = [eval_obj.matrix_world @ Vector(c) for c in eval_obj.bound_box]
    min_c = Vector((min(p.x for p in corners), min(p.y for p in corners), min(p.z for p in corners)))
    max_c = Vector((max(p.x for p in corners), max(p.y for p in corners), max(p.z for p in corners)))
    center = (min_c + max_c) * 0.5
    height = max_c.z - min_c.z
    width = max(max_c.x - min_c.x, max_c.y - min_c.y)
    # Fit both height and arm-span cleanly inside each 512x1152 panel
    ortho_scale = max(height * 1.12, width * (panel_h / panel_w) * 1.08)

    for loc, energy in (
        (center + Vector((0, -3.5, 1.2)), 120),
        (center + Vector((0, 3.5, 1.2)), 120),
        (center + Vector((3.5, 0, 1.2)), 100),
        (center + Vector((-3.5, 0, 1.2)), 100),
    ):
        ld = bpy.data.lights.new("Fill", type="AREA")
        ld.energy = energy
        ld.size = 3.0
        lo = bpy.data.objects.new("Fill", ld)
        scene.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (center - loc).to_track_quat("-Z", "Y").to_euler()

    cam_d = bpy.data.cameras.new("OrthoCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = ortho_scale
    cam = bpy.data.objects.new("OrthoCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    views = (
        ("front", Vector((0, -1, 0))),
        ("right", Vector((1, 0, 0))),
        ("back",  Vector((0, 1, 0))),
        ("left",  Vector((-1, 0, 0))),
    )
    meta = {
        "figure": figure_name,
        "fbx": str(fbx_path),
        "center": list(center),
        "ortho_scale": ortho_scale,
        "panel_w": panel_w,
        "panel_h": panel_h,
        "views": [],
    }
    for vname, direction in views:
        cam.location = center + direction * 3.0
        cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        m3 = cam.matrix_world.to_3x3()
        meta["views"].append({
            "name": vname,
            "dir_to_cam": list(direction),
            "right": list(m3 @ Vector((1, 0, 0))),
            "up": list(m3 @ Vector((0, 1, 0))),
        })
        scene.render.filepath = str(out_dir / f"{figure_name}_clay_{vname}.png")
        bpy.ops.render.render(write_still=True)

    meta_path = out_dir / f"{figure_name}_clay_meta.json"
    meta_path.write_text(json.dumps(meta, indent=2))
    print(f"Rendered 4-view clay for {figure_name} (ortho_scale={ortho_scale:.3f})")
    return meta_path


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    root = Path(args[0]).resolve()
    out_dir = Path(args[1]).resolve()
    figures = args[2:]
    for fig in figures:
        fbx = root / "unity/Assets/Suborned/People/Figures" / fig / f"{fig}.fbx"
        render_clay_views(fbx, out_dir, fig)
