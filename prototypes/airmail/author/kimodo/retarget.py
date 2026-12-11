"""Retarget sliced NVIDIA Kimodo SOMA/SMPL-X gait loops onto Harbour's Godot NPC GLBs."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile

import numpy as np
from scipy.spatial.transform import Rotation as R

AUTHOR_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AUTHOR_DIR / "operatives"))
sys.path.insert(0, str(AUTHOR_DIR))

from motion_rig import Asset, align, turn, unit  # noqa: E402
from loop_slice import SlicedLoop, find_joint, load_kimodo_npz, slice_gait_loop, slice_stationary_loop  # noqa: E402


# Canonical bone -> aliases across SOMA77, SOMA30, SMPL-X, Mixamo, and Unity/Humanoid rigs.
SOURCE_ALIASES = {
    "hips": ("Hips", "pelvis_skel", "Pelvis", "Root"),
    "spine": ("Spine", "spine1", "Spine1", "Abdomen"),
    "spine1": ("Spine1", "spine2", "Spine2", "LowerChest"),
    "spine2": ("Spine2", "Chest", "chest", "Spine3", "UpperChest"),
    "neck": ("Neck2", "Neck", "neck", "Neck1"),
    "head": ("Head", "head"),
    "head_top": ("HeadTop_End", "HeadEnd", "head_end", "Jaw"),
    "l_shoulder": ("LeftShoulder", "left_shoulder", "left_collar", "L_Collar"),
    "l_arm": ("LeftArm", "LeftUpperArm", "left_upper_arm", "left_arm", "L_Shoulder"),
    "l_forearm": ("LeftForeArm", "LeftLowerArm", "left_lower_arm", "left_forearm", "L_Elbow"),
    "l_hand": ("LeftHand", "left_hand", "L_Wrist"),
    "r_shoulder": ("RightShoulder", "right_shoulder", "right_collar", "R_Collar"),
    "r_arm": ("RightArm", "RightUpperArm", "right_upper_arm", "right_arm", "R_Shoulder"),
    "r_forearm": ("RightForeArm", "RightLowerArm", "right_lower_arm", "right_forearm", "R_Elbow"),
    "r_hand": ("RightHand", "right_hand", "R_Wrist"),
    "l_upleg": ("LeftUpLeg", "LeftUpperLeg", "left_thigh", "left_upleg", "L_Hip"),
    "l_leg": ("LeftLeg", "LeftLowerLeg", "left_shin", "left_leg", "L_Knee"),
    "l_foot": ("LeftFoot", "left_foot", "L_Ankle"),
    "l_toe": ("LeftToeBase", "LeftToes", "left_toe", "left_toebase", "L_Foot"),
    "r_upleg": ("RightUpLeg", "RightUpperLeg", "right_thigh", "right_upleg", "R_Hip"),
    "r_leg": ("RightLeg", "RightLowerLeg", "right_shin", "right_leg", "R_Knee"),
    "r_foot": ("RightFoot", "right_foot", "R_Ankle"),
    "r_toe": ("RightToeBase", "RightToes", "right_toe", "right_toebase", "R_Foot"),
}

TARGET_ALIASES = {
    "hips": ("Hips",),
    "spine": ("Spine",),
    "spine1": ("Spine1", "Extra_3"),
    "spine2": ("Spine2", "Chest"),
    "neck": ("Neck",),
    "head": ("Head",),
    "head_top": ("HeadTop_End",),
    "l_shoulder": ("LeftShoulder",),
    "l_arm": ("LeftArm", "LeftUpperArm"),
    "l_forearm": ("LeftForeArm", "LeftLowerArm"),
    "l_hand": ("LeftHand",),
    "r_shoulder": ("RightShoulder",),
    "r_arm": ("RightArm", "RightUpperArm"),
    "r_forearm": ("RightForeArm", "RightLowerArm"),
    "r_hand": ("RightHand",),
    "l_upleg": ("LeftUpLeg", "LeftUpperLeg"),
    "l_leg": ("LeftLeg", "LeftLowerLeg"),
    "l_foot": ("LeftFoot",),
    "l_toe": ("LeftToeBase", "LeftToes"),
    "r_upleg": ("RightUpLeg", "RightUpperLeg"),
    "r_leg": ("RightLeg", "RightLowerLeg"),
    "r_foot": ("RightFoot",),
    "r_toe": ("RightToeBase", "RightToes"),
}

# Topological joint order for full 3D global-rotation retargeting (SOMA30/77 -> Mixamo).
ROT_JOINTS = (
    "hips", "spine", "spine1", "spine2", "neck", "head",
    "l_shoulder", "l_arm", "l_forearm", "l_hand",
    "r_shoulder", "r_arm", "r_forearm", "r_hand",
    "l_upleg", "l_leg", "l_foot",
    "r_upleg", "r_leg", "r_foot",
)

# Limbs adjusted from target A-pose into canonical T-pose (+X left arm, -X right arm, -Y legs).
TPOSE_TARGETS = (
    ("l_arm", "l_forearm", np.array([1.0, 0.0, 0.0])),
    ("l_forearm", "l_hand", np.array([1.0, 0.0, 0.0])),
    ("r_arm", "r_forearm", np.array([-1.0, 0.0, 0.0])),
    ("r_forearm", "r_hand", np.array([-1.0, 0.0, 0.0])),
    ("l_upleg", "l_leg", np.array([0.0, -1.0, 0.0])),
    ("l_leg", "l_foot", np.array([0.0, -1.0, 0.0])),
    ("r_upleg", "r_leg", np.array([0.0, -1.0, 0.0])),
    ("r_leg", "r_foot", np.array([0.0, -1.0, 0.0])),
)


def _canonical_tpose_bases(rest, tgt: dict[str, int]) -> dict[int, np.ndarray]:
    """Lift an A-pose target rig into canonical T-pose and capture each joint's world basis."""
    tp = rest.clone()
    for parent_k, child_k, goal_dir in TPOSE_TARGETS:
        if parent_k not in tgt or child_k not in tgt:
            continue
        p_idx, c_idx = tgt[parent_k], tgt[child_k]
        cur_dir = tp.xyz[c_idx] - tp.xyz[p_idx]
        if np.linalg.norm(cur_dir) < 1e-5:
            continue
        delta = align(cur_dir, goal_dir)
        _set_world_rot(tp, p_idx, delta @ tp.basis[p_idx])
    return {idx: tp.basis[idx].copy() for idx in tgt.values()}


# Parent -> child pairs driven in topological order via world-space direction alignment (fallback).
BONE_CHAINS = (
    ("spine", "spine1"),
    ("spine1", "spine2"),
    ("spine2", "neck"),
    ("neck", "head"),
    ("l_upleg", "l_leg"),
    ("l_leg", "l_foot"),
    ("l_foot", "l_toe"),
    ("r_upleg", "r_leg"),
    ("r_leg", "r_foot"),
    ("r_foot", "r_toe"),
    ("l_shoulder", "l_arm"),
    ("l_arm", "l_forearm"),
    ("l_forearm", "l_hand"),
    ("r_shoulder", "r_arm"),
    ("r_arm", "r_forearm"),
    ("r_forearm", "r_hand"),
)


def _set_world_rot(pose, idx: int, world: np.ndarray) -> None:
    parent = pose.asset.parent.get(idx)
    if parent is None:
        pose.rot[idx] = world
    else:
        pose.rot[idx] = pose.basis[parent].T @ world
    pose.subtree(idx)


def _orthonormal_frame(left_vec: np.ndarray, up_vec: np.ndarray) -> np.ndarray:
    x = unit(left_vec)
    y = unit(up_vec - x * np.dot(up_vec, x))
    z = unit(np.cross(x, y))
    return np.column_stack((x, y, z))


def _resolve_map(names: list[str], aliases: dict[str, tuple[str, ...]]) -> dict[str, int]:
    resolved = {}
    for key, opts in aliases.items():
        idx = find_joint(names, opts)
        if idx is not None:
            resolved[key] = idx
    return resolved


def _leg_length(xyz: np.ndarray, m: dict[str, int]) -> float:
    lengths = []
    for side in ("l", "r"):
        a, b, c = m.get(f"{side}_upleg"), m.get(f"{side}_leg"), m.get(f"{side}_foot")
        if a is not None and b is not None and c is not None:
            lengths.append(float(np.linalg.norm(xyz[b] - xyz[a]) + np.linalg.norm(xyz[c] - xyz[b])))
    if not lengths:
        raise ValueError("Skeleton is missing leg joints needed to measure leg length")
    return float(np.mean(lengths))


def _extract_axis_twist(delta_mat: np.ndarray, axis: np.ndarray) -> float:
    axis = unit(axis)
    rv = R.from_matrix(delta_mat).as_rotvec()
    return float(np.dot(rv, axis))


def retarget_loop_to_asset(loop: SlicedLoop, asset: Asset) -> tuple[list, np.ndarray, float]:
    tgt_names = [n.get("name", "") for n in asset.nodes]
    src = _resolve_map(loop.joint_names, SOURCE_ALIASES)
    tgt = _resolve_map(tgt_names, TARGET_ALIASES)

    for required in ("hips", "l_upleg", "l_leg", "l_foot", "r_upleg", "r_leg", "r_foot"):
        if required not in src:
            raise ValueError(f"Kimodo clip missing required joint '{required}' (names: {loop.joint_names[:16]})")
        if required not in tgt:
            raise ValueError(f"Target GLB missing required joint '{required}'")

    rest = asset.pose(None)
    tgt_leg = _leg_length(rest.xyz, tgt)
    src_leg = _leg_length(loop.joints[0], src)
    leg_scale = tgt_leg / max(src_leg, 1e-4)

    spine_tgt = tgt.get("spine") or tgt.get("spine2")
    spine_src = src.get("spine") or src.get("spine2")
    tgt_hip_frame = _orthonormal_frame(
        rest.xyz[tgt["l_upleg"]] - rest.xyz[tgt["r_upleg"]],
        rest.xyz[spine_tgt] - rest.xyz[tgt["hips"]],
    )
    src_hips_mean = loop.joints[:, src["hips"]].mean(axis=0)
    src_foot_floor = float(min(loop.joints[:, src["l_foot"], 1].min(), loop.joints[:, src["r_foot"], 1].min()))
    tgt_foot_rest = float(min(rest.xyz[tgt["l_foot"], 1], rest.xyz[tgt["r_foot"], 1]))
    use_global_rot = loop.global_rot is not None
    tpose_basis = _canonical_tpose_bases(rest, tgt) if use_global_rot else None
    rest_src = loop.rest_global_rot

    n_frames = len(loop.joints)
    poses = []
    for t in range(n_frames):
        p = rest.clone()
        sj = loop.joints[t]

        if use_global_rot:
            # Full 3D orientation transfer from Kimodo global_rot_mats (preserves elbow/knee twist,
            # wrist roll, torso counter-rotation, and exact head gaze with zero rest-pose droop).
            for k in ROT_JOINTS:
                if k not in src or k not in tgt:
                    continue
                s_idx, t_idx = src[k], tgt[k]
                g_rot = loop.global_rot[t, s_idx]
                world_delta = g_rot @ rest_src[s_idx].T if rest_src is not None else g_rot
                _set_world_rot(p, t_idx, world_delta @ tpose_basis[t_idx])
                if k == "hips":
                    hip_y_above_floor = (sj[src["hips"], 1] - src_foot_floor) * leg_scale
                    desired_hip = np.array([
                        rest.xyz[tgt["hips"], 0] + (sj[src["hips"], 0] - src_hips_mean[0]) * leg_scale,
                        tgt_foot_rest + hip_y_above_floor,
                        rest.xyz[tgt["hips"], 2] + (sj[src["hips"], 2] - src_hips_mean[2]) * leg_scale,
                    ])
                    p.move(tgt["hips"], desired_hip - p.xyz[tgt["hips"]])
            poses.append(p)
            continue

        # Fallback when only 3D joint positions are available (no global_rot_mats):
        # 1. Pelvis orientation from hip triangle (independent of bind rotation conventions)
        src_hip_frame = _orthonormal_frame(
            sj[src["l_upleg"]] - sj[src["r_upleg"]],
            sj[spine_src] - sj[src["hips"]],
        )
        hip_delta = src_hip_frame @ tgt_hip_frame.T
        _set_world_rot(p, tgt["hips"], hip_delta @ rest.basis[tgt["hips"]])

        # 2. Pelvis in-place translation (vertical height from floor + scaled lateral/fore-aft sway)
        hip_y_above_floor = (sj[src["hips"], 1] - src_foot_floor) * leg_scale
        desired_hip = np.array([
            rest.xyz[tgt["hips"], 0] + (sj[src["hips"], 0] - src_hips_mean[0]) * leg_scale,
            tgt_foot_rest + hip_y_above_floor,
            rest.xyz[tgt["hips"], 2] + (sj[src["hips"], 2] - src_hips_mean[2]) * leg_scale,
        ])
        p.move(tgt["hips"], desired_hip - p.xyz[tgt["hips"]])

        # 3. Direction-aligned spine, legs, and arms
        for parent_k, child_k in BONE_CHAINS:
            if parent_k not in src or child_k not in src or parent_k not in tgt or child_k not in tgt:
                continue
            tp, tc = tgt[parent_k], tgt[child_k]
            cur_dir = p.xyz[tc] - p.xyz[tp]
            src_dir = sj[src[child_k]] - sj[src[parent_k]]
            if np.linalg.norm(cur_dir) < 1e-5 or np.linalg.norm(src_dir) < 1e-5:
                continue
            delta = align(cur_dir, src_dir)
            _set_world_rot(p, tp, delta @ p.basis[tp])

        poses.append(p)

    times = np.linspace(0.0, loop.period_s, n_frames)
    scaled_stride_m = loop.stride_m * leg_scale
    return poses, times, scaled_stride_m


def replace_clips_in_glb(
    src_glb: Path,
    out_glb: Path,
    clip_specs: dict[str, tuple[Path, str]],
    skeleton_meta: Path | None = None,
) -> dict[str, dict]:
    asset = Asset(src_glb, authoring=False)
    asset.path = out_glb
    out_glb.parent.mkdir(parents=True, exist_ok=True)

    # Remove old animations we are replacing so crowd_bake picks up the new Kimodo clips
    replacing = set(clip_specs.keys())
    asset.doc["animations"] = [a for a in asset.doc.get("animations", []) if a.get("name") not in replacing]

    metrics = {}
    for clip_name, (npz_path, gait_kind) in clip_specs.items():
        raw_clip = load_kimodo_npz(npz_path, skeleton_meta=skeleton_meta)
        if gait_kind in ("walk", "run", "jog"):
            loop = slice_gait_loop(raw_clip, kind=gait_kind)
        else:
            loop = slice_stationary_loop(raw_clip, kind=gait_kind)
        poses, times, stride_m = retarget_loop_to_asset(loop, asset)
        asset.animation(clip_name, poses, times)
        metrics[clip_name] = {
            "source": str(npz_path.name),
            "stride_m": round(stride_m, 3),
            "period_s": round(loop.period_s, 3),
            "frames": len(poses),
            "seam_error_m": round(loop.seam_error_m, 4),
        }

    asset.save()
    return metrics


def _unpack_if_zip(pack_path: Path, tmp_dir: Path) -> Path:
    if pack_path.is_file() and pack_path.suffix == ".zip":
        with zipfile.ZipFile(pack_path) as zf:
            zf.extractall(tmp_dir)
        return tmp_dir
    return pack_path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--single", type=Path, help="Retarget a single Kimodo .npz onto --target GLB")
    parser.add_argument("--target", type=Path, help="Target .glb when using --single")
    parser.add_argument("--clip", default="walk", help="Clip name to write when using --single (walk|run)")
    parser.add_argument("--out", type=Path, help="Output .glb when using --single")
    parser.add_argument("--pack", type=Path, help="Kimodo zip or folder containing manifest.json + clips/")
    parser.add_argument("--source-glbs", type=Path, help="Directory with crowd figure .glb files (d2m.glb, ...)")
    parser.add_argument("--out-glbs", type=Path, help="Directory to write updated NPC .glb files")
    parser.add_argument("--bake-crowd", type=Path, help="Optional output dir to run crowd_bake.py into (e.g. prototypes/airmail/game/assets)")
    parser.add_argument("--skeleton-meta", type=Path, help="Optional skeleton_meta.json fallback")
    args = parser.parse_args()

    if args.single:
        if not args.target or not args.out:
            parser.error("--single requires --target and --out")
        res = replace_clips_in_glb(args.target, args.out, {args.clip: (args.single, args.clip)}, args.skeleton_meta)
        print(json.dumps(res, indent=2))
        return

    if not args.pack or not args.source_glbs or not args.out_glbs:
        parser.error("Provide either --single/--target/--out or --pack/--source-glbs/--out-glbs")

    with tempfile.TemporaryDirectory() as tmp:
        pack_dir = _unpack_if_zip(args.pack, Path(tmp))
        manifest_path = pack_dir / "manifest.json"
        if not manifest_path.is_file():
            raise FileNotFoundError(f"Expected manifest.json inside {args.pack}")
        manifest = json.loads(manifest_path.read_text())
        meta = args.skeleton_meta or (pack_dir / "skeleton_meta.json")
        if not meta.is_file():
            meta = None

        args.out_glbs.mkdir(parents=True, exist_ok=True)
        stride_report = {}
        assignments = manifest.get("assignments", {})
        for glb_src in sorted(args.source_glbs.glob("*.glb")):
            outfit = glb_src.stem
            out_glb = args.out_glbs / glb_src.name
            if outfit not in assignments:
                shutil.copy2(glb_src, out_glb)
                continue
            specs = {clip: (pack_dir / rel, clip) for clip, rel in assignments[outfit].items()}
            stride_report[outfit] = replace_clips_in_glb(glb_src, out_glb, specs, meta)
            print(f"{outfit}: {stride_report[outfit]}")

        report_path = args.out_glbs / "kimodo_strides.json"
        report_path.write_text(json.dumps(stride_report, indent=2))
        print(f"Wrote {report_path}")

        if args.bake_crowd:
            import crowd_bake
            wardrobe = args.bake_crowd / "street_wardrobe.jpg"
            saved_wardrobe = None
            if wardrobe.is_file():
                from PIL import Image
                with Image.open(wardrobe) as wim:
                    if wim.size[1] > 1024:
                        saved_wardrobe = wardrobe.read_bytes()
            crowd_bake.bake(args.out_glbs, args.bake_crowd)
            if saved_wardrobe is not None:
                wardrobe.write_bytes(saved_wardrobe)
                print(f"Preserved multi-set {wardrobe} ({len(saved_wardrobe)//1024} KB)")


if __name__ == "__main__":
    main()
