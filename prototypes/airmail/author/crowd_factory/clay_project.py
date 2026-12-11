"""Project a 4-view orthographic NB3 painted turnaround onto any Harbour crowd FBX UV atlas (pure Blender + NumPy)."""
from __future__ import annotations

import json
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from mesh_kit import fix_d5c_boot  # noqa: E402


def project_4view(meta_path: Path, painted_path: Path, out_prefix: Path, tex_size: int = 1024) -> float:
    meta = json.loads(meta_path.read_text())
    figure = meta.get("figure", "")
    center = Vector(meta["center"])
    ortho_scale = float(meta["ortho_scale"])
    pw, ph = int(meta["panel_w"]), int(meta["panel_h"])
    span_y = ortho_scale
    span_x = ortho_scale * (pw / ph)

    img = bpy.data.images.load(str(painted_path))
    iw, ih = img.size
    assert iw == pw * 4 and ih == ph, f"Expected {pw*4}x{ph}, got {iw}x{ih}"
    px_flat = np.empty(iw * ih * 4, dtype=np.float32)
    img.pixels.foreach_get(px_flat)
    painted_arr = px_flat.reshape(ih, iw, 4)[::-1, :, :3].copy()
    panels = [painted_arr[:, i * pw:(i + 1) * pw, :] for i in range(4)]

    panel_fg = []
    for p in panels:
        bg = np.median(np.vstack([p[:16, :16].reshape(-1, 3), p[:16, -16:].reshape(-1, 3)]), axis=0)
        fg = np.linalg.norm(p - bg[None, None, :], axis=-1) > 0.042
        for _ in range(2):
            er = fg.copy()
            er[1:, :] &= fg[:-1, :]
            er[:-1, :] &= fg[1:, :]
            er[:, 1:] &= fg[:, :-1]
            er[:, :-1] &= fg[:, 1:]
            fg = er
        panel_fg.append(fg)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=meta["fbx"])
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]
    body = next((o for o in meshes if "LOD0" in o.name), meshes[0])
    if figure == "d5c":
        fix_d5c_boot(body, z_cut=0.432)

    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = body.evaluated_get(deps)
    mesh = eval_obj.to_mesh()
    mesh.calc_loop_triangles()
    mw = eval_obj.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    bvh = BVHTree.FromObject(eval_obj, deps)

    uv_layer = mesh.uv_layers.active.data
    verts = [mw @ v.co for v in mesh.vertices]
    v_normals = [(nm @ v.normal).normalized() for v in mesh.vertices]

    pos_buf = np.zeros((tex_size, tex_size, 3), dtype=np.float32)
    nrm_buf = np.zeros((tex_size, tex_size, 3), dtype=np.float32)
    cov_buf = np.zeros((tex_size, tex_size), dtype=bool)

    for tri in mesh.loop_triangles:
        l0, l1, l2 = tri.loops
        uv0, uv1, uv2 = uv_layer[l0].uv, uv_layer[l1].uv, uv_layer[l2].uv
        x0, y0 = uv0.x * (tex_size - 1), (1.0 - uv0.y) * (tex_size - 1)
        x1, y1 = uv1.x * (tex_size - 1), (1.0 - uv1.y) * (tex_size - 1)
        x2, y2 = uv2.x * (tex_size - 1), (1.0 - uv2.y) * (tex_size - 1)

        min_x, max_x = max(0, int(np.floor(min(x0, x1, x2)))), min(tex_size - 1, int(np.ceil(max(x0, x1, x2))))
        min_y, max_y = max(0, int(np.floor(min(y0, y1, y2)))), min(tex_size - 1, int(np.ceil(max(y0, y1, y2))))
        if max_x < min_x or max_y < min_y:
            continue
        denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(denom) < 1e-8:
            continue

        gx, gy = np.meshgrid(np.arange(min_x, max_x + 1, dtype=np.float32), np.arange(min_y, max_y + 1, dtype=np.float32))
        w0 = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / denom
        w1 = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / denom
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        if not inside.any():
            continue

        p0, p1, p2 = (np.array(verts[tri.vertices[k]], dtype=np.float32) for k in range(3))
        n0, n1, n2 = (np.array(v_normals[tri.vertices[k]], dtype=np.float32) for k in range(3))
        iy, ix = np.where(inside)
        a0, a1, a2 = w0[iy, ix, None], w1[iy, ix, None], w2[iy, ix, None]
        py, px = min_y + iy, min_x + ix
        pos_buf[py, px] = a0 * p0 + a1 * p1 + a2 * p2
        n_interp = a0 * n0 + a1 * n1 + a2 * n2
        nrm_buf[py, px] = n_interp / np.maximum(1e-8, np.linalg.norm(n_interp, axis=-1, keepdims=True))
        cov_buf[py, px] = True

    mwi = mw.inverted()
    nm_inv = mwi.to_3x3()
    col_accum = np.zeros((tex_size, tex_size, 3), dtype=np.float32)
    wt_accum = np.zeros((tex_size, tex_size), dtype=np.float32)

    cy, cx = np.where(cov_buf)
    pts_w = pos_buf[cy, cx]
    nrms_w = nrm_buf[cy, cx]

    for vi, vinfo in enumerate(meta["views"]):
        d_cam = np.array(vinfo["dir_to_cam"], dtype=np.float32)
        r_cam = np.array(vinfo["right"], dtype=np.float32)
        u_cam = np.array(vinfo["up"], dtype=np.float32)
        panel = panels[vi]
        fg_mask = panel_fg[vi]

        ndotl = np.sum(nrms_w * d_cam[None, :], axis=-1)
        idxs = np.where(ndotl > 0.15)[0]
        if len(idxs) == 0:
            continue

        rel = pts_w[idxs] - np.array(center, dtype=np.float32)[None, :]
        px_i = np.clip(np.rint((np.sum(rel * r_cam[None, :], axis=-1) / span_x + 0.5) * (pw - 1)).astype(np.int32), 0, pw - 1)
        py_i = np.clip(np.rint((0.5 - np.sum(rel * u_cam[None, :], axis=-1) / span_y) * (ph - 1)).astype(np.int32), 0, ph - 1)

        in_fg = fg_mask[py_i, px_i]
        idxs, px_i, py_i = idxs[in_fg], px_i[in_fg], py_i[in_fg]
        if len(idxs) == 0:
            continue

        ray_dir_obj = (nm_inv @ Vector(d_cam)).normalized()
        vis = np.zeros(len(idxs), dtype=bool)
        for k, idx_val in enumerate(idxs):
            origin_obj = mwi @ (Vector(pts_w[idx_val]) + Vector(d_cam) * 0.008)
            vis[k] = (bvh.ray_cast(origin_obj, ray_dir_obj, 4.0)[0] is None)

        idxs, px_i, py_i = idxs[vis], px_i[vis], py_i[vis]
        if len(idxs) == 0:
            continue

        w = np.power(np.clip(ndotl[idxs], 0.0, 1.0), 4.0)
        if vi in (0, 2):
            w *= 1.35
        ty, tx = cy[idxs], cx[idxs]
        col_accum[ty, tx] += panel[py_i, px_i] * w[:, None]
        wt_accum[ty, tx] += w

    valid = wt_accum > 1e-6
    raw_rgb = np.zeros((tex_size, tex_size, 3), dtype=np.float32)
    raw_rgb[valid] = col_accum[valid] / wt_accum[valid, None]

    out_prefix.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(str(out_prefix) + "_proj.npz", rgb=raw_rgb, valid=valid, cov=cov_buf)
    cov = float(valid[cov_buf].mean() * 100.0)
    print(f"{figure or out_prefix.name}: direct visible UV coverage = {cov:.1f}%")
    return cov


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    project_4view(Path(args[0]), Path(args[1]), Path(args[2]), int(args[3]) if len(args) > 3 else 1024)
