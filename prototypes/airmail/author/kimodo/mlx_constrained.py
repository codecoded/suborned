"""Native spatial-constraint diffusion sampler for NVIDIA Kimodo-SOMA-RP-v1.1 on Apple Silicon MLX."""
from __future__ import annotations

import math
from pathlib import Path
import sys
import numpy as np
import mlx.core as mx

ROOT = Path("/Users/sky/Projects/suborned")
sys.path.insert(0, str(ROOT / "prototypes/airmail/author/kimodo"))

from kimodo_mlx.diffusion import ddim_step, make_cosine_schedule, separated_cfg
from kimodo_mlx.layers import as_mx
from kimodo_mlx.motion import MotionModel, _scale, global_root_to_local_root
from mlx_generate import SOMA30_NAMES, decode_full_soma30


class ConstraintBuilder:
    """Build normalized (observed_motion, observed_mask) tensors [T, 369] for native Kimodo conditioning."""

    def __init__(self, model: MotionModel, frames: int):
        self.model = model
        self.frames = frames
        self.joints = model.joints
        self.dim = model.motion_dim
        self.g_mean = model.numpy_tensors["stats.global_root.mean"]
        self.g_scale = _scale(model.numpy_tensors["stats.global_root.std"])
        self.b_mean = model.numpy_tensors["stats.body.mean"]
        self.b_scale = _scale(model.numpy_tensors["stats.body.std"])
        self.obs = np.zeros((frames, self.dim), dtype=np.float32)
        self.mask = np.zeros((frames, self.dim), dtype=np.float32)
        self._root_xz = np.zeros((frames, 2), dtype=np.float32)

    def _norm_root(self, idx: int, val: float) -> float:
        return float((val - self.g_mean[idx]) / self.g_scale[idx])

    def _norm_body(self, body_idx: int, val: float) -> float:
        return float((val - self.b_mean[body_idx]) / self.b_scale[body_idx])

    def pin_root(self, t: int, rx: float, rz: float, yaw_rad: float = 0.0, ry: float | None = None) -> None:
        """Pin smooth root XZ position and heading angle (and optional root Y) at frame t."""
        self._root_xz[t] = (rx, rz)
        self.obs[t, 0] = self._norm_root(0, rx)
        self.mask[t, 0] = 1.0
        if ry is not None:
            self.obs[t, 1] = self._norm_root(1, ry)
            self.mask[t, 1] = 1.0
        self.obs[t, 2] = self._norm_root(2, rz)
        self.mask[t, 2] = 1.0
        self.obs[t, 3] = self._norm_root(3, math.cos(yaw_rad))
        self.obs[t, 4] = self._norm_root(4, math.sin(yaw_rad))
        self.mask[t, 3] = 1.0
        self.mask[t, 4] = 1.0

    def pin_joint_world(self, t: int, joint_name: str, x: float | None, y: float | None, z: float | None) -> None:
        """Pin a joint's world XYZ (converted to Kimodo root-relative XZ + absolute Y) at frame t."""
        j = SOMA30_NAMES.index(joint_name)
        rx, rz = float(self._root_xz[t, 0]), float(self._root_xz[t, 1])
        base = 3 * j  # offset inside body features [5:]
        if x is not None:
            self.obs[t, 5 + base + 0] = self._norm_body(base + 0, x - rx)
            self.mask[t, 5 + base + 0] = 1.0
        if y is not None:
            self.obs[t, 5 + base + 1] = self._norm_body(base + 1, y)
            self.mask[t, 5 + base + 1] = 1.0
        if z is not None:
            self.obs[t, 5 + base + 2] = self._norm_body(base + 2, z - rz)
            self.mask[t, 5 + base + 2] = 1.0


def denoise_with_masks(
    model: MotionModel,
    motion_batch: np.ndarray,
    mask_batch: np.ndarray,
    text_batch: np.ndarray,
    timestep: int,
) -> np.ndarray:
    """Two-stage Kimodo denoiser forward pass passing explicit per-branch observed_mask [B, T, 369]."""
    batch, frames, _ = motion_batch.shape
    x = as_mx(motion_batch)
    m = as_mx(mask_batch)
    text = as_mx(np.ascontiguousarray(text_batch, dtype=np.float32))
    times = mx.array(np.full((batch,), timestep, dtype=np.int32))

    root = model._run_transformer("root_model.", mx.concatenate([x, m], axis=-1), text, times)
    mx.eval(root)
    root_np = np.array(root, dtype=np.float32).reshape(batch, frames, 5)

    local = np.empty((batch, frames, 4), dtype=np.float32)
    for sample in range(batch):
        local[sample] = global_root_to_local_root(
            root_np[sample].reshape(-1),
            frames,
            model.numpy_tensors["stats.global_root.mean"],
            model.numpy_tensors["stats.global_root.std"],
            model.numpy_tensors["stats.local_root.mean"],
            model.numpy_tensors["stats.local_root.std"],
            model.fps,
        ).reshape(frames, 4)

    body_in = np.concatenate([local, motion_batch[:, :, 5:], mask_batch], axis=-1)
    body = model._run_transformer("body_model.", as_mx(body_in), text, times)
    mx.eval(body)
    body_np = np.array(body, dtype=np.float32).reshape(batch, frames, model.body_dim)
    return np.concatenate([root_np, body_np], axis=-1).astype(np.float32)


def sample_constrained(
    model: MotionModel,
    embedding: np.ndarray,
    obs: np.ndarray,
    mask: np.ndarray,
    steps: int = 60,
    seed: int = 42,
    text_cfg: float = 2.0,
    constraint_cfg: float = 2.5,
) -> dict[str, np.ndarray]:
    """Run Kimodo DDIM sampling with native separated-CFG constraint conditioning + inpainting."""
    frames, dim = obs.shape
    schedule = make_cosine_schedule(1000, steps)
    rng = np.random.default_rng(seed)
    motion = rng.standard_normal((frames, dim), dtype=np.float32)
    zero_text = np.zeros(4096, dtype=np.float32)
    zero_mask = np.zeros_like(mask)
    emb = np.ascontiguousarray(embedding, dtype=np.float32)
    pred = np.empty((frames, dim), dtype=np.float32)

    for index in range(steps - 1, -1, -1):
        timestep = int(schedule.use_timesteps[index])
        # Branch 0: text-only (unmasked); Branch 1: constraint-conditioned (inpainted + mask); Branch 2: uncond
        motion_cond = mask * obs + (1.0 - mask) * motion
        stacked_x = np.stack([motion, motion_cond, motion], axis=0)
        stacked_m = np.stack([zero_mask, mask, zero_mask], axis=0)
        texts = np.stack([emb, zero_text, zero_text], axis=0)

        preds = denoise_with_masks(model, stacked_x, stacked_m, texts, timestep)
        pred[:] = separated_cfg(preds[0], preds[1], preds[2], text_cfg, constraint_cfg)

        flat = motion.reshape(-1)
        ddim_step(schedule, index, flat, pred.reshape(-1), flat)

    # Final decoded SOMA30 motion
    return decode_full_soma30(model, motion)
