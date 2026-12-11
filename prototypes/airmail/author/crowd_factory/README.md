# Harbour Crowd Factory

Turn Harbour's 8 base crowd rigs into a world of radically different 1950s retro-future citizens with **zero extra draw calls** and **zero extra `street_poses.png` VRAM**.

## Pipeline: 4-View Untextured Clay -> NB3 Costume -> UV Atlas

Painting directly onto a **4-view orthographic clay mannequin** (`Front | Right | Back | Left`, exact 16:9) frees NB3 from the old UV garment seams — bare arms become full sleeves, jumpsuits become jackets + trousers, dresses become layered smocks or uniforms.

### 1. Render exact 16:9 clay turnarounds

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
  -P prototypes/airmail/author/crowd_factory/clay_render.py -- \
  "$PWD" "$PWD/out/scratch/my-set/sheets" d2m d4 cafe_w2 d5c d6 el1 cafe_w5 d4b

python3 prototypes/airmail/author/crowd_factory/finalize_uv.py stitch \
  out/scratch/my-set/sheets d2m d4 cafe_w2 d5c d6 el1 cafe_w5 d4b
```

### 2. Paint radical 1950s retro-future costumes onto `*_clay_16x9.png` with NB3

Prompt NB3 for a 16:9 turnaround keeping the exact silhouettes on a uniform `#E0E0E0` background under flat, even diffuse studio lighting.

### 3. Project all 4 views back onto each mesh's UV atlas

```sh
for fig in d2m d4 cafe_w2 d5c d6 el1 cafe_w5 d4b; do
  python3 prototypes/airmail/author/crowd_factory/finalize_uv.py prep \
    "out/scratch/my-set/nb3_${fig}.jpg" "out/scratch/my-set/painted/${fig}_2048x1152.png"
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
    -P prototypes/airmail/author/crowd_factory/clay_project.py -- \
    "out/scratch/my-set/sheets/${fig}_clay_meta.json" \
    "out/scratch/my-set/painted/${fig}_2048x1152.png" \
    "out/scratch/my-set/proj/${fig}" 1024
  python3 prototypes/airmail/author/crowd_factory/finalize_uv.py inpaint \
    "out/scratch/my-set/proj/${fig}_proj.npz" "out/scratch/my-set/uv_set/${fig}.jpg"
done
```

### 4. Stack into `street_wardrobe.jpg` & re-import in Godot

[office_crowd.gdshader](../../game/records/office_crowd.gdshader) and [street_extra.gdshader](../../game/street_extra.gdshader) auto-detect the number of sets from `textureSize(wardrobe, 0).y / 1024.0` (up to 15 sets = **120 distinct citizens** with zero shader edits):

```sh
python3 prototypes/airmail/author/crowd_factory/wardrobe_pack.py \
  --out prototypes/airmail/game/assets/street_wardrobe.jpg \
  --sets out/scratch/nb3-texture-test/v2_identities out/scratch/nb3-clay-project/uv_set

bun run guard godot --headless --single-threaded-scene --path prototypes/airmail/game --editor --import
```

## Included helpers
- `clay_render.py` — 4-view orthographic clay renderer (automatically fixes `d5c`'s deformed left boot via `mesh_kit.py`).
- `clay_project.py` — BVH ray-checked, normal-weighted 4-view projector onto each FBX's UV map.
- `finalize_uv.py` — 16:9 sheet stitcher, resizer, and EDT crevice/gutter inpainter.
- `wardrobe_pack.py` — stacks any number of 8-outfit sets into `street_wardrobe.jpg`.
- `mesh_kit.py` — `fix_d5c_boot()` + procedural 1950s accessories (`attach_fedora`, `attach_briefcase`, `attach_handbag`).
