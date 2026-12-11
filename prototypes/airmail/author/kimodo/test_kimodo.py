"""Offline verification of Kimodo loop slicing, retargeting onto a real NPC GLB, and crowd_bake bounds."""
from __future__ import annotations

import json
from pathlib import Path
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
AUTHOR = HERE.parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(AUTHOR))

import crowd_bake  # noqa: E402
from loop_slice import load_kimodo_npz, slice_gait_loop  # noqa: E402
from retarget import replace_clips_in_glb  # noqa: E402


SOMA_NAMES = [
    "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "HeadTop_End",
    "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
    "RightShoulder", "RightArm", "RightForeArm", "RightHand",
    "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
    "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase",
]


def _make_synthetic_kimodo_npz(path: Path, kind: str = "walk", in_cm: bool = True) -> dict:
    fps = 30.0
    period = 1.05 if kind == "walk" else 0.65
    speed = 1.35 if kind == "walk" else 3.60
    swing_leg = 0.24 if kind == "walk" else 0.42
    swing_arm = 0.16 if kind == "walk" else 0.34
    lift = 0.08 if kind == "walk" else 0.22
    n_frames = int(5.0 * fps)
    n_j = len(SOMA_NAMES)
    idx = {n: i for i, n in enumerate(SOMA_NAMES)}

    joints = np.zeros((n_frames, n_j, 3), dtype=np.float32)
    contacts = np.zeros((n_frames, 4), dtype=np.float32)
    global_rot = np.broadcast_to(np.eye(3, dtype=np.float32), (n_frames, n_j, 3, 3)).copy()
    rest_rot = np.broadcast_to(np.eye(3, dtype=np.float32), (n_j, 3, 3)).copy()

    # Rotate whole synthetic clip by 22 deg off +Z to test heading alignment
    yaw = np.deg2rad(22.0)
    ry = np.array([[np.cos(yaw), 0.0, np.sin(yaw)], [0.0, 1.0, 0.0], [-np.sin(yaw), 0.0, np.cos(yaw)]])

    for t in range(n_frames):
        sec = t / fps
        phase = 2.0 * np.pi * (sec / period)
        z0 = speed * sec
        bob = 0.03 * np.abs(np.sin(phase))
        sway = 0.02 * np.sin(phase)

        p = np.zeros((n_j, 3), dtype=np.float64)
        p[idx["Hips"]] = [sway, 0.96 + bob, z0]
        p[idx["Spine"]] = [sway * 0.8, 1.10 + bob, z0]
        p[idx["Spine1"]] = [sway * 0.5, 1.24 + bob, z0 + (0.04 if kind == "run" else 0.01)]
        p[idx["Spine2"]] = [sway * 0.3, 1.38 + bob, z0 + (0.08 if kind == "run" else 0.02)]
        p[idx["Neck"]] = [0.0, 1.50 + bob, z0 + (0.10 if kind == "run" else 0.02)]
        p[idx["Head"]] = [0.0, 1.58 + bob, z0 + (0.11 if kind == "run" else 0.02)]
        p[idx["HeadTop_End"]] = [0.0, 1.78 + bob, z0 + (0.11 if kind == "run" else 0.02)]

        for side, sgn, off in (("Left", 1.0, 0.0), ("Right", -1.0, np.pi)):
            ph = phase + off
            step = np.sin(ph)
            foot_y = max(0.0, -np.cos(ph)) * lift + 0.09
            hip_z = z0 + 0.02 * np.sin(ph)
            p[idx[f"{side}UpLeg"]] = [sgn * 0.10 + sway, 0.90 + bob, hip_z]
            p[idx[f"{side}Leg"]] = [sgn * 0.10, 0.50 + foot_y * 0.5, z0 + swing_leg * 0.7 * step + 0.05]
            p[idx[f"{side}Foot"]] = [sgn * 0.10, foot_y, z0 + swing_leg * step]
            p[idx[f"{side}ToeBase"]] = [sgn * 0.10, max(0.02, foot_y - 0.06), z0 + swing_leg * step + 0.14]

            # Counter-swing arms
            arm_step = -step
            p[idx[f"{side}Shoulder"]] = [sgn * 0.08, 1.40 + bob, z0 + 0.02]
            p[idx[f"{side}Arm"]] = [sgn * 0.20, 1.38 + bob, z0 + 0.02]
            p[idx[f"{side}ForeArm"]] = [sgn * 0.22, 1.12 + bob, z0 + swing_arm * 0.5 * arm_step]
            p[idx[f"{side}Hand"]] = [sgn * 0.21, 0.88 + bob + (0.14 if kind == "run" else 0.0), z0 + swing_arm * arm_step + (0.14 if kind == "run" else 0.05)]

            c = 1.0 if np.cos(ph) > 0.0 else 0.0
            if side == "Left":
                contacts[t, 0] = c
                contacts[t, 1] = c
            else:
                contacts[t, 2] = c
                contacts[t, 3] = c

        joints[t] = (p @ ry.T).astype(np.float32)

    scale = 100.0 if in_cm else 1.0
    np.savez_compressed(
        path,
        posed_joints=joints * scale,
        global_rot_mats=global_rot,
        rest_global_rot_mats=rest_rot,
        foot_contacts=contacts,
        root_positions=joints[:, 0, :] * scale,
        joint_names=np.array(SOMA_NAMES),
        fps=np.array(30, dtype=np.int32),
    )
    return {"expected_stride_m": speed * period, "expected_period_s": period}


def run_tests() -> None:
    # 1. Verify notebook JSON structure
    nb_path = HERE / "harbour_npc_kimodo.ipynb"
    nb = json.loads(nb_path.read_text())
    assert nb["nbformat"] == 4 and len(nb["cells"]) >= 7, "Notebook structure invalid"
    print(f"[PASS] Notebook valid JSON ({len(nb['cells'])} cells)")

    sample_glb = ROOT / "prototypes/airmail/game/assets/c1.glb"
    assert sample_glb.is_file(), f"Missing sample NPC GLB: {sample_glb}"

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        walk_npz = tmp_dir / "synth_walk.npz"
        run_npz = tmp_dir / "synth_run.npz"
        w_exp = _make_synthetic_kimodo_npz(walk_npz, "walk", in_cm=True)
        r_exp = _make_synthetic_kimodo_npz(run_npz, "run", in_cm=False)

        # 2. Verify loop_slice on cm walk and metre run
        w_loop = slice_gait_loop(load_kimodo_npz(walk_npz), "walk")
        r_loop = slice_gait_loop(load_kimodo_npz(run_npz), "run")
        assert abs(w_loop.stride_m - w_exp["expected_stride_m"]) < 0.15, f"Walk stride mismatch: {w_loop.stride_m}"
        assert abs(r_loop.stride_m - r_exp["expected_stride_m"]) < 0.25, f"Run stride mismatch: {r_loop.stride_m}"
        assert np.allclose(w_loop.joints[0], w_loop.joints[-1], atol=1e-5), "Walk loop not cyclic!"
        assert np.allclose(r_loop.joints[0], r_loop.joints[-1], atol=1e-5), "Run loop not cyclic!"
        print(f"[PASS] loop_slice walk={w_loop.stride_m:.2f}m/{w_loop.period_s:.2f}s, run={r_loop.stride_m:.2f}m/{r_loop.period_s:.2f}s")

        # 3. Verify retargeting onto real shipping 23-joint Mixamo NPC GLB + crowd_bake sampling bounds
        out_glb = tmp_dir / "c1_kimodo.glb"
        metrics = replace_clips_in_glb(sample_glb, out_glb, {"walk": (walk_npz, "walk"), "run": (run_npz, "run")})
        assert "walk" in metrics and "run" in metrics

        fig = crowd_bake.Figure(out_glb)
        for clip_name, count in (("walk", 16), ("run", 12), ("idle", 12)):
            pos, normals = fig.sample(clip_name, count)
            rgb = (pos - crowd_bake.LOW) / crowd_bake.SPAN
            assert np.isfinite(pos).all() and np.isfinite(normals).all(), f"Non-finite values in {clip_name}"
            assert rgb.min() >= 0.0 and rgb.max() <= 1.0, (
                f"{clip_name} exceeded crowd_bake bounds: min={rgb.min():.3f}, max={rgb.max():.3f}"
            )
            print(
                f"[PASS] crowd_bake.Figure.sample('{clip_name}', {count}) OK "
                f"(bbox Y=[{pos[:,:,1].min():.3f}, {pos[:,:,1].max():.3f}], rgb=[{rgb.min():.3f}, {rgb.max():.3f}])"
            )

    print("All Kimodo NPC pipeline tests passed.")


if __name__ == "__main__":
    run_tests()
