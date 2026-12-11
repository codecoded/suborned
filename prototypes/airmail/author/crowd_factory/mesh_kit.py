"""Blender mesh fixes and procedural 1950s retro-future crowd accessories (all UV-coordinated to the figure's tile)."""
from __future__ import annotations

import math
import bmesh
import bpy
from mathutils import Matrix, Vector


def fix_d5c_boot(obj, z_cut: float = 0.432) -> None:
    """Replace d5c's mangled +X left boot below z_cut with a bisected, center-aligned mirror of the clean right boot."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    mw = obj.matrix_world
    mwi = mw.inverted()

    def calf_center(sign: float) -> Vector:
        pts = [mw @ v.co for v in bm.verts if (mw @ v.co).x * sign > 0.01 and abs((mw @ v.co).z - z_cut) < 0.045]
        return sum(pts, Vector()) / max(1, len(pts))

    left_c = calf_center(1.0)
    right_c = calf_center(-1.0)

    plane_co = mwi @ Vector((0.0, 0.0, z_cut))
    plane_no = (mwi.to_3x3() @ Vector((0.0, 0.0, 1.0))).normalized()
    geom_below = [e for e in bm.edges if any((mw @ v.co).z < z_cut + 0.08 for v in e.verts)]
    geom_below += [f for f in bm.faces if any((mw @ v.co).z < z_cut + 0.08 for v in f.verts)]
    bmesh.ops.bisect_plane(bm, geom=geom_below, plane_co=plane_co, plane_no=plane_no)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    def face_center_w(f) -> Vector:
        return mw @ f.calc_center_median()

    left_faces = [f for f in bm.faces if face_center_w(f).x > 0.0 and face_center_w(f).z < z_cut - 1e-4]
    right_faces = [f for f in bm.faces if face_center_w(f).x < 0.0 and face_center_w(f).z < z_cut - 1e-4]
    if not left_faces or not right_faces:
        bm.free()
        return

    vg_names = {g.index: g.name for g in obj.vertex_groups}
    vg_by_name = {g.name: g.index for g in obj.vertex_groups}
    vg_swap = {}
    for idx, name in vg_names.items():
        if "Right" in name:
            vg_swap[idx] = vg_by_name.get(name.replace("Right", "Left"), idx)
        elif "Left" in name:
            vg_swap[idx] = vg_by_name.get(name.replace("Left", "Right"), idx)
        else:
            vg_swap[idx] = idx

    deform_layer = bm.verts.layers.deform.active
    uv_layer = bm.loops.layers.uv.active
    dy = left_c.y - right_c.y

    vert_map = {}
    new_faces = []
    for f in right_faces:
        new_verts = []
        for v in reversed(f.verts):
            if v.index not in vert_map:
                w = mw @ v.co
                w.x = left_c.x - (w.x - right_c.x)
                w.y = w.y + dy
                nv = bm.verts.new(mwi @ w)
                if deform_layer is not None:
                    src_w = v[deform_layer]
                    dst_w = nv[deform_layer]
                    for gi, weight in src_w.items():
                        dst_w[vg_swap.get(gi, gi)] = weight
                vert_map[v.index] = nv
            new_verts.append(vert_map[v.index])
        try:
            nf = bm.faces.new(new_verts)
            nf.smooth = f.smooth
            nf.material_index = f.material_index
            if uv_layer is not None:
                for dst_loop, src_loop in zip(nf.loops, reversed(f.loops)):
                    dst_loop[uv_layer].uv = src_loop[uv_layer].uv.copy()
            new_faces.append(nf)
        except ValueError:
            pass

    bmesh.ops.delete(bm, geom=left_faces, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")

    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.004)
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in new_faces if f.is_valid])
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _pt_seg_dist(p: Vector, a: Vector, b: Vector) -> tuple[float, float]:
    """Return (distance, t in [0,1]) from point p to segment a->b."""
    ab = b - a
    denom = ab.length_squared
    if denom < 1e-10:
        return (p - a).length, 0.0
    t = max(0.0, min(1.0, (p - a).dot(ab) / denom))
    proj = a + ab * t
    return (p - proj).length, t


def fix_arm_skin_weights(obj, rig) -> int:
    """Remove cross-contaminated Spine/Hips weights from arm/elbow vertices and Arm weights from torso/hip vertices."""
    rmw = rig.matrix_world
    omw = obj.matrix_world
    bones = rig.data.bones

    def segs(names: tuple[str, ...]) -> list[tuple[str, Vector, Vector]]:
        out = []
        for n in names:
            b = bones.get(n)
            if b is not None:
                out.append((n, rmw @ b.head_local, rmw @ b.tail_local))
        return out

    l_arm_segs = segs(("LeftArm", "LeftForeArm", "LeftHand"))
    r_arm_segs = segs(("RightArm", "RightForeArm", "RightHand"))
    body_segs = segs(("Hips", "Spine", "Spine1", "Spine2", "LeftUpLeg", "RightUpLeg"))
    if not l_arm_segs or not r_arm_segs or not body_segs:
        return 0

    armpit_z = min(l_arm_segs[0][1].z, r_arm_segs[0][1].z) - 0.08
    vg_name = {g.index: g.name for g in obj.vertex_groups}
    vg_idx = {g.name: g.index for g in obj.vertex_groups}
    arm_set = {"LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"}
    body_set = {"Hips", "Spine", "Spine1", "Spine2", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"}

    fixed = 0
    for v in obj.data.vertices:
        co = omw @ v.co
        if co.z >= armpit_z:
            continue
        dl_list = [(_pt_seg_dist(co, a, b)[0], n, _pt_seg_dist(co, a, b)[1]) for n, a, b in l_arm_segs]
        dr_list = [(_pt_seg_dist(co, a, b)[0], n, _pt_seg_dist(co, a, b)[1]) for n, a, b in r_arm_segs]
        db_list = [(_pt_seg_dist(co, a, b)[0], n, _pt_seg_dist(co, a, b)[1]) for n, a, b in body_segs]
        dl, dl_bone, dl_t = min(dl_list, key=lambda x: x[0])
        dr, dr_bone, dr_t = min(dr_list, key=lambda x: x[0])
        db, db_bone, _ = min(db_list, key=lambda x: x[0])

        cur = {vg_name[g.group]: g.weight for g in v.groups if g.weight > 1e-4}
        arm_w = sum(val for k, val in cur.items() if k in arm_set)
        body_w = sum(val for k, val in cur.items() if k in body_set)

        new_w = None
        # Case 1: Vertex sits cleanly on Left or Right arm/elbow, but has Spine/Hips weights pulling it back
        if dl < 0.085 and dl < db * 0.78 and body_w > 0.02:
            kept = {k: val for k, val in cur.items() if k not in body_set}
            if sum(kept.values()) < 0.2:
                kept = {dl_bone: 1.0}
            new_w = kept
        elif dr < 0.085 and dr < db * 0.78 and body_w > 0.02:
            kept = {k: val for k, val in cur.items() if k not in body_set}
            if sum(kept.values()) < 0.2:
                kept = {dr_bone: 1.0}
            new_w = kept
        # Case 2: Vertex sits cleanly on lower torso/hip/thigh, but has stray Arm/ForeArm/Hand weights
        elif co.z < armpit_z - 0.06 and db < dl * 0.75 and db < dr * 0.75 and arm_w > 0.02:
            kept = {k: val for k, val in cur.items() if k not in arm_set}
            if sum(kept.values()) < 0.2:
                kept = {db_bone: 1.0}
            new_w = kept

        if new_w is not None:
            tot = sum(new_w.values())
            if tot > 1e-6:
                for g in list(v.groups):
                    obj.vertex_groups[g.group].remove([v.index])
                for bname, weight in new_w.items():
                    if bname in vg_idx:
                        obj.vertex_groups[vg_idx[bname]].add([v.index], weight / tot, "REPLACE")
                fixed += 1

    obj.data.update()
    return fixed


def soften_spiky_hands(obj, rig, max_reach: float = 0.095) -> int:
    """Tame aggressively decimated Tripo LOD1 finger spikes into clean closed gloved hands."""
    rmw = rig.matrix_world
    omw = obj.matrix_world
    omwi = omw.inverted()
    vg_name = {g.index: g.name for g in obj.vertex_groups}
    adjusted = 0
    for side in ("Left", "Right"):
        b = rig.data.bones.get(f"{side}Hand")
        if b is None:
            continue
        wrist = rmw @ b.head_local
        bdir = ((rmw @ b.tail_local) - wrist)
        if bdir.length < 1e-5:
            continue
        bdir.normalize()
        palm = wrist + bdir * 0.052
        for v in obj.data.vertices:
            hw = sum(g.weight for g in v.groups if vg_name.get(g.group) == f"{side}Hand")
            if hw < 0.65:
                continue
            co = omw @ v.co
            along = (co - wrist).dot(bdir)
            if along > max_reach:
                # Pull extreme pointy finger tips gently back toward palm without collapsing the hand
                excess = along - max_reach
                co = co - bdir * (excess * 0.58)
                # Slightly narrow splayed claw spread perpendicular to palm axis
                perp = (co - palm) - bdir * (co - palm).dot(bdir)
                if perp.length > 0.032:
                    co = co - perp * 0.25
                v.co = omwi @ co
                adjusted += 1
    obj.data.update()
    return adjusted


def _sample_region_uv(bm, mw: Matrix, z_lo: float, z_hi: float) -> tuple[float, float]:
    """Sample a clean UV coordinate from the figure itself (e.g. shoes for leather props, torso for matching hats)."""
    uv_layer = bm.loops.layers.uv.active
    if uv_layer is None:
        return (0.5, 0.5)
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        if z_lo <= c.z <= z_hi:
            uv = f.loops[0][uv_layer].uv
            return (float(uv.x), float(uv.y))
    return (0.5, 0.5)


def _bone_world_head(rig, bone_name: str) -> Vector | None:
    b = rig.data.bones.get(bone_name)
    if b is None:
        return None
    return rig.matrix_world @ b.head_local


def _add_prop_bmesh(obj, rig, bone_name: str, prop_bm: bmesh.types.BMesh, uv_xy: tuple[float, float]) -> None:
    """Merge a world-space procedural prop bmesh into obj, rigged 100% to bone_name with UV at uv_xy."""
    vg = obj.vertex_groups.get(bone_name) or obj.vertex_groups.new(name=bone_name)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    deform = bm.verts.layers.deform.active or bm.verts.layers.deform.new()
    uv_layer = bm.loops.layers.uv.active or bm.loops.layers.uv.new()
    mwi = obj.matrix_world.inverted()

    vmap = {}
    for v in prop_bm.verts:
        nv = bm.verts.new(mwi @ v.co)
        nv[deform][vg.index] = 1.0
        vmap[v.index] = nv
    added_faces = []
    for f in prop_bm.faces:
        try:
            nf = bm.faces.new([vmap[v.index] for v in f.verts])
            nf.smooth = False
            for loop in nf.loops:
                loop[uv_layer].uv = uv_xy
            added_faces.append(nf)
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(bm, faces=added_faces)
    bm.to_mesh(obj.data)
    bm.free()
    prop_bm.free()
    obj.data.update()


def attach_briefcase(obj, rig, side: str = "Right") -> None:
    """Attach a sleek 1950s leather commuter briefcase to LeftHand or RightHand, UV-matched to the figure's shoes."""
    bone = f"{side}Hand"
    hand = _bone_world_head(rig, bone)
    if hand is None:
        return
    bm_read = bmesh.new()
    bm_read.from_mesh(obj.data)
    uv_xy = _sample_region_uv(bm_read, obj.matrix_world, 0.01, 0.08)
    bm_read.free()

    pbm = bmesh.new()
    # Sleek mid-century attache case hanging below hand (0.075 thick x 0.38 long x 0.27 tall)
    mat_body = Matrix.Translation(hand + Vector((0.02 if side == "Left" else -0.02, 0.0, -0.19))) @ Matrix.Diagonal((0.075, 0.38, 0.27, 1.0))
    bmesh.ops.create_cube(pbm, size=1.0, matrix=mat_body)
    mat_handle = Matrix.Translation(hand + Vector((0.02 if side == "Left" else -0.02, 0.0, -0.035))) @ Matrix.Diagonal((0.025, 0.12, 0.04, 1.0))
    bmesh.ops.create_cube(pbm, size=1.0, matrix=mat_handle)
    _add_prop_bmesh(obj, rig, bone, pbm, uv_xy)


def attach_fedora(obj, rig) -> None:
    """Attach a low-poly 1950s fedora hat to Head, UV-matched to the figure's coat/suit fabric."""
    head_top = _bone_world_head(rig, "HeadTop_End") or _bone_world_head(rig, "Head")
    if head_top is None:
        return
    bm_read = bmesh.new()
    bm_read.from_mesh(obj.data)
    uv_xy = _sample_region_uv(bm_read, obj.matrix_world, 1.05, 1.32)
    bm_read.free()

    base_z = head_top.z - 0.045
    center = Vector((head_top.x, head_top.y, base_z))
    pbm = bmesh.new()
    # Slight forward tilt (-Y is forward in Blender FBX)
    tilt = Matrix.Translation(center) @ Matrix.Rotation(math.radians(-7.0), 4, "X")
    # Brim (oval disc)
    bmesh.ops.create_cone(
        pbm, cap_ends=True, cap_tris=False, segments=14,
        radius1=0.175, radius2=0.165, depth=0.012,
        matrix=tilt @ Matrix.Diagonal((0.92, 1.12, 1.0, 1.0)),
    )
    # Crown (tapered cylinder)
    bmesh.ops.create_cone(
        pbm, cap_ends=True, cap_tris=False, segments=14,
        radius1=0.105, radius2=0.082, depth=0.105,
        matrix=tilt @ Matrix.Translation(Vector((0.0, 0.0, 0.055))) @ Matrix.Diagonal((0.90, 1.08, 1.0, 1.0)),
    )
    _add_prop_bmesh(obj, rig, "Head", pbm, uv_xy)


def attach_handbag(obj, rig, side: str = "Left") -> None:
    """Attach a structured 1950s trapezoid handbag to LeftHand or RightHand, UV-matched to shoes."""
    bone = f"{side}Hand"
    hand = _bone_world_head(rig, bone)
    if hand is None:
        return
    bm_read = bmesh.new()
    bm_read.from_mesh(obj.data)
    uv_xy = _sample_region_uv(bm_read, obj.matrix_world, 0.01, 0.08)
    bm_read.free()

    pbm = bmesh.new()
    x_off = 0.025 if side == "Left" else -0.025
    bmesh.ops.create_cone(
        pbm, cap_ends=True, cap_tris=False, segments=4,
        radius1=0.14, radius2=0.10, depth=0.19,
        matrix=Matrix.Translation(hand + Vector((x_off, 0.0, -0.15)))
        @ Matrix.Rotation(math.radians(45.0), 4, "Z")
        @ Matrix.Diagonal((0.55, 1.35, 1.0, 1.0)),
    )
    bmesh.ops.create_cube(
        pbm, size=1.0,
        matrix=Matrix.Translation(hand + Vector((x_off, 0.0, -0.03))) @ Matrix.Diagonal((0.02, 0.11, 0.05, 1.0)),
    )
    _add_prop_bmesh(obj, rig, bone, pbm, uv_xy)


ACCESSORIES = {
    "briefcase": attach_briefcase,
    "fedora": attach_fedora,
    "handbag": attach_handbag,
}
