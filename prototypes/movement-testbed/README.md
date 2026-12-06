# Scout movement testbed

A standalone lab for trying human motion on Harbour’s Scout. It produces a double-clickable offline HTML player, a textured GLB that Godot can import, and a JSON file of the contact measurements. The browser and Godot play ordinary skeletal animation. Generation runs once at authoring time.

## First vault

The generated take used Tencent’s official HY-Motion Space, seed 17, three seconds and guidance 5. We asked for a two-step approach, a right-palm vault and a forward-facing landing. The control was **Vault Over Box** from Sky’s local Mixamo library. Both motions were transferred to the same Scout and tested against the Exchange Gallery grip.

| Take | Longest right-palm contact within 3 cm | Left boot at the rail | Right boot at the rail |
| --- | ---: | ---: | ---: |
| HY-Motion | 0.10 s | 17.6 cm clear | 5.8 cm below the top |
| Mixamo, Vault Over Box | 0.20 s | 14.0 cm below the top | 14.4 cm below the top |

This take reads as a vault. Its right boot needs clearance before the clip can be used for traversal. The control was captured for a box of unspecified height. These measurements describe how each take fits this particular rail.

## Run it

Run from the repo root. The hosted call sends only the text and generation settings. A completed, matching take is reused from disk. Keep generated FBXs and experimental clips in the private scratch directory. Tencent’s licence sets territorial conditions on use of its outputs. [HY-Motion project](https://github.com/Tencent-Hunyuan/HY-Motion-1.0) · [Output terms in section 5(c)](https://github.com/Tencent-Hunyuan/HY-Motion-1.0/blob/master/License.txt)

```sh
lab=prototypes/movement-testbed
study="$PWD/out/scratch/aster/scout-motion-lab"
blender_bin="/Applications/Blender.app/Contents/MacOS/Blender"
vault="$HOME/Projects/Tools/Anim/mixamo_library/Vault_Over_Box__c9c8bc4d.fbx"
python3 "$lab/generate.py" "$study/seed17"
bun run guard "$blender_bin" -b --factory-startup --python-exit-code 1 \
  -P "$lab/bake.py" -- "$study/seed17" "$study/output" --control "$vault"
(cd prototypes/camera-court && bun install --frozen-lockfile)
bun "$lab/build.ts" "$study/output"
```

Open **Scout movement lab.html** inside the output directory. Choose a source, play at full, half or quarter speed, and switch between the side and squad views. **At rail** pauses on the tightest boot clearance. The orange dot is a boot vertex and the pale dot is the grip surface at that point. The timeline scrubs continuously. With focus outside the controls, the arrow keys step by one animation frame. Omit `--control` to test a single generated take.

## What the measurements mean

The Blender bake maps 22 main body joints onto the actual 65-bone Scout skin. It scales root travel by the ratio of leg lengths and retains the movement and timing from the source FBX. It places the rail at the forward position of the highest pelvis frame, independent of wrist and boot contact. A single floor offset grounds the lowest approaching boot over the first 0.3 seconds. There is no per-frame obstacle or foot correction.

The grip centre is 0.96 m above the landing and its radius is 0.065 m, matching the Harbour deck builder. The player uses the city’s rail post and trim material. The contact check samples the skinned right palm and boots at 120 Hz against the cylindrical envelope of the eight-sided grip. Boot clearance is measured vertically for vertices crossing the grip’s footprint. The palm figure measures continuous proximity to the upper half of the grip. It does not measure grip strength or load.

## Verify or record

Godot and the offline browser both check the hips, right hand and both feet against Blender at the approach, mid-clip, worst crossing and end. The browser check also exercises scrub, play, speed, source, camera and narrow-screen controls. The film records the interactive player at normal speed and then half speed, with a short hold at contact.

```sh
bun run guard godot --headless --path "$study/output" \
  --script "$PWD/$lab/check.gd" -- "$study/output"
PLAYWRIGHT_CORE="$HOME/.codex/skills/anima/node_modules/playwright-core" \
CHROMIUM="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  bun run guard node "$lab/review.cjs" "$study/output" --film
```
