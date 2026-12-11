"""Run NVIDIA Kimodo-SOMA-RP-v1.1 natively on Apple Silicon via MLX/Metal (4-bit LLM2Vec + MLX denoiser)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import sys
import time

import mlx.core as mx
import numpy as np
from tokenizers import Tokenizer

# Import NomaDamas/kimodo-mlx MotionModel (installed in the MLX venv)
from kimodo_mlx.motion import MotionModel, SOMA_PARENTS, _scale, _sixd_to_matrix

# SOMA30 joint order (verified against SOMA_PARENTS and live generated joint coordinates):
# 0: Hips | 1-3: Spine/Spine1/Spine2 | 4-6: Neck1/Neck2/Head | 7-9: Head children (Jaw, L/R Eye)
# 10-15: Left arm chain | 16-21: Right arm chain | 22-25: Left leg chain | 26-29: Right leg chain
SOMA30_NAMES = [
    "Hips", "Spine", "Spine1", "Spine2", "Neck", "Neck2", "Head",
    "Jaw", "LeftEye", "RightEye",
    "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "LeftHandThumb", "LeftHandEnd",
    "RightShoulder", "RightArm", "RightForeArm", "RightHand", "RightHandThumb", "RightHandEnd",
    "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
    "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase",
]

HARBOUR_PROMPTS = [
    # --- 8 Crowd Outfit Walks ---
    {"id": "d2m_walk",     "outfit": "d2m",     "clip": "walk", "prompt": "A person walks forward briskly at a steady commuter pace with purposeful arm swing."},
    {"id": "d4_walk",      "outfit": "d4",      "clip": "walk", "prompt": "A person strolls forward casually at a relaxed pace with loose arms."},
    {"id": "d4b_walk",     "outfit": "d4b",     "clip": "walk", "prompt": "A person walks forward with heavy, deliberate footsteps and broad shoulders."},
    {"id": "cafe_w2_walk", "outfit": "cafe_w2", "clip": "walk", "prompt": "A person walks forward confidently at a brisk, upright pace."},
    {"id": "cafe_w5_walk", "outfit": "cafe_w5", "clip": "walk", "prompt": "A person walks forward slowly and casually, looking slightly from side to side."},
    {"id": "d5c_walk",     "outfit": "d5c",     "clip": "walk", "prompt": "A person walks forward quickly in a hurry with compact, purposeful steps."},
    {"id": "d6_walk",      "outfit": "d6",      "clip": "walk", "prompt": "A tired person walks forward slowly with slightly slouched shoulders."},
    {"id": "el1_walk",     "outfit": "el1",     "clip": "walk", "prompt": "A poised person walks forward calmly in a straight line with unhurried, measured steps."},
    # --- 8 Crowd Outfit Runs (Alarm / Flee) ---
    {"id": "d2m_run",      "outfit": "d2m",     "clip": "run",  "prompt": "A person sprints forward urgently at full speed."},
    {"id": "d4_run",       "outfit": "d4",      "clip": "run",  "prompt": "A person runs forward steadily in a straight line at a brisk pace."},
    {"id": "d4b_run",      "outfit": "d4b",     "clip": "run",  "prompt": "A person runs forward frantically with heavy, urgent strides."},
    {"id": "cafe_w2_run",  "outfit": "cafe_w2", "clip": "run",  "prompt": "An athletic person runs forward swiftly in a straight line with strong strides and pumping arms."},
    {"id": "cafe_w5_run",  "outfit": "cafe_w5", "clip": "run",  "prompt": "A person runs forward urgently in a straight line in a hurry, looking ahead and pumping their arms."},
    {"id": "d5c_run",      "outfit": "d5c",     "clip": "run",  "prompt": "A person runs forward fast in a straight line with quick compact strides and bent elbows."},
    {"id": "d6_run",       "outfit": "d6",      "clip": "run",  "prompt": "A person jogs forward steadily in a straight line with natural bent arms and light steps."},
    {"id": "el1_run",      "outfit": "el1",     "clip": "run",  "prompt": "A person runs forward at a light, controlled pace in a straight line."},
]


class TextEncoder4Bit:
    """Bidirectional 4-bit MLX Llama-3-8B LLM2Vec encoder for Kimodo."""

    def __init__(self, model_dir: Path):
        self.model_dir = Path(model_dir)
        cfg = json.loads((self.model_dir / "config.json").read_text())
        qcfg = json.loads((self.model_dir / "kimodo_mlx.json").read_text())["quantization"]
        self.bits = int(qcfg["bits"])
        self.group_size = int(qcfg["group_size"])
        self.n_layers = int(cfg["num_hidden_layers"])
        self.n_heads = int(cfg["num_attention_heads"])
        self.n_kv = int(cfg["num_key_value_heads"])
        self.head_dim = int(cfg["head_dim"])
        self.rms_eps = float(cfg["rms_norm_eps"])
        self.rope_theta = float(cfg["rope_parameters"]["rope_theta"])
        self.bos_id = int(cfg["bos_token_id"])

        self.tokenizer = Tokenizer.from_file(str(self.model_dir / "tokenizer.json"))
        t0 = time.perf_counter()
        self.weights = mx.load(str(self.model_dir / "model.safetensors"))
        print(f"Loaded 4-bit MLX LLM2Vec ({len(self.weights)} tensors) in {time.perf_counter() - t0:.2f}s")

    def _qlinear(self, x: mx.array, prefix: str) -> mx.array:
        return mx.quantized_matmul(
            x,
            self.weights[prefix + ".weight"],
            self.weights[prefix + ".scales"],
            self.weights[prefix + ".biases"],
            transpose=True,
            group_size=self.group_size,
            bits=self.bits,
        )

    def _rope(self, x: mx.array, positions: mx.array) -> mx.array:
        inv = 1.0 / (self.rope_theta ** (mx.arange(0, self.head_dim, 2, dtype=mx.float32) / self.head_dim))
        angles = mx.expand_dims(mx.astype(positions, mx.float32), -1) * inv
        cos = mx.astype(mx.cos(angles)[:, None, :], x.dtype)
        sin = mx.astype(mx.sin(angles)[:, None, :], x.dtype)
        half = self.head_dim // 2
        return mx.concatenate([x[..., :half] * cos - x[..., half:] * sin, x[..., :half] * sin + x[..., half:] * cos], axis=-1)

    def encode(self, prompt: str) -> np.ndarray:
        # Exact LLM2Vec Llama-3 recipe: BOS + header (attended, not pooled) + prompt + <|eot_id|> (pooled)
        header_ids = [self.bos_id] + self.tokenizer.encode("<|start_header_id|>user<|end_header_id|>\n\n", add_special_tokens=False).ids
        body_ids = self.tokenizer.encode(prompt + "<|eot_id|>", add_special_tokens=False).ids
        ids = header_ids + body_ids
        id_arr = mx.array(ids, dtype=mx.int32)
        x = mx.dequantize(
            self.weights["embed_tokens.weight"][id_arr],
            self.weights["embed_tokens.scales"][id_arr],
            self.weights["embed_tokens.biases"][id_arr],
            group_size=self.group_size,
            bits=self.bits,
        )
        scale = 1.0 / math.sqrt(self.head_dim)

        for i in range(self.n_layers):
            p = f"layers.{i}"
            h = mx.fast.rms_norm(x, self.weights[f"{p}.input_layernorm.weight"], self.rms_eps)
            q = self._qlinear(h, f"{p}.self_attn.q_proj").reshape((1, -1, self.n_heads, self.head_dim)).transpose(0, 2, 1, 3)
            k = self._qlinear(h, f"{p}.self_attn.k_proj").reshape((1, -1, self.n_kv, self.head_dim)).transpose(0, 2, 1, 3)
            v = self._qlinear(h, f"{p}.self_attn.v_proj").reshape((1, -1, self.n_kv, self.head_dim)).transpose(0, 2, 1, 3)
            q = mx.fast.rope(q, self.head_dim, traditional=False, base=self.rope_theta, scale=1.0, offset=0)
            k = mx.fast.rope(k, self.head_dim, traditional=False, base=self.rope_theta, scale=1.0, offset=0)
            att = mx.fast.scaled_dot_product_attention(q, k, v, scale=scale, mask=None)
            att = att.transpose(0, 2, 1, 3).reshape((-1, self.n_heads * self.head_dim))
            x = x + self._qlinear(att, f"{p}.self_attn.o_proj")

            h2 = mx.fast.rms_norm(x, self.weights[f"{p}.post_attention_layernorm.weight"], self.rms_eps)
            gate = self._qlinear(h2, f"{p}.mlp.gate_proj")
            up = self._qlinear(h2, f"{p}.mlp.up_proj")
            gate = gate * mx.sigmoid(gate)
            x = x + self._qlinear(gate * up, f"{p}.mlp.down_proj")

        x = mx.fast.rms_norm(x, self.weights["norm.weight"], self.rms_eps)
        pooled = mx.mean(mx.astype(x[len(header_ids):], mx.float32), axis=0)
        mx.eval(pooled)
        return np.asarray(pooled, dtype=np.float32)


def decode_full_soma30(model: MotionModel, motion: np.ndarray) -> dict[str, np.ndarray]:
    """Unnormalize Kimodo SOMA30 [T, 369] into posed_joints, global_rot_mats, foot_contacts, root_positions."""
    frames = motion.shape[0]
    joints = model.joints
    g_mean = model.numpy_tensors["stats.global_root.mean"]
    g_scale = _scale(model.numpy_tensors["stats.global_root.std"])
    b_mean = model.numpy_tensors["stats.body.mean"]
    b_scale = _scale(model.numpy_tensors["stats.body.std"])

    posed_joints = np.empty((frames, joints, 3), dtype=np.float32)
    global_rot_mats = np.empty((frames, joints, 3, 3), dtype=np.float32)
    foot_contacts = np.empty((frames, 4), dtype=np.float32)
    root_positions = np.empty((frames, 3), dtype=np.float32)

    rot_off = 5 + 3 * joints
    for t in range(frames):
        feat = np.empty(model.motion_dim, dtype=np.float32)
        feat[:5] = motion[t, :5] * g_scale + g_mean
        feat[5:] = motion[t, 5:] * b_scale + b_mean

        # Smooth root XZ + heading (cos, sin)
        rx, _, rz = feat[0], feat[1], feat[2]
        local_pos = feat[5:5 + 3 * joints].reshape(joints, 3)
        # Joint positions are relative to smooth root (rx, 0, rz) in world XZ (Y is absolute height)
        posed_joints[t] = local_pos.copy()
        posed_joints[t, :, 0] += rx
        posed_joints[t, :, 2] += rz
        root_positions[t] = posed_joints[t, 0]

        for j in range(joints):
            global_rot_mats[t, j] = _sixd_to_matrix(feat[rot_off + j * 6:rot_off + (j + 1) * 6])
        foot_contacts[t] = feat[-4:]

    return {
        "posed_joints": posed_joints,
        "global_rot_mats": global_rot_mats,
        "foot_contacts": foot_contacts,
        "root_positions": root_positions,
        "joint_names": np.array(SOMA30_NAMES),
        "parents": np.array(SOMA_PARENTS[:joints], dtype=np.int32),
        "fps": np.array(int(model.fps), dtype=np.int32),
    }


def verify_encoder(encoder: TextEncoder4Bit) -> None:
    ref_path = encoder.model_dir / "reference" / "ref.npy"
    txt_path = encoder.model_dir / "reference" / "texts.json"
    ref = np.load(ref_path)
    texts = json.loads(txt_path.read_text())["texts"]
    cosines = []
    for i in range(min(5, len(texts))):
        v = encoder.encode(texts[i])
        r = ref[i].astype(np.float32)
        c = float(np.dot(v, r) / (np.linalg.norm(v) * np.linalg.norm(r)))
        cosines.append(c)
        print(f"  ref[{i}] cosine={c:.5f} | {texts[i][:50]}")
    print(f"Encoder parity mean cosine = {np.mean(cosines):.5f}")
    assert min(cosines) > 0.98, f"Text encoder parity too low: {cosines}"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--motion-dir", type=Path, default=Path("out/scratch/melmass-kimodo-mlx/models/Kimodo-SOMA-RP-v1.1"))
    parser.add_argument("--text-dir", type=Path, default=Path("out/scratch/melmass-kimodo-mlx/models/Llama-3-8B-LLM2Vec-Kimodo-MLX-4bit"))
    parser.add_argument("--out-dir", type=Path, default=Path("out/scratch/kimodo-harbour-npcs"))
    parser.add_argument("--frames", type=int, default=150)
    parser.add_argument("--steps", type=int, default=50)
    parser.add_argument("--seed", type=int, default=17)
    parser.add_argument("--smoke-test", action="store_true")
    args = parser.parse_args()

    encoder = TextEncoder4Bit(args.text_dir)
    verify_encoder(encoder)
    model = MotionModel.load(args.motion_dir)

    if args.smoke_test:
        t0 = time.perf_counter()
        emb = encoder.encode("A person walks forward briskly.")
        res = model.sample(emb, frames=120, steps=50, seed=42)
        dec = decode_full_soma30(model, res.motion)
        print(f"Smoke test generated 120 frames in {time.perf_counter() - t0:.2f}s")
        pj = dec["posed_joints"]
        print("Root start -> end:", np.round(pj[0, 0], 3), "->", np.round(pj[-1, 0], 3))
        print("Foot contacts range:", np.round(dec["foot_contacts"].min(axis=0), 3), "to", np.round(dec["foot_contacts"].max(axis=0), 3))
        # Print left vs right limb X relative to Hips at frame 60 to verify Left/Right mapping!
        p60 = pj[60] - pj[60, 0]
        for idx in (0, 3, 6, 10, 11, 13, 16, 17, 19, 22, 23, 24, 26, 27, 28):
            print(f"  {idx:2d} {SOMA30_NAMES[idx]:14s}: rel=({p60[idx,0]:+.3f}, {p60[idx,1]:+.3f}, {p60[idx,2]:+.3f})")
        return

    clips_dir = args.out_dir / "clips"
    clips_dir.mkdir(parents=True, exist_ok=True)
    assignments: dict[str, dict[str, str]] = {}
    records = []

    for idx, item in enumerate(HARBOUR_PROMPTS):
        t0 = time.perf_counter()
        emb = encoder.encode(item["prompt"])
        res = model.sample(emb, frames=args.frames, steps=args.steps, seed=args.seed + idx * 31)
        dec = decode_full_soma30(model, res.motion)
        dec["prompt"] = np.array(item["prompt"])
        rel_path = f"clips/{item['id']}.npz"
        np.savez_compressed(args.out_dir / rel_path, **dec)
        dt = time.perf_counter() - t0
        dist = float(np.linalg.norm(dec["root_positions"][-1, [0, 2]] - dec["root_positions"][0, [0, 2]]))
        print(f"[{idx+1:2d}/{len(HARBOUR_PROMPTS)}] {item['id']:13s} {dt:5.2f}s | travel={dist:.2f}m | {item['prompt'][:55]}", flush=True)
        assignments.setdefault(item["outfit"], {})[item["clip"]] = rel_path
        records.append({**item, "file": rel_path, "travel_m": round(dist, 3), "elapsed_s": round(dt, 2)})

    manifest = {"model": "Kimodo-SOMA-RP-v1.1-MLX", "fps": 30, "frames": args.frames, "steps": args.steps, "assignments": assignments, "all_clips": records}
    (args.out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2))
    print(f"Saved manifest with {len(records)} clips -> {args.out_dir / 'manifest.json'}")


if __name__ == "__main__":
    main()
