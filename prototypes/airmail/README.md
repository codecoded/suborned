# Meridian Air Post

The District Records Office and Handover now have a separate playable Godot scene. It uses the same street kit, crowd assets and camera. [Play and test The Handover](HANDOVER.md)

A playable street and rendering study for The Suborned. The Fixer starts at the Evening Post in Parcel Court, the working yard behind Meridian's tram avenue. A flower seller, a print shop and a fruit receiving dock share two narrow lanes. The exits lead back to the original postal concourse and tram stop.

## Play

On Apple Silicon, open **Meridian Air Post.app**. From source, use Godot 4.7.2 with the Forward+ renderer.

```sh
cd prototypes/airmail
godot --headless --path game --import
godot --path game
```

Click pavement to walk, or use WASD. Click a resident to walk up and talk, or press E beside them. Click an answer or use its number. Escape closes a conversation. Right-drag to turn, Tab to switch between street and overhead views, scroll to zoom overhead and H to hide the interface. The Fixer starts in hand. Returning to street view follows the operative you selected on the map. The block runs independently of the Unity campaign.

Jamie Smalls knows Angela Hardin, the flower seller. Angela knows Gustav Lindahl, the fruiterer with the handcart. Ask Jamie to get the first edition to the press. Follow the handoff or carry on walking. When Gustav arrives, the shutter lifts and everyone can use Press Cut. Sending his next load to Fruit Returns opens the receiving hatch and draws shoppers. You can also help Angela or Gustav and ask directly. The person you ask remembers you. Each person farther down the chain remembers their own contact. The rounds cost nothing, work in either order, and stay available. Closing the game preserves who knows you, earlier deliveries and any errand in progress.

The three residents and the two directed introductions come from Harbour's exported SurrealDB graph. The standalone player reads the baked subset in `game/court_contacts.json`. `author/court_art.py` regenerates it from the same district data the simulation consumes. The press and market work, player trust and trolley movements run locally in this pilot.

The original pale cut-stone paving runs from the postal concourse into Parcel Court. The yard uses Harbour’s three-level trading kit, workroom paintings behind deep sills, scalloped awnings and an overhead parcel conveyor. Printed bills and drains sit on the shared paving. The bindery uses weathered brick. [Brick Wall 02](https://polyhaven.com/a/brick_wall_02)

The overhead camera looks along the lane. Shops, roofs and the conveyor stay in view as you walk, turn and zoom. When a roof covers the Fixer or a resident you have selected, you can still follow their moving silhouette. Point at a resident to see their name.

In squad view, click an operative or their portrait, or use **1–4** for Scout, Fixer, Tech and Enforcer. Hold **Shift** to add or remove someone. **0** selects the whole cell. Click pavement to move the selection. Each member takes a walkable route to a separate place around that point. You can send the Scout ahead while the Fixer speaks to Jamie. A solid mint ring marks each selected member. Click a resident to have the Fixer handle the conversation.

Choose **Follow cell** beside the portraits to follow all four, or follow the named active operative. Selecting a new operative changes the active agent. **C** cycles free pan, whole cell and active agent. The arrow keys, middle-drag and trackpad pan release the camera. Right-drag or Option-drag turns the view, and the wheel or pinch zooms while following.

A broken gold ring follows the person carrying your request. Press **F** during a delivery to watch the handoffs and stay with the recipient as the shutter opens. Press **F** again to return to the cell or active agent. Between deliveries, **F** reattaches a freely panned camera. **H** hides the portraits, rings and text.

Sixty street extras join the original fourteen residents. Thirty-nine walk eight pavement circuits through the court and both sides of the tram avenue. The others meet at shop windows and wait for the tram. The press workers can take Press Cut after the first edition arrives. Jamie, Angela and Gustav remain the people to speak to for the deliveries.

Beyond the roofs, a three-car skytrain runs around the Skyport and a pair of air cabs cross the bay. Forty-six buildings form the nearer skyline. The distant quays use the towers from Harbour’s Atomic Age panorama. At street level the nearby spires move against that painted shore as you turn a corner.

Run the following checks after importing the Godot project. The street life check follows every extra for a minute and checks both shutter states. The last check uses the real renderer to compare the Fixer on open paving and under the conveyor. To start on the original avenue, add `-- avenue=1` to the player command. A court benchmark accepts `-- yard=1 out=/tmp/parcel-court view=street raster=1080` or `view=iso`.

```sh
godot --headless --path game --script "$PWD/author/court_smoke.gd" -- memory=1
godot --headless --path game --script "$PWD/author/street_life_check.gd" -- memory=1
godot --headless --path game --script "$PWD/author/squad_relay.gd" -- memory=1
godot --headless --path game --script "$PWD/author/cell_commands.gd" -- memory=1
godot --headless --path game --script "$PWD/author/input_smoke.gd" -- avenue=1
godot --path game --script "$PWD/author/court_plan.gd" -- memory=1
```

### Parcel Court on Mac

To record the 21-second walk through the populated court and along the tram avenue, use `godot --path game --script "$PWD/author/street_walk.gd" --fixed-fps 30 --write-movie /tmp/harbour.avi --quit-after 630 -- memory=1`.

The fitted paving build averaged 120.0 fps in squad view and 120.0 fps at street level on the M5 Max Studio at 1920 × 1080. The 95th-percentile frame took 9.16 ms overhead and 9.07 ms at street level. Median total draws were 221 overhead and 169 on foot. Each camera ran two 300-frame passes. The western approach has 5.4 m of fixed clearance at its narrowest measured point. The public walk past the press has 2.4 m along 29.8 m. [Signed player measurements and camera survey](court-paving-results.json)

#### Earlier four-operative build

The preceding four-operative player averaged 120.0 fps overhead on the M5 Max Studio at 1920 × 1080. The 95th-percentile frame took 9.07 ms in squad view and 9.00 ms at street level. The squad route used a median of 216 total draws, up from 184 in the earlier populated build. Each camera ran two 300-frame passes. The M4 Air was offline for this build. [Four-operative timings and package hashes](squad-view-results.json)

#### Earlier build with street crowds

The populated release averaged 120.0 fps in both cameras on the M5 Max Studio at 1920 × 1080. Across 600 measured frames per camera the 95th-percentile intervals were 9.21 ms on foot and 9.29 ms overhead. Median total draws including shadows increased from 127 to 164 on foot and from 161 to 184 overhead. Every sampled frame met 16.67 ms. The M4 Air was offline for this release check. [Populated build measurements and package hashes](street-life-results.json)

#### Earlier build with the restored paving

The build with the restored paving and intact overhead roofs ran on both machines at 1920 × 1080. Each camera followed the route twice, with 90 warm-up and 300 measured frames per pass. The Air ran on AC power.

| Device | Street, mean fps / p95 frame interval | Overhead, mean fps / p95 frame interval |
| --- | --- | --- |
| M4 MacBook Air | 72.8 / 17.53 ms | 62.3 / 17.58 ms |
| M5 Max Mac Studio | 120.0 / 8.81 ms | 120.0 / 8.85 ms |

The Air met the 16.67 ms budget on 62.8% of street frames and 51.2% overhead. The earlier cutaway layout averaged 70.0 fps overhead on the Air. Both Studio routes met the budget on every sampled frame. Median total draws including shadows were 126–127 at street level and 161 overhead. Metal returned frame intervals and draw counters. GPU timestamps were unavailable. [Run settings, frame percentiles and draw counters](court-results.json)

The four shop interiors were made together with the project's subscription Codex image-generation CLI. The exact prompt and source image are in the local ledger for job `119-meridian-airmail`, pass `court`. The printable paper, hanging blade sign and district contacts are generated by `python3 author/court_art.py .`. The Blender conversions are `author/market_library.py` for trading props and `author/life.py` for the Fixer, the three residents and Gustav's push animation. [In-game workroom atlas](game/assets/yard_workrooms.jpg) · [Local generation prompt and ledger](../../paid/119-meridian-airmail/ledger.jsonl)

L cycles through the original daylight, the relit arcade and the relit arcade with the postal finishes. The player opens with all finishes enabled. Walk from the tram stop to the booking counter to cross the sun line. The collection box opposite that counter carries a cast roundel, letter slot and service door.

## Finished arcade

The same signed Apple Silicon player ran on the M4 MacBook Air and the M5 Max Studio. Each cell below gives mean fps and the 95th-percentile frame interval for the finished materials. The Air ran on AC power. Each route has two passes in opposite test order, 85 warm-up frames per pass and 440 measured intervals.

| Device and render target | Pavement | Entering the arcade | Squad view |
| --- | --- | --- | --- |
| M4 Air, 1920 × 1080 | 60.7 fps / 17.39 ms | 66.3 fps / 17.68 ms | 64.0 fps / 17.55 ms |
| M4 Air, 1280 × 720 | 65.8 fps / 17.61 ms | 65.5 fps / 17.50 ms | 64.7 fps / 17.77 ms |
| M5 Max Studio, 1920 × 1080 | 120.0 fps / 9.30 ms | 119.9 fps / 9.32 ms | 120.1 fps / 9.32 ms |

The relit and finished treatments both drew a median of 80 total draws on the pavement, 78 at the threshold and 117 overhead on both machines. The eight additional finish textures occupy 6.0 MiB in the imported ASTC payloads including mip levels. The baked diffuse grid adds 47 KiB. The final player archive is 39.6 MiB.

On the Air the relit 1080p control measured 17.40, 17.56 and 17.57 ms p95 on those routes. With the finished surfaces, 51–59% of the individual Air frame intervals at 1080p met 16.67 ms. Dropping to 720p left p95 close to the 1080p result. These are presentation intervals from short runs. Metal returned no per-frame GPU times in this player. The raw comparisons include per-pass percentiles. [Lighting and material results](lighting-results.json)

## Original geometry study

Measured on a Mac Studio with an M5 Max and 128 GB of unified memory, running macOS 27.0.1 and native Metal. Draw calls below are the median total per frame, including shadows. The 95th percentile is the frame interval that 95% of the samples met or beat.

| Play camera | Mean fps, full / optimized | 95th percentile, full / optimized | Draw calls, full / optimized |
| --- | ---: | ---: | ---: |
| Over the shoulder | 120 / 120 | 9.44 / 8.60 ms | 99 / 80 |
| Isometric | 120 / 120 | 9.30 / 8.73 ms | 188 / 139 |

Both versions settled near the Studio's 120 Hz presentation cadence. Grouping reduced submissions by 19% on the street and 26% overhead. Instancing each repeated module type separately increased the street total to 108 draws. Spatially combining different modules that shared the atlas handled this block better.

The open passage took 8.38 ms at the median with 47 draws. Turning the same three bays into an L took 8.39 ms with 48 draws. The M4 MacBook Air completed the same geometry test on AC power. The grouped street averaged 61.4 fps at 17.60 ms p95. The grouped isometric route averaged 64.7 fps at 17.44 ms p95.

During a separate 125-second run alternating between cameras, the player's macOS resident set went from 263.3 to 264.7 MiB after warm-up. Godot reported 144 live resources at both ends. The native player archive is 35.0 MiB.

## The kit

The Blender source builds 14 parts with three authored levels of detail per part. Each mesh has one single-sided opaque PBR material. The kit includes three vaulted counter bays, a rotunda and roof lantern, a clock tower, two ribbon-window frontages, a dispatch end wall, a distant spire, a cast-letter sign, a postal box, a parcel trolley, a bench and a flower trough. Frontage and vault sections meet on six-metre sockets. The mesh names end in `_L0`, `_L1` and `_L2`. Use one level at a time.

The portable kit archive includes the packed Blender scene, the casting master, a self-contained PNG-textured GLB, 2K and 1K KTX2 GLBs and a triangle inventory. Their four mipmapped KTX2 maps occupy an estimated 10.7 and 2.7 MiB respectively on a compatible GPU. The Godot project keeps the same maps as importable sources and builds native compressed textures.

The rectangular rooflights, rotunda lantern and dispatch return are modelled for the overhead and street cameras. A fixed reflection panorama from the arcade supplies local shapes in the metal and glazing. The game draws the daylight sky separately. People, the tram, foliage and shadows remain live. The flying camera adds light haze in its first two shots.

## Reproduce the measurements

The benchmark uses the exported ARM64 release and a fixed 1920 × 1080 render target with render scale 1 and VSync disabled. The visible window can be smaller. The normal player uses VSync. With Godot's matching macOS export template installed, run the following from this directory.

```sh
python3 author/pack_mac.py "/tmp/Meridian Air Post.app"
player="/tmp/Meridian Air Post.app/Contents/MacOS/Meridian Air Post"
"$player" --resolution 1280x720 --disable-vsync -- \
  out=/tmp/meridian-benchmark raster=1080 suite=1 repeats=2 warm=85 frames=220
godot --headless --path game --script "$PWD/author/input_smoke.gd"
```

Each repetition follows the same street, isometric and corner routes. The second pass reverses the case order. After 85 warm-up frames the recorder retains 220 intervals per case. The nine conditions produce 3,960 measured frames on each machine. The complete percentile and draw-count results are in [results.json](results.json).

| Mode | Rendering |
| --- | --- |
| `full` | Individual modules at highest detail, individual street fixtures, occlusion off |
| `instances` | Distance-based LODs and spatial MultiMesh groups per module type, individual street fixtures, occlusion off |
| `lod` | Shared-material meshes combined within 18 m cells and by prop size, grouped street fixtures, occlusion off |
| `optimized` | The same combined meshes with solid building cores used for occlusion |

The open and turned corner use the same three frontage bays and their dispatch return. Only their positions and orientations change. The route, sky, actors, number of modules and material set match. Visible and shadow-pass counters are reported separately. Frame intervals include presentation and scheduling. The Metal backend returned no GPU timing samples.

For the lighting and material comparison, use the following release commands. The 720p control uses the ordinary player viewport. Run the three treatments on both routes and the threshold crossing before comparing percentiles.

```sh
"$player" --resolution 1280x720 --disable-vsync -- out=/tmp/postal-1080 raster=1080 lightbench=1 repeats=2 warm=85 frames=220
"$player" --resolution 1280x720 --disable-vsync -- out=/tmp/postal-720 lightbench=1 repeats=2 warm=85 frames=220
python3 author/report.py --finishes --studio /path/to/studio-1080 --air /path/to/air-1080 \
  --air-window /path/to/air-720 --archive "/tmp/Meridian Air Post.zip" --output lighting-results.json
```

For the 125-second camera loop, `python3 author/resident_memory.py "$player" /tmp/meridian-soak` records the macOS process resident set alongside Godot's resource counts. This Metal build returned an invalid texture byte counter. The report leaves that field empty.

To capture the four-shot camera move at a fixed 30 fps, run the following. Movie capture is separate from the benchmark.

```sh
godot --path game --script "$PWD/author/film.gd" --resolution 1440x810 \
  --fixed-fps 30 --write-movie /tmp/meridian.avi --quit-after 420
```

For the updated 20-second street, collection box, loading counter, threshold and squad shots, change the frame count to 600 and append `-- postal`.

## Asset sources

The store's `concepts/AtomicAge/monorail_terminal.png` guided the shell rhythm and tower. The rotunda draws on `concepts/Streets/hero/hotel_frontage.png`. The distant shoreline is clipped from `concepts/AtomicAge/skyline_panorama.png`. The street follows the project's Harbour palette, flush tram rails and wire-free transit. [Suborned art bible](../../contracts/style/art-bible.agent.md)

The two animated figures and the tram derive from existing Harbour L1 meshes. The palm comes from the store's `testbed-art/palm/palm-gameplay-v1.glb`. Four original workroom studies were generated with the project's Codex art helper and incorporated in the counter atlas.

The road, terrazzo aggregate and daylight panorama incorporate CC0 source material. [Asphalt 04](https://polyhaven.com/a/asphalt_04) · [Terrazzo Tiles](https://polyhaven.com/a/terrazzo_tiles) · [Kloofendal partly cloudy pure sky](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky)

The stone courses use the photographed colour, OpenGL normal and roughness from Poly Haven's Marble 01, repeated across 2.40 m on walls and 2.85 m on paving. The stone keeps the scan's natural pits and coursing. The other finish maps and the lettering are authored for this kit. [Marble 01](https://polyhaven.com/a/marble_01) · [CC0 licence](https://polyhaven.com/license)

Horror Asylum's shipped `mat_asylum_arch` and `mat_asylum_props` informed the material treatment. Its 2K architecture page gives glazed tile, plaster and flooring distinct colour, relief and roughness. Meridian uses a vitreous 240 × 120 mm faience wainscot, a polished loading edge, folded copper roof sheets and a collection hatch. Graphics occupy their own UVs. Each bay and prop retains one opaque material and all three mesh LODs. Source reference in the neighbouring project is `src/blender/common/materials_high.py` and the 2K glTF material resources under `viewer/public/models`.

The new sun direction matches the daylight panorama. A 50 × 12 × 20 irradiance grid stores sky visibility and a first warm reflection off the static arcade for architecture, paving and moving residents. Four unshadowed, limited-range counter lights share one visible fitting mesh. A fixed reflection capture carries the shape of the street into the polished metal.

The booking, dispatch, travel and locker windows use the original paintings at their full resolution. A depth mask places the ornaments and desks forward of the shelves as the camera passes. Warm interior light is strongest on the lamps and the illuminated route map.

## Rebuild the architecture

The four operatives use their Harbour rigs and original portrait cameos. The Scout, Tech and Enforcer each use one skinned mesh, one material, a 1K colour texture, generated distance LODs and 5,000 triangles at full detail. The Scout’s coat, face, gloves and shoes share an atlas. The Tech’s visor and work suit share another. Unity normal maps and packed surface masks supply the relief, roughness and metal response on all four operatives. To rebuild the four operatives and their portraits, run these commands from this directory.

```sh
repo="$(git rev-parse --show-toplevel)"
rigs="$(mktemp -d)"
python3 author/cell_wardrobe.py "$repo" "$rigs"
blender -b -P author/life.py -- "$repo" "$rigs" scout tech enforcer fixer
python3 author/split_images.py "$rigs/scout.glb" "$rigs/tech.glb" "$rigs/enforcer.glb" "$rigs/fixer.glb"
cp "$rigs"/*.glb "$rigs"/*_cameo.png "$rigs"/scout_scout_uniform.jpg "$rigs"/tech_tech_workwear.jpg "$rigs"/enforcer_enforcer_body_albedo.jpg "$rigs"/fixer_fixer_body_albedo.jpg game/assets/
uv run --with pillow python author/figure_surfaces.py game/assets tech scout fixer enforcer cafe_w3 workers_d5 c1 c6
godot --headless --path game --import
python3 author/import_settings.py game/assets scout_scout_uniform.jpg.import tech_tech_workwear.jpg.import enforcer_enforcer_body_albedo.jpg.import $(basename -a game/assets/*_normal.jpg.import game/assets/*_orm.jpg.import)
godot --headless --path game --import
```

The eight crowd outfits share one wardrobe atlas. Walk, idle and conversation clips from the Harbour rigs are baked to a lossless vertex animation texture, with one instanced mesh per outfit. The skyline uses the district kit’s authored tower LODs, reduced sky vehicles and one shared material. To regenerate these assets from a full checkout, run the following from this directory. The source rigs go in a temporary directory.

```sh
repo="$(git rev-parse --show-toplevel)"
rigs="$(mktemp -d)"
blender -b -P author/life.py -- "$repo" "$rigs" --extras d2m d4 cafe_w2 d5c d6 el1 cafe_w5 d4b
python3 author/crowd_bake.py "$rigs" game/assets
blender -b -P author/horizon_kit.py -- "$repo/unity/Assets/Suborned/Kit" "$PWD/game/assets/sky_district.glb"
python3 author/far_quays.py game/assets/shore.png game/assets/far_quays.png
godot --headless --path game --import
python3 author/import_settings.py game/assets
godot --headless --path game --import
```

Use Blender 5.2 and Python with Pillow, NumPy and SciPy. Run from this directory. The resulting Blender file packs the texture maps. The portable GLB embeds them. `author/split_images.py` prepares the Godot copy with external images so a fresh checkout can import the compressed textures before loading the meshes.

```sh
build_dir="$(mktemp -d)"
python3 author/atlas.py --source art --rooms art/workrooms.jpg --out "$build_dir/maps"
blender -b -P author/stamp_bake.py -- "$build_dir/bake" "$build_dir/maps/base.png"
python3 author/pavement.py art game/assets "$build_dir/bake" "$build_dir/maps"
blender -b -P author/build.py -- --maps "$build_dir/maps" --dest "$build_dir/kit"
cp "$build_dir/kit/meridian.glb" game/assets/meridian.glb
python3 author/split_images.py game/assets/meridian.glb
python3 author/finishes.py art game/assets
godot --headless --path game --import
python3 author/import_settings.py game/assets
godot --headless --path game --import
```

The authoring scripts also include the six-face static reflection capture and the image projection used by the sky shader. To rebake after changing the street, run `godot --path game --script "$PWD/author/reflection_faces.gd" --resolution 512x512 -- "$build_dir/faces"`, then `python3 author/reflection.py "$build_dir/faces" game/assets/arcade_reflection.jpg`.

For the updated kit, run `python3 author/finish_library.py "$build_dir/kit/meridian.blend" game/assets "$build_dir/Meridian postal kit.blend"`. The Blender file has all 42 meshes, 12 reusable material assets, metric UVs and packed base colour, normal and ORM maps. The single-material game shader additionally applies the handled-counter polish and view-dependent depth at the service windows.

To rebuild the lighting field and reflection, use the same module placements and meshes as the player.

```sh
godot --headless --path game --script "$PWD/author/arcade_positions.gd" -- "$build_dir/positions.json"
blender -b -P author/bake_arcade.py -- "$PWD/game/assets/meridian.glb" "$build_dir/positions.json" "$build_dir/arcade.rgba"
godot --path game --script "$PWD/author/pack_irradiance.gd" -- "$build_dir/arcade.rgba" "$PWD/game/assets/arcade-field.res"
godot --path game --script "$PWD/author/reflection_faces.gd" --resolution 512x512 -- "$build_dir/late-faces" lighting=arcade
python3 author/reflection.py "$build_dir/late-faces" game/assets/arcade_latelight.jpg
```

### Parcel Court paving and roof kit

Coming from the west, the rounded dispatch wing turns the approach toward the Evening Post. Three north-facing roof lights run above its sorting windows. Long terrazzo panels carry the public walk past the press island to the returns window. At the loading bay, 235 × 470 mm vitrified pavers interlock and end against a granite edging course. The trolley turns across these blocks and the continuous drain runs beside the unloading face.

A 1.42 m mineral-glass swallow sits in a fan of cut terrazzo at the postal counter sill. The pneumatic post has one service lid on its west side. Three reinstated limestone flags follow the service run. The press shutter has the other lid. The stones and their weathering use the casting positions from `game/court_services.json`. Four interlocking 2.4 m pieces give the tram booking windows a field, straight band, quarter-turn and fan. The landing ends at the window jamb. The waiting bays follow the six-metre arches. At the street edge, twenty bevelled granite lengths share the pavement draw batch. Five flush fittings share a second atlas. Each of the nine portable kit pieces has two authored levels of detail.

The twelve street-wear stamps in `author/court_decals.py` have physical scales, pigment, roughness and relief. Fifty-six placements bake into the pavement, including heel polish in the queue, silt at the drains, ink beside the press bundles and rubber at the goods door. The 2048 × 1024 colour and finish maps cover 64 × 32 m from the west approach through the booking platform. Each cut flag samples the inside of a photographed stone. A repeating 512 px aggregate map carries fine mineral detail at street level. The loading joints use the same two-square bond in the bake and the shader. Eight cutout paper and botanical designs supply 25 small details in three local batches. The swallow artwork came from the project's subscription image-generation ledger for job `119-meridian-airmail`, pass `terrazzo`.

The florist grows stock under a green glasshouse. The sorting hall has a ribbed observation lantern, a roof code for mail pilots, a flanged duct and a pressure fan. Sunlight and the first bounce off the surrounding geometry are baked into the court volume. The pavement has a separate 640 × 256 sky, sun and bounce map sampled every 9.4 cm, including the western approach. People still cast moving shadows.

The following commands regenerate the two textured Blender/glTF kits and the Godot geometry. Run them from the pilot directory with the same Python and Blender versions as the postal kit above. The Blender file contains both detail levels. The two textured GLBs show the pieces at their real scale, spaced apart for inspection.

```sh
python3 author/court_paving.py art game/assets
python3 author/paving_cast.py art game/assets
python3 author/paving_courses.py art game/assets
python3 author/court_ephemera.py game/assets
python3 author/sorting_deck.py art game/assets
blender -b -P author/pavement_kit.py -- "$PWD/game/assets" "$build_dir/pavement"
python3 author/court_decals.py "$build_dir/pavement"
godot --headless --path game --import
python3 author/import_settings.py game/assets
godot --headless --path game --import
```

To film the six matched camera moves on either player pack, run `godot --main-pack "/path/to/Meridian Air Post.pck" --script "$PWD/author/pavement_walk.gd" --resolution 1280x720 --fixed-fps 30 --write-movie "$build_dir/court.avi" --quit-after 625 -- memory=1`. The recording follows the same squad orders in both builds. For the working doorways and surface wear, use `author/court_details.gd` and 545 frames. For the pieces apart, assembled and installed, use `author/pavement_assembly.gd` and 480 frames. The fixed walk and threshold widths can be sampled with `godot --headless --path game --script "$PWD/author/court_clearance.gd" -- memory=1`.

For layout review, capture the court, post forecourt, receiving lane and tram windows straight down. At each location, 34 m shows the block silhouette, 18 m shows how the squad can cross it, and 10 m shows what each paving detail serves. The camera keeps north up and freezes the same simulation tick at every zoom. Add `street=1` for four walking-height material views. Run the command against both player packs to compare a change at the same coordinates.

```sh
godot --main-pack "/path/to/Meridian Air Post.pck" --script "$PWD/author/ground_survey.gd" --resolution 1280x720 --fixed-fps 30 -- memory=1 "proof=$build_dir/overhead"
```

The court has its own daylight bake. It samples the fixed shops, awnings, roof monitors and conveyor, leaving the moving shutter and trolley out. Both people and paving sample the same volume. To regenerate it after moving a shop, use a temporary directory and run the final packing step with Metal enabled.

```sh
build_dir="$(mktemp -d)"
godot --headless --path game --script "$PWD/author/court_shell.gd" -- memory=1 "geometry=$build_dir/court.bin"
blender -b -P author/bake_pavement_light.py -- "$build_dir/court.bin" "$PWD/game/assets/court_paving_light.png"
blender -b -P author/bake_court.py -- "$build_dir/court.bin" "$build_dir/court.rgba"
godot --path game --script "$PWD/author/pack_irradiance.gd" -- "$build_dir/court.rgba" "$PWD/game/assets/court-field.res" court
godot --headless --path game --import
```
