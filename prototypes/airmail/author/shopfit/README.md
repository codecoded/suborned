# Civic shop fittings

The nine pieces in the [Godot library](../../game/roadkit/civic_shop_fittings.glb) are independently placeable. They share one material. In Blender the corresponding asset library is `the-suborned-store/source-art/CivicShopfitKit/Civic Shop Fittings.blend`. Both use metres. Counters and freestanding lamps have a base origin. The shelves, pigeonholes and print frames have a wall origin. The front faces positive Z in Godot.

For a new room, place fittings with `module(name, low)` and `FinishMesh.add`. Each placement accepts a position and a scale. The [Dispatch and Records layouts](rooms.py) show how to combine all the fixed fittings into one mesh per room and viewing distance. Use the same placements for both LODs. Build the silhouettes, shelf openings and depth in geometry. Put screws, stamped borders, walnut grain and print on the shared finish sheets. Configure each new walkable room's footprint in the plan.

Rebuild from the repository root. The intermediate exports below stay in a temporary directory. The two extra exports make an editable Blender library and a standard PBR GLB with embedded textures.

```sh
work=$(mktemp -d)
kit=prototypes/airmail/author/shopfit
python3 "$kit/atlas.py"
python3 "$kit/build.py" --catalogue "$work/parts.glb"
bun run guard blender -b --python-exit-code 1 -P "$kit/blender_source.py" -- "$work/parts.glb" "$work/Civic Shop Fittings.blend" --library-geometry "$work/tangents.glb"
python3 "$kit/portable.py" "$work/tangents.glb" prototypes/airmail/game/roadkit/civic_shop_fittings.glb
```

The game uses one 1024 × 1024 colour sheet and one 512 × 512 surface sheet across all three rooms. The latter stores tangent normal XY in red and green, roughness in blue and ambient occlusion in alpha. `stamp_master.py` builds the high and low brass drawer plate. Its normal and occlusion were baked in Blender onto two triangles. Run `atlas.py --plate-bake <bake-directory>` to refresh the checked-in relief from the skill's `normal.png` and `ao.png`. The colour sheet reuses the café walnut, the Harbour stone scan and the original travel prints.

The ticket-office lantern, enamel and bezel reflect a static panorama captured in Fountain Quay. Capture the six faces with `harbour_radiance.gd -- --tickets <directory>`, then run `harbour_prefilter.py <directory> prototypes/airmail/game/records/quay_reflection.jpg --tickets`. The clock has folded metal hands close up and draws the same time into its distant dial. Both sides use the city clock. Run the review camera with `--finish-views` to compare them alongside the civic, residential and waterfront architecture.

`rail_print.py` draws the passenger map and the adjacent service directory from `harbour_plan.json`. When the network changes, regenerate the plan with `godot-export.js`, then rebuild the atlas. The reader and both mounted map prints use the same 1500 × 670 sheet. The ticket office marker denotes the fixed booking office wherever the player opens the map.

For another exterior revision, compare the same squad view before and after. Photograph returns and junctions from the front, in profile, from behind and below. Run the [Harbour review camera](../harbour_floor_review.gd) with `--office-review <output-directory> --ticket-views` to reproduce the six views. The clock mast has a daylight gap above its cast bracket. The Harbour test checks the gap and both light strips against the rendered mesh at each LOD.
