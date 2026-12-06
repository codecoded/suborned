# Scout movement testbed

An offline player for inspecting movement on Harbour’s 65-bone Scout in side and squad views. It opens on **Keep running**. Scout approaches the bonnet at a run, plants one palm and carries her stride down the lane. **Replay vault** brings the obstacle back. The same controls work for the parcel box and gallery rail. The finish menu also contains the original recordings and the earlier stopped landings.

## What worked on Scout

| Exercise | Result on the test fixture |
| --- | --- |
| Bonnet, 0.82 m high and 1.20 m deep | Both running vaults plant the right palm and clear the near and far lips. Use the edge control and the quarter-speed setting to inspect the boots. |
| Parcel box, 0.82 m high and 0.60 m deep | Uses the same running vault on the narrower top, with the box placed under the supporting palm. |
| Exchange Gallery rail, 1.025 m to the crown | A separate hand plant and leg pass fits the same running exit to the higher, round grip. |
| 2.30 m wall | Mixamo **Sprint To Wall Climb** takes Scout from the street to a crouch on the roof. Her boots finish 1.2 and 2.7 cm above it. A baked foot correction removes the original 13.9 cm of peak wall penetration at the sampling resolution. |
| Braced ledge traverse | Scout travels 46.5 cm sideways and ends holding the lip. At least one palm remains within 3 cm of the lip for the full 1.17 s. |
| HY-Motion Lite wall attempt | The three-second generated take rises and drops back to street level, missing the roof and the grip. Select **HY-Motion** on the wall exercise to inspect it through the translucent test wall. |

Mixamo’s original **Vault Over Box** turns almost 180° before the first landing. The captured running version uses **Unarmed Jump Running** for the crossing. The HY version retains the middle of the generated vault. Both use **Medium Run** for their approach, recovery and repeating stride. The bake matches the foot phases, brings the shoulder over the supporting hand and releases the arm into its swing. The run travels about 1.79 m per stride cycle. Its root displacement accumulates across repeats.

## Build

Run from the repo root. The hosted generator sends the prompt and settings. A matching cached take is reused. The local library contains the Mixamo reference FBXs. Generated takes and private media belong in scratch. Tencent’s licence sets territorial conditions on use of outputs. [HY-Motion project](https://github.com/Tencent-Hunyuan/HY-Motion-1.0) · [Output terms in section 5(c)](https://github.com/Tencent-Hunyuan/HY-Motion-1.0/blob/master/License.txt)

```sh
lab=prototypes/movement-testbed
study="$PWD/out/scratch/aster/scout-motion-lab"
blender_bin="/Applications/Blender.app/Contents/MacOS/Blender"
library="$HOME/Projects/Tools/Anim/mixamo_library"
python3 "$lab/generate.py" "$study/seed17"
bun run guard "$blender_bin" -b --factory-startup --python-exit-code 1 \
  -P "$lab/bake.py" -- "$study/seed17" "$study/output" --library "$library"
(cd prototypes/camera-court && bun install --frozen-lockfile)
bun "$lab/build.ts" "$study/output"
```

Open **Scout movement lab.html** in the output directory. It contains the model, textures, animation and player. The GLB can also be loaded directly by Godot. Omitting `--library` builds the generated vault study alone. `--control` accepts an additional comparison clip and `--stride` supplies an individual unarmed running cycle. The bake records the source filenames and checksums for the running takes.

### Optional local wall generation

The wall trial used Tencent’s **HY-Motion-1.0-Lite** with the official wooden rig, Qwen3-8B and CLIP-L text encoders, seed 17, three seconds and guidance 5. With an installed HY-Motion Python environment, populated checkout, Git LFS statistics and wooden rig assets, the following generates a new FBX and receipt locally. Use a three-second official vault FBX for the curve template. The converter writes all 159 rotation and root-translation channels.

The Studio run used Python 3.12, PyTorch 2.7.1, Transformers 4.53.3, NumPy 1.26.4 and SciPy 1.17.1. The pinned HY source revision was `c71ea6c694d8f221c742ff435d9447fa88f91707`. The model snapshot was `620dd559f8d964aac2f82f1204fe6a35ad8ad14d`, Qwen3-8B was `b968826d9c46dd6066d109eabc6255188de91218`, and CLIP-L was `32bd64288804d66eefd0ccbe215aa642df71cc41`. The official checkout reads the weights from `ckpts/tencent/HY-Motion-1.0-Lite`, `ckpts/Qwen3-8B` and `ckpts/clip-vit-large-patch14`. Two runs produced identical motion curves.

```sh
bun run guard "$study/hy-venv/bin/python" "$lab/local_motion.py" "$study/hy-source" \
  "$study/seed17/motion.fbx" /Applications/Blender.app/Contents/Resources/5.2/scripts/addons_core/io_scene_fbx \
  "$study/hy-wall"
```

Pass `--wall-motion "$study/hy-wall/motion.fbx"` to the bake to include the trial. Both HY experiments used real inference. The local character-motion library supplied the captured comparisons. Scout retains her shipped rig, mesh, skin and textures.

## How the checks work

The bake maps 22 body joints and scales hip travel by the ratio of leg lengths. The rail is centred at the highest pelvis frame. For the bonnet, a two-centimetre search along the approach finds the placement with the greatest minimum boot clearance. A stationary grip is chosen using the reach of Scout’s shoulder and elbow through several frames. Arm and leg corrections are baked into the clip. The wall run uses the same fixed 2.80 m approach and 2.30 m roof height for both sources. The shimmy gets its lateral root travel from the supporting wrist.

Contact is sampled from the deformed palms and boots at 120 Hz. On the bonnet, **Near edge** and **Far edge** pause at the least clearance within a 3.5 cm strip at each lip. The orange point is on the boot and the pale point is on the surface. The hand measurement is proximity, and the wall check measures feet. Joint parity checks compare Blender, Godot and the browser at selected frames and subframes.

```sh
bun run guard godot --headless --path "$study/output" \
  --script "$PWD/$lab/check.gd" -- "$study/output"
PLAYWRIGHT_CORE="$HOME/.codex/skills/anima/node_modules/playwright-core" \
CHROMIUM="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  bun run guard node "$lab/review.cjs" "$study/output" --film
```

The browser checks forward travel, pelvis and shoulder headings, arm swing, boot clearance and the pose on either side of the repeating stride. It also exercises both edges, pause, replay and narrow-screen controls. **Scout running vaults.mp4** shows both sources at normal speed from the side and squad cameras.
