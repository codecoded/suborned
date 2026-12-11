"""Load NVIDIA Kimodo .npz clips and slice a seamless, in-place 2-step gait loop."""
from __future__ import annotations

from dataclasses import dataclass
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation as R


GAIT_WINDOWS = {
    "walk": (0.70, 1.70),
    "run": (0.42, 1.15),
    "jog": (0.50, 1.25),
}


@dataclass
class SlicedLoop:
    joints: np.ndarray          # [N, J, 3] metres, Y-up, +Z travel direction, in-place XZ
    global_rot: np.ndarray | None  # [N, J, 3, 3] aligned to +Z travel direction
    rest_global_rot: np.ndarray | None  # [J, 3, 3]
    joint_names: list[str]
    fps: float
    period_s: float
    stride_m: float
    start_frame: int
    end_frame: int
    seam_error_m: float


def _canon(name: str) -> str:
    return name.lower().replace("_", "").replace("-", "").replace(" ", "")


def find_joint(names: list[str], aliases: tuple[str, ...]) -> int | None:
    lookup = {_canon(n): i for i, n in enumerate(names)}
    for alias in aliases:
        idx = lookup.get(_canon(alias))
        if idx is not None:
            return idx
    return None


def _unwrap_batch(arr: np.ndarray, expected_ndim: int) -> np.ndarray:
    arr = np.asarray(arr, dtype=np.float64)
    if arr.ndim == expected_ndim + 1 and arr.shape[0] == 1:
        arr = arr[0]
    return arr


def load_kimodo_npz(path: Path, skeleton_meta: Path | None = None) -> dict:
    raw = np.load(path, allow_pickle=True)
    joints = _unwrap_batch(raw["posed_joints"], 3)
    if np.ptp(joints[:, :, 1]) > 10.0:
        joints = joints / 100.0  # Kimodo SOMA exports can be in centimetres

    global_rot = _unwrap_batch(raw["global_rot_mats"], 4) if "global_rot_mats" in raw else None
    rest_rot = _unwrap_batch(raw["rest_global_rot_mats"], 3) if "rest_global_rot_mats" in raw else None
    contacts = _unwrap_batch(raw["foot_contacts"], 2) if "foot_contacts" in raw else None
    fps = float(raw["fps"]) if "fps" in raw else 30.0

    names: list[str] = []
    if "joint_names" in raw:
        names = [str(x) for x in raw["joint_names"].tolist()]
    elif skeleton_meta and skeleton_meta.is_file():
        meta = json.loads(skeleton_meta.read_text())
        names = [str(x) for x in meta.get("joint_names", [])]
        if rest_rot is None and "rest_global_rot_mats" in meta:
            rest_rot = np.asarray(meta["rest_global_rot_mats"], dtype=np.float64)
    if not names:
        names = [f"Joint_{i}" for i in range(joints.shape[1])]

    return {
        "joints": joints,
        "global_rot": global_rot,
        "rest_global_rot": rest_rot,
        "contacts": contacts,
        "names": names,
        "fps": fps,
    }


def _strike_candidates(joints: np.ndarray, contacts: np.ndarray | None, left_foot: int, fps: float) -> list[int]:
    n = len(joints)
    lo, hi = int(n * 0.10), int(n * 0.90)
    if hi - lo < 12:
        lo, hi = 0, n - 1
    min_gap = max(6, int(0.32 * fps))
    strikes: list[int] = []

    if contacts is not None and contacts.ndim == 2 and contacts.shape[1] >= 2:
        left_c = np.maximum(contacts[:, 0], contacts[:, 1]) > 0.5
        for t in range(max(1, lo), hi):
            if left_c[t] and not left_c[t - 1]:
                if not strikes or t - strikes[-1] >= min_gap:
                    strikes.append(t)

    if len(strikes) < 2:
        # Fallback: local minima of left-foot height + horizontal speed
        foot = joints[:, left_foot]
        vel = np.linalg.norm(np.diff(foot[:, [0, 2]], axis=0, prepend=foot[:1, [0, 2]]), axis=1) * fps
        score = foot[:, 1] + 0.08 * vel
        strikes = []
        for t in range(max(2, lo), min(n - 2, hi)):
            window = score[max(0, t - 4):min(n, t + 5)]
            if score[t] <= window.min() + 1e-6:
                if not strikes or t - strikes[-1] >= min_gap:
                    strikes.append(t)
    return strikes


def _pose_diff(joints: np.ndarray, root_idx: int, a: int, b: int) -> float:
    pa = joints[a] - np.array([joints[a, root_idx, 0], 0.0, joints[a, root_idx, 2]])
    pb = joints[b] - np.array([joints[b, root_idx, 0], 0.0, joints[b, root_idx, 2]])
    return float(np.sqrt(np.mean(np.sum((pa - pb) ** 2, axis=1))))


def _rot_y(angle: float) -> np.ndarray:
    c, s = np.cos(angle), np.sin(angle)
    return np.array([[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]], dtype=np.float64)


def slice_gait_loop(clip: dict, kind: str = "walk") -> SlicedLoop:
    joints = clip["joints"]
    names = clip["names"]
    fps = clip["fps"]
    n_frames = len(joints)

    root_idx = find_joint(names, ("Hips", "pelvis_skel", "Pelvis", "Root"))
    if root_idx is None:
        root_idx = 0
    left_foot = find_joint(names, ("LeftFoot", "left_foot", "L_Ankle", "L_Foot", "LeftAnkle"))
    if left_foot is None:
        raise ValueError(f"Could not find left foot joint in {names[:15]}...")

    min_s, max_s = GAIT_WINDOWS.get(kind, (0.45, 1.65))
    min_f, max_f = max(8, int(round(min_s * fps))), min(n_frames - 1, int(round(max_s * fps)))
    strikes = _strike_candidates(joints, clip["contacts"], left_foot, fps)

    best: tuple[float, int, int, float] | None = None
    mid = n_frames * 0.5
    for i, a in enumerate(strikes):
        for b in strikes[i + 1:]:
            span = b - a
            if span < min_f or span > max_f:
                continue
            travel = np.linalg.norm(joints[b, root_idx, [0, 2]] - joints[a, root_idx, [0, 2]])
            if travel < 0.30:
                continue
            err = _pose_diff(joints, root_idx, a, b)
            center_bias = 0.015 * abs(0.5 * (a + b) - mid) / max(1.0, n_frames)
            cost = err + center_bias
            if best is None or cost < best[0]:
                best = (cost, a, b, err)

    if best is None:
        # Brute-force steady-state window fallback if strike edges were noisy
        a0 = int(n_frames * 0.25)
        for a in range(a0, max(a0 + 1, int(n_frames * 0.55)), 2):
            for b in range(a + min_f, min(n_frames - 1, a + max_f + 1)):
                travel = np.linalg.norm(joints[b, root_idx, [0, 2]] - joints[a, root_idx, [0, 2]])
                if travel < 0.30:
                    continue
                err = _pose_diff(joints, root_idx, a, b)
                if best is None or err < best[0]:
                    best = (err, a, b, err)

    if best is None:
        raise ValueError(f"Could not find a valid {kind} stride cycle in {n_frames} frames")

    _, a, b, seam_err = best
    seg = joints[a:b + 1].copy()
    seg_rot = clip["global_rot"][a:b + 1].copy() if clip["global_rot"] is not None else None
    n_seg = len(seg)

    # Rotate whole clip around +Y so net horizontal travel aligns with +Z
    delta = seg[-1, root_idx] - seg[0, root_idx]
    stride_m = float(np.hypot(delta[0], delta[2]))
    yaw = np.arctan2(delta[0], delta[2])
    align_y = _rot_y(-yaw)
    seg = np.einsum("ij,tkj->tki", align_y, seg)
    if seg_rot is not None:
        seg_rot = np.einsum("ij,tkjl->tkil", align_y, seg_rot)

    # Remove linear horizontal drift (in-place locomotion) while keeping bounce & lateral sway
    u = np.linspace(0.0, 1.0, n_seg)[:, None, None]
    linear_xz = np.zeros_like(seg[:1, :1, :])
    linear_xz[0, 0, 0] = seg[-1, root_idx, 0] - seg[0, root_idx, 0]
    linear_xz[0, 0, 2] = seg[-1, root_idx, 2] - seg[0, root_idx, 2]
    seg -= u * linear_xz
    mean_xz = seg[:, root_idx, [0, 2]].mean(axis=0)
    seg[:, :, 0] -= mean_xz[0]
    seg[:, :, 2] -= mean_xz[1]

    # Distribute residual end-to-start gap smoothly so frame 0 == frame -1
    gap = seg[-1] - seg[0]
    seg -= u * gap[None, :, :]
    if seg_rot is not None:
        # Smooth rotational seam closure per joint
        n_j = seg_rot.shape[1]
        for j in range(n_j):
            diff_rot = R.from_matrix(seg_rot[0, j] @ seg_rot[-1, j].T)
            rv = diff_rot.as_rotvec()
            for t in range(n_seg):
                frac = t / max(1, n_seg - 1)
                seg_rot[t, j] = R.from_rotvec(rv * frac).as_matrix() @ seg_rot[t, j]

    return SlicedLoop(
        joints=seg,
        global_rot=seg_rot,
        rest_global_rot=clip["rest_global_rot"],
        joint_names=names,
        fps=fps,
        period_s=(b - a) / fps,
        stride_m=stride_m,
        start_frame=a,
        end_frame=b,
        seam_error_m=seam_err,
    )


def slice_stationary_loop(
    clip: dict,
    kind: str = "idle",
    min_s: float = 1.6,
    max_s: float = 3.4,
) -> SlicedLoop:
    """Slice a seamless in-place loop for stationary actions (idle, talk, cower), facing +Z."""
    joints = clip["joints"]
    names = clip["names"]
    fps = clip["fps"]
    n_frames = len(joints)

    root_idx = find_joint(names, ("Hips", "pelvis_skel", "Pelvis", "Root"))
    if root_idx is None:
        root_idx = 0
    l_hip = find_joint(names, ("LeftUpLeg", "LeftUpperLeg", "left_thigh", "L_Hip"))
    r_hip = find_joint(names, ("RightUpLeg", "RightUpperLeg", "right_thigh", "R_Hip"))
    spine = find_joint(names, ("Spine", "spine1", "Spine1"))

    # For cower, skip the initial standing-to-crouch drop by starting search once hips are low
    lo = int(n_frames * (0.28 if kind == "cower" else 0.12))
    hi = int(n_frames * 0.94)
    min_f = max(18, int(round(min_s * fps)))
    max_f = min(hi - lo - 1, int(round(max_s * fps)))
    if max_f <= min_f:
        lo, hi = 0, n_frames - 1
        min_f, max_f = max(12, (hi - lo) // 3), max(14, hi - lo)

    # Search best-matching loop pair (stride 2 for speed)
    best: tuple[float, int, int, float] | None = None
    for a in range(lo, max(lo + 1, hi - min_f), 2):
        for b in range(a + min_f, min(hi, a + max_f + 1), 2):
            err = _pose_diff(joints, root_idx, a, b)
            # For cower, prefer windows where character stays crouched low
            crouch_pen = 0.0
            if kind == "cower":
                mean_hy = float(joints[a:b + 1, root_idx, 1].mean())
                crouch_pen = max(0.0, mean_hy - 0.72) * 0.6
            cost = err + crouch_pen
            if best is None or cost < best[0]:
                best = (cost, a, b, err)

    assert best is not None
    _, a, b, seam_err = best
    seg = joints[a:b + 1].copy()
    seg_rot = clip["global_rot"][a:b + 1].copy() if clip["global_rot"] is not None else None
    n_seg = len(seg)

    # Align mean pelvis facing direction to +Z
    if l_hip is not None and r_hip is not None and spine is not None:
        left_v = (seg[:, l_hip] - seg[:, r_hip]).mean(axis=0)
        up_v = (seg[:, spine] - seg[:, root_idx]).mean(axis=0)
        fwd = np.cross(left_v, up_v)
        yaw = float(np.arctan2(fwd[0], fwd[2]))
    else:
        yaw = 0.0
    align_y = _rot_y(-yaw)
    seg = np.einsum("ij,tkj->tki", align_y, seg)
    if seg_rot is not None:
        seg_rot = np.einsum("ij,tkjl->tkil", align_y, seg_rot)

    # Center XZ at origin and close start-to-end seam smoothly (positions + rotations)
    mean_xz = seg[:, root_idx, [0, 2]].mean(axis=0)
    seg[:, :, 0] -= mean_xz[0]
    seg[:, :, 2] -= mean_xz[1]
    u = np.linspace(0.0, 1.0, n_seg)[:, None, None]
    gap = seg[-1] - seg[0]
    seg -= u * gap[None, :, :]
    if seg_rot is not None:
        n_j = seg_rot.shape[1]
        for j in range(n_j):
            diff_rot = R.from_matrix(seg_rot[0, j] @ seg_rot[-1, j].T)
            rv = diff_rot.as_rotvec()
            for t in range(n_seg):
                frac = t / max(1, n_seg - 1)
                seg_rot[t, j] = R.from_rotvec(rv * frac).as_matrix() @ seg_rot[t, j]

    return SlicedLoop(
        joints=seg,
        global_rot=seg_rot,
        rest_global_rot=clip["rest_global_rot"],
        joint_names=names,
        fps=fps,
        period_s=(b - a) / fps,
        stride_m=0.0,
        start_frame=a,
        end_frame=b,
        seam_error_m=seam_err,
    )
