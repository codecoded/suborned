# Handover operatives

The playable scene loads the four GLBs under `game/assets`. Inspect them in the Records scene with its production materials, skeletons and animation player. The street and the close camera use the same character.

| Role | Source used in the player |
| --- | --- |
| Fixer | Happy Mouse Studio's preferred **v158** in the Air project `b4f3b28b-978d-4033-aed7-85134334da14`, asset `fixer-player-cell-adc07eb2`. The filename is `model-158-clean-cuff-edge-stitched-charcoal-gloves-32f0fb.glb`. It has the separately fitted Tripo head, tailored coat, stitched gloves and long animated ponytail. |
| Scout | The Unity game-fit export in brief 112, including the complete source head, high sneakers, gloves and fitted pistol. The Air's prop-free v17 study has zero animation takes. |
| Tech | The Unity game-fit Tech with the fitted visor and pistol. The Air's Tech player asset has no preferred model selected. |
| Enforcer | The Unity P2 game-fit Enforcer with the carbine, support-hand pose and planted locomotion. The Air preference points to the v14 carry fit. |

For the Fixer, retain all 12,370 face triangles and the separate ponytail skin. Consolidate clothing, head and gloves onto one surface. At close range the body contains 21,216 triangles and the tail 1,587. Godot builds three additional index levels for the body from the same vertices and UVs. The other three cell bodies use 4,989–5,000 triangles each. The pistol's three fitted pieces on the Fixer follow the original socket hierarchy. Scout and Tech share their equipment maps.

The v158 trousers have a fitted knee and upper shin. The offline baker shapes the existing vertices and their normals on both legs. The gait check measures the cloth across and front to back below each knee against its own calf.

Fixer uses the Unity character’s standing **Holster Pistol at Hip** take. The baker fits the gesture to her v158 coat and joins it to her aimed and idle stances. Handover and the showcase both release the prop at the rulebook’s holster time. To regenerate the 16 source samples from the archived Unity FBX, run Blender headlessly with `--python-exit-code 1 -P prototypes/airmail/author/operatives/extract_fixer_holster.py` before baking.

## Movement in Handover

Watch uses the first glance from Adobe Mixamo’s *Unarmed Idle Looking Ver. 2*. The baker fits the head and shoulders to each operative’s idle pose. The held gaze is about 38 degrees off the body’s forward axis. Handover uses this offset to keep the subject in view during the three-second observation. To regenerate the capture, run headless Blender with `--python-exit-code 1 -P prototypes/airmail/author/operatives/extract_watch.py -- /path/to/Unarmed_Idle_Looking_Ver_2__c9ceeb89.fbx`.

Fixer plays the original Adobe Mixamo Standard Walk already rigged for her v158 model. Scout, Tech and Enforcer use the project’s Standard Walk with their individual fits. Scout keeps the original stride, Tech takes shorter steps with his arms closer in, and Enforcer plants his boots farther apart and turns his shoulders less. The four runs use CMU motion capture. A short click walks at 1.48 m/s for Scout, Tech and Enforcer, and 1.30 m/s for Fixer in her heels. A route of at least 5.5 m lets each operative accelerate into their own run. The baker and Godot both read the timing, speeds and first supporting foot from `game/records/cell_gaits.json`. Changing gait or drawing a weapon during a stride preserves foot phase. The stair poses use the measured Harbour treads.

| Operative | Walk source | CMU run | Top run speed |
| --- | --- | --- | --- |
| Scout | Mixamo Standard Walk (c9ccc2e9) | 78_12 | 4.80 m/s |
| Tech | Mixamo Standard Walk | 16_45 | 4.15 m/s |
| Fixer | Mixamo Standard Walk, native v158 take at 30 fps | 09_01 | 4.00 m/s |
| Enforcer | Mixamo Standard Walk | 104_37 | 3.35 m/s |

Motion capture comes from the Carnegie Mellon University Graphics Lab, supported by NSF EIA-0196217. The BVH conversion is by Bruce Hahne. [CMU usage terms](http://mocap.cs.cmu.edu/faqs.php) · [pinned BVH source](https://github.com/una-dinosauria/cmu-mocap/tree/09a07f54f3bbb58797325f009282d0b2048a2871/data).

Each game rig contains 23 standard clips. The authored stride landmarks in `cmu_strides.npz` stay with the offline baker. Rebuild the four GLBs and verify the exported clips with Python, NumPy and SciPy.

The [cell movement showcase](../../../cell-showcase/README.md) plays all four shipping rigs in a small Godot Web stage. It supports natural-speed and matched-phase comparisons, frame stepping and review notes.

```sh
python3 prototypes/airmail/author/operatives/cell_motion.py
python3 prototypes/airmail/author/operatives/check_gaits.py
python3 prototypes/airmail/author/operatives/check_stairs.py
```

To reproduce the landmark archive, put the eight BVHs above in one directory and run `capture_cycle.py <bvh-directory> cmu_strides.npz` from this folder. The extractor prints the chosen source frames for each take. The Scout’s private HY vault study reads its approach run from the same Scout GLB.

The stair climbs and descents come from separate transfers in CMU take 113_20. On the climb the planted knee extends as the other boot clears the nosing. On the descent the supporting knee yields while the other forefoot reaches the lower stone. Run `python3 stair_capture.py 113_20.bvh cmu_stairs.npz` in this directory to reproduce the stair landmarks. [Recorded staircase take](https://github.com/una-dinosauria/cmu-mocap/blob/09a07f54f3bbb58797325f009282d0b2048a2871/data/113/113_20.bvh)

A complete cycle covers two treads. The game samples it from distance along the actual flight, so a shorter tread changes travel speed while the operative keeps their cadence. The export check measures the skinned soles on the Records steps and both extremes of the gallery geometry. The mission check also measures the planted ankle in world coordinates on both kinds of flight.

Fixer’s **Walk** and **Original walk** share their 35 frame intervals, bone rotations, hip motion and ponytail keys. Her equipped walk uses the v158 model’s original armed take in the same way. The city and the showcase both use these source tracks directly. Enforcer plants his feet farther apart under his coat. Fixer, Enforcer and Tech turn their shoulders against the leading foot, with a smaller turn when holding a weapon. Tech’s walking fit accounts for leg length, boot soles and clearance around his clothing. The baker measures the dressed mesh and writes ordinary joint rotations into the clips. Tech’s running take was recorded at 3.98 m/s, close to his 4.15 m/s game pace.

Each runner uses paired steps from their own take. The planted foot rolls against the ground. After toe-off, the captured thigh and shin put the heel behind the hip, then carry it low through the forward swing. The sole sets the minimum ground clearance. Fixer's hard heel follows the foot bone, the sole bends at the ball, and the soft collar follows the shin.

Tech takes the rotation of each walking boot from the ankle, ball and toe-tip markers in his recording. The heel rolls up while the forefoot is still planted. The toe then releases and the boot swings forward into the next heel strike. The fit uses the undeformed tread and toe joint of each game boot.

Scout’s source is the 35-frame-interval take in `unity/Assets/Suborned/People/Clips/walk.fbx`. The Blender transfer keeps the performer’s hip travel, bone twist and hand poses. In the showcase, **Original walk** plays the take on Scout’s rig and **Walk** plays the street fit. The street fit changes the cycle from 1.167 to 1.155 seconds, shifts the pelvis by up to 2 cm for the soles, and angles the upper arms outward for glove clearance. To revise the level walks on the existing rigs, run `python3 prototypes/airmail/author/operatives/cell_motion.py --walk-only --roles scout tech`. This carries the approved tracks for all other actions into the export.

The export check skins the actual boot vertices on both feet. It measures how far the load-bearing rubber travels across the ground during a step, minimum ankle separation, knee flexion, shoulder carriage and hand position. It compares the two running steps for sole height, ankle angle and knee clearance, and checks Fixer's heel block across all 23 clips. For Fixer it checks that level walking uses the same animation samplers as her source takes. The normal Godot `--office-test` sends all four operatives twenty metres along the Exchange gallery on one frame and checks their arrival order. It also exercises the Dispatch door, the Records stairs and the moving weapon draw.

## Rebuild

Use Blender with the repo's existing character authoring setup. `work` is a scratch directory and `source` is the archived v158 GLB. The atlas builder checks the SHA-256 before it reads a material. From the repository root run

```sh
kit=prototypes/airmail/author/operatives
python3 "$kit/fixer_atlas.py" "$source" "$work/maps"
bun install --frozen-lockfile --cwd "$kit"
bun "$kit/fixer.mjs" "$source" "$work/maps" "$work/fixer.glb"
python3 prototypes/airmail/author/split_images.py "$work/fixer.glb"
```

Use `cell_wardrobe.py` to build the Scout and Tech atlas inputs, then run Blender's `life.py` with the role names `scout tech enforcer rival rival_d`. Split the embedded images and run `figure_surfaces.py` for `scout tech enforcer rival_d`. Copy the GLBs and only their referenced images into the player. The first Velvet Set lookout uses the Unity D4 recolour with its original matte cloth finish. The bay lookout uses the distinct C6 hooded figure and its authored normal map.

Run `python3 prototypes/airmail/author/operatives/rules.py` after changing the Unity rulebook. The original reports are `fire_pistol.wav`, `fire_carbine.wav` and `fire_rival.wav` in Unity's `Resources/Audio/087` directory. The ordinary Handover `--office-test` exercises the actual scene, including selection, held input, occlusion, retaliation, camera shutdown and earlier saves.

The shot atlas grades the four grayscale ImageGen plates from job 424 into flame, vapour, dust and cloth. Rebuild it with `python3 prototypes/airmail/author/operatives/shot_atlas.py paid/424-harbour-shot-effects/codex/optical-elements.png prototypes/airmail/game/records/combat/shot_atlas.png`. The muzzle offsets in `presentation.gd` are the centres of the forward faces of the equipped meshes in right-hand bone space. Re-measure them when replacing an operative or their equipment.
