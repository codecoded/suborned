# Harbour NPC Kimodo Pipeline

Generate a curated mix of **8 distinct crowd walks + 8 distinct crowd runs** (plus 3 spare jog/hurry takes) with **NVIDIA Kimodo (`Kimodo-SOMA-RP-v1`)** on Google Colab, then slice seamless 2-step loops and bake them directly onto Harbour's Godot NPC rigs.

## 1. Generate clips on Google Colab

1. Upload [harbour_npc_kimodo.ipynb](harbour_npc_kimodo.ipynb) to Google Colab.
2. Select **Runtime -> Change runtime type -> GPU** (**L4** or **A100** recommended; **T4** works automatically with CPU text-encoder offloading).
3. Accept `meta-llama/Meta-Llama-3-8B-Instruct` on Hugging Face and add your token as a Colab Secret named `HF_TOKEN`.
4. Run all cells. Inspect the inline 3D stick-figure preview GIFs in cell 6, tweak `PICKS` in cell 7 if you prefer sample `1` over sample `0` for any outfit, and download **`harbour_kimodo_npcs.zip`**.

## 2. Rebuild source crowd GLBs (if not already in scratch)

`crowd_bake.py` reads the 8 rigged crowd GLBs (`d2m`, `d4`, `cafe_w2`, `d5c`, `d6`, `el1`, `cafe_w5`, `d4b`). If you don't already have them built in scratch, generate them once with Blender:

```sh
work="$PWD/out/scratch/kimodo-npcs"
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
  -P prototypes/airmail/author/life.py -- "$PWD" "$work/base-glbs" \
  --extras d2m d4 cafe_w2 d5c d6 el1 cafe_w5 d4b
```

## 3. Retarget Kimodo loops & bake `street_poses.png`

```sh
work="$PWD/out/scratch/kimodo-npcs"
python3 prototypes/airmail/author/kimodo/retarget.py \
  --pack ~/Downloads/harbour_kimodo_npcs.zip \
  --source-glbs "$work/base-glbs" \
  --out-glbs "$work/kimodo-glbs" \
  --bake-crowd prototypes/airmail/game/assets
```

This preserves `idle`, `talk`, and `cower` on every outfit, replaces `walk` and `run` with sliced seamless Kimodo loops, writes measured per-outfit stride lengths to `kimodo_strides.json`, and regenerates `street_extras.glb`, `street_wardrobe.jpg`, and `street_poses.png`.

You can also test a single `.npz` on any named cast or rival GLB (`c1.glb`, `rival.glb`, etc.):

```sh
python3 prototypes/airmail/author/kimodo/retarget.py \
  --single path/to/d2m_walk_0.npz \
  --target prototypes/airmail/game/assets/c1.glb \
  --clip walk \
  --out out/scratch/kimodo-npcs/c1_kimodo.glb
```

## 4. Self-test offline

```sh
python3 prototypes/airmail/author/kimodo/test_kimodo.py
```
