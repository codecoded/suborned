# Light on Harbour stone

Exchange Gallery is the finish reference for all dry public paving. The café’s warm limestone, Radiogram’s pale travertine, Crown’s rose marble and Zephyr’s dark basalt each keep their own grain, joints and inlays. A broad reflection moves across the stone as the camera turns. Brass, glass and the wet mosaic at Sunset Lido catch sharper highlights. The phone film opens on Exchange Gallery, reaches Zephyr at three seconds and the Lido at six. [Compare Zephyr Hall](https://records-office.suborned-controls.pages.dev/stone.html?view=zephyr) · [Watch the short film](https://records-office.suborned-controls.pages.dev/watch)

## What the engine renders

The public approaches to Civic Records and Atlas Daily occupy cells 1 and 2 of the 2048 × 1024 paving atlas. `author/public_paving.py` samples the underlying city sheet at their edges and bakes the mineral stock, joints, inlay and roughness into the same two maps. At Sunset Lido the existing pool border carries an arclength coordinate and a coordinate across the rim. They keep the ceramic courses and the ivory wave attached to the curved pool as the camera turns. [Compare the three playable locations](https://records-office.suborned-controls.pages.dev/harbour-underfoot/).

A second 1024 × 512 sheet supplies the visible stone grain at a fixed scale independent of the plan. A 1.86 m cut of fossil limestone spans the paving and stair returns. Atlas Daily's charcoal terrazzo repeats over 0.86 m. Each material has its own roughness in alpha and a wrapped margin for filtering. The brass inlays retain their polish. Civic wall stone uses the same limestone specimen in its existing façade atlas. Run `python3 prototypes/airmail/author/quarried_surfaces.py` and `python3 prototypes/airmail/author/architectural_finishes.py` to reproduce the maps from the checked-in ImageGen source. [Limestone specimen](https://records-office.suborned-controls.pages.dev/harbour-underfoot/shell-limestone.jpg) · [Terrazzo specimen](https://records-office.suborned-controls.pages.dev/harbour-underfoot/venetian-terrazzo.jpg)

At Civic Records the ordinary street paving reaches the first stone riser. Each of the six steps has a 44 mm hardwood cap, with the grain running across the flight and a narrow bronze insert let into its rounded front edge. The timber uses the existing architectural grain atlas. Four pale limestone flags span the width of the flight on the landing. Their joints line up with the stair cheeks, and navy coping picks up the enamel on the entrance plaque. [Overhead view](https://records-office.suborned-controls.pages.dev/harbour-underfoot/records-steps-plan.jpg) · [Previous layout](https://records-office.suborned-controls.pages.dev/harbour-underfoot/records-steps-plan-before.jpg)

The Lido pool tiles receive animated refracted light from a separate 512 × 512 greyscale image. Run `python3 prototypes/airmail/author/lido_surfaces.py` to rebuild it. All three original ImageGen plates and prompts are recorded under `416-harbour-cut-stone`.

| Surface detail | How it reaches the screen |
| --- | --- |
| Daylight sky | One 1024 × 512 panorama stores the blue gradient, cloud highlights and glow towards the sun. The bake reads the street sun from `harbour_floor_light.json` and reprojects the source HDR clouds onto its bearing and elevation. The sky shader samples this texture and composites the distant quays along the horizon. |
| Daylight bouncing off architecture | A 2048 × 2048 irradiance atlas has charts for the five districts on four public levels. The current Harbour bake traces 64 cosine-weighted rays from each of 872,683 receiving points against the city mesh. Intersected surfaces return reflected daylight and window emission. The café awning also has a visibility-tested disk-light approximation. Godot supplies the direct sun and moving shadows. |
| The view moving across a stone tile | Nine local captures and five district skylines share a prefiltered radiance atlas. For a tile inside a local capture, the shader intersects its reflected eye ray with the capture box and samples that direction from the capture’s original eye. Outside it, the district skyline supplies distant light. Roughness selects between adjacent prefiltered bands. |
| Architecture reflected in water | The atom fountain and both Sunset Lido pools have their own 4 × 4 grid of offline captures. A 1536 × 512 texture holds all 48 angular views of the nearby static street. The water shader blends the four closest positions with the wider district reflection. The ripples, moving highlights and jet flow animate in the game. The fountain samples its original mosaic and jet-impact distances from one mipmapped texture. |
| Finish and wear | Mineral colour, surface slope, roughness, sealing and metal coverage are separate. The eight-module sheet and district inlays follow the plan. Tyre wear follows 20 road centrelines. Low-roughness brass, damp rims, honed stone and dry service setts respond differently to the same incoming light. The rougher café binder spreads the window reflection across its chips. |

For diffuse stone the cosine-weighted sample average estimates irradiance divided by π. The specular bake draws six square faces at three exposures and convolves five roughness bands with a GGX distribution using α = roughness². Godot applies its view-dependent Fresnel and environment BRDF after inserting the sampled radiance. The artist controls the exposure of this reflection and the attenuation of the pale stone beneath it. These values were tuned against the elevated squad camera. They are an artistic approximation of sealed stone. [Epic’s real-time shading course](https://cdn2.unrealengine.com/Resources/files/2013SiggraphPresentationsNotes-26915738.pdf) · [Filament’s material model](https://google.github.io/filament/main/filament.html) · [Godot’s Compatibility shader](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/shaders/scene.glsl)

Baking the fixed street takes work out of every gameplay frame. Local parallax anchors the architectural reflection as the camera turns. Both techniques have been used in shipped games. Harbour uses its own source geometry and camera measurements. [Activision’s large-scale lighting](https://research.activision.com/publications/2021/09/large-scale-global-illumination-in-call-of-duty) · [Sébastien Lagarde on local image-based lighting](https://seblagarde.wordpress.com/2012/09/29/image-based-lighting-approaches-and-parallax-corrected-cubemap/)

Dry stone, asphalt, wet rims and upper decks sample the district bake. The basin shader adds sharper local architecture at street height and blends back to the district capture at planning height. A pedestrian still casts a moving sun shadow. The optional `--live-water` reference also mirrors moving figures with a 384 × 216 second view at 16:9. The ordinary game samples the baked field and creates zero reflection viewports. [Water shader technique](https://developer.nvidia.com/gpugems/gpugems/part-i-natural-effects/chapter-1-effective-water-simulation-physical-models) · [Position- and direction-dependent appearance](https://grail.cs.washington.edu/projects/slf/papers/siggraph2000-wood-slf.pdf)

## Public light fittings

The Lyric, Civic Records, café awning and boulevard lanterns share a 512 × 512 mipmapped atlas. The two upper quadrants supply the glass face and flutes. The lower quadrants supply spun nickel and brass. The shader combines the pressed pattern with the Harbour reflection capture. Each fitting has a closed lens and an opaque metal socket. The Lyric soffit carries the local reflected light, and the floor bake samples the glass faces.

The measured profiles live in `prototypes/camera-court/massing/luminaire-profiles.js`. The city exporter and the Lyric and café mesh builders all read those profiles. Run `python3 prototypes/airmail/author/luminaire_stock.py` to rebuild the optics from the checked-in ImageGen stock. Run `python3 prototypes/airmail/author/lyric/build.py` for the theatre and instanced café mesh. The city mesh and floor light use the rebuild commands below.

## Wear on the working streets

At Rocket Lane, runoff deposits silt against the drain casting and the low point holds water. Tyres burnish traffic lanes, while dried grit roughens the shoulders. Dispatch has paired trolley scuffs that turn out of its loading door. The café, ticket office and getaway have short runs of reclaimed flags aligned with their 1.2 m paving grid. Sunlight still glances off the better-kept walking routes. [Compare the matched game views and watch the phone film](https://records-office.suborned-controls.pages.dev/street-wear/)

The material authoring scripts print ImageGen masks for silt, rubber, runoff and salt onto the existing compressed maps. Placement uses façade joints, chair positions, actual planter rectangles, street kerbs and the surveyed pool edges. Sunset Lido packs water and dry mineral on opposite sides of a neutral blue value. The shader discards one quantization step around neutral to keep distant dry stone out of the wet reflection path.

The ImageGen source plates are in `paid/395-harbour-street-wear/codex/`. To replace the weathering plate, run `python3 author/wear_transfers.py <four-up.png>` from `prototypes/airmail`, then rebuild the paving, wall and road maps. Pass `--source <four-up.png>` to `kerb_remnants.py` when replacing the papers and leaves. Both optimized sheets ship in the checkout.

Loose leaves, passenger transfers and receipts use a single 256 × 256 cutout sheet. The baker casts down to the rendered pavement and combines 57 pieces into eight local meshes. Each piece takes four triangles for its fold. Godot culls the batches at 42 metres. The whole sheet costs 87,408 bytes in BC3 with its mip chain. In 24 matched native views, the debris added zero to two draws and up to 76 submitted triangles per frame.

## Where the frame budget goes

In a sampled café orbit, the sun submitted about 280 shadow draws per frame. The previous water camera added around 80–85 draws per update across the same turn. The street uses four shadow cascades because the stairs and railings need readable edges. A lower-detail mesh dedicated to static architecture shadows is a candidate for a separate test. The 4× MSAA setting remains in use. [Godot lighting and shadows](https://docs.godotengine.org/en/4.7/tutorials/3d/lights_and_shadows.html)

A trial batched the same asphalt and sidewalk geometry into wider areas. The street kept its appearance across 22 camera views and used fewer draws. Median GPU time did not improve consistently on the Air, so the production street retains its smaller culling regions. Distant facade detail can share a material and a mesh within each visible block. Test overhead and squad angles separately because buildings occlude different parts of the city in each. [Godot visibility ranges](https://docs.godotengine.org/en/4.7/tutorials/3d/visibility_ranges.html) · [Godot occlusion culling](https://docs.godotengine.org/en/4.7/tutorials/3d/occlusion_culling.html)

## Results on the M4 Air

### Fountain Square and Sunset Lido

The same published game allows a direct comparison between shader water and the live reference camera. Each short run contains 360 display-paced frames at 1280 × 720 with 4× MSAA. Draw totals come from a separate replay of the same route.

| Camera and water | Mean FPS | 95th-percentile frame interval | Reflection camera draws per 360 frames |
| --- | ---: | ---: | ---: |
| Café, shader water | 30.4 | 66.7 ms | 0 |
| Café, live mirror | 53.7 | 33.3 ms | 12,486 |
| Lido, shader water | 25.1 | 116.7 ms | 0 |
| Lido, live mirror | 59.2 | 16.8 ms | 7,489 |

A 7,200-frame café turn with shader water averaged 59.9 FPS. Its 95th-percentile frame interval was 16.7 ms and 10 frames exceeded 25 ms. The Air was also running an iOS Simulator graphics workload and switched between battery and AC power. Overall FPS varied between runs. The water shader consistently removed the second scene render. [Published comparison](https://b0330cc8.suborned-controls.pages.dev/water/) · [Measurements and conditions](harbour-water-results.json)

### Stair and shadow edges

Harbour’s 13 public flights have level treads, raised stone edges and a continuous sloping underside. At Zephyr Hall the old tread boxes formed a second staircase underneath that was visible in the silhouette and the cast shadow. The Records Office player uses 4× MSAA and four directional shadow cascades within its 2048-pixel atlas. The floor light maps were baked again against the rebuilt flights.

In matched 720 × 900 captures, the shadow edge’s 95th-percentile variation across adjacent image rows fell from 3.81 to 1.35 pixels. The M4 Air held 60 fps in the 360-frame browser turn at both 1280 × 720 and a 2880 × 1620 game viewport. At 720p, the uncapped 95th-percentile GPU time increased from 7.41 to 8.33 ms. [Before and after at Zephyr Hall](https://219774bc.suborned-controls.pages.dev/edges) · [Measurements and method](harbour-edge-results.json)

### Earlier release with live water

The café, Crown Circus, Sunset Lido and Zephyr Hall each averaged 60 FPS in short 1280 × 720 camera turns on the M4 Air. In the matched uncapped Zephyr turn, the previous basalt used 7,055 extra reflection draws across 360 frames. Satin used zero. The Lido continued to refresh its reflection when the pools were in view. Radiogram averaged 56.0 and 55.4 FPS in two runs. The previous finish averaged 55.8 FPS on the same route. Two consecutive samples within one loaded satin session averaged 55.7 and 60.0 FPS. [City measurements](handover-results.json)

### Crown finish study

During the same six-second Crown Circus turn at 1280 × 720, the previous polish drew the reflection camera on 144 of 360 frames. That pass issued 4,038 WebGL draw calls in each uncapped run. The satin version issued zero. In two runs per finish, the mean of the 95th-percentile GPU query times fell from 8.66 to 7.86 ms. The median stayed near 4.15 ms. In separate display-paced runs both builds averaged 60.0 FPS with a 16.7 ms 95th-percentile frame interval. With satin, a 1920 × 1200 browser drawing buffer averaged 59.8 FPS and 2880 × 1864 averaged 60.0 FPS. These are short camera turns in headless hardware Chrome on the M4 Air. [Satin measurements](handover-results.json) · [Previous polish](https://07c6e435.suborned-controls.pages.dev/stone.html?view=crown)

### Earlier district-wide reflection study

At 1280 × 720 the public browser export averaged **59.3 FPS** on the Dispatch approach, **60.0 FPS** orbiting Crown Circus and **59.5 FPS** orbiting Zephyr Hall. Their 95th-percentile frame intervals were 16.7, 16.7 and 16.8 ms. Three of the 360 Zephyr frames exceeded 25 ms. Crown had zero in its paced run.

| Paired uncapped GPU measurements | Baked only | With nearby reflections |
| --- | ---: | ---: |
| Crown Circus, mean of two run medians | 4.34 ms | 4.52 ms |
| Crown Circus, mean of two run 95th percentiles | 8.13 ms | 9.22 ms |
| Zephyr Hall, mean of two run medians | 4.96 ms | 4.50 ms |
| Zephyr Hall, mean of two run 95th percentiles | 9.01 ms | 9.66 ms |

The slower frames show the cost more consistently than the medians. The local view updates intermittently, the Air varies its GPU clock, and an orbit changes how much of the city is visible. These six-second game-time samples do not establish a sustained laptop frame rate. On the M5 Max Studio a stock probe updating every frame took a 4.02 ms median whole frame at the frozen arcade. The shipped method took 1.41–1.43 ms in two runs. A once-updated stock probe took 1.34 ms. The web game pack increased from 32.87 MB to 36.35 MB compressed. [All frame measurements and settings](floor-light-results.json)

## Rebuild

From the repository root, follow the Handover instructions to stage the player and export the greybox meshes. The commands use Python with NumPy and Pillow, the pinned Embree environment via uv, and Godot 4.7.2.

```sh
work="$(mktemp -d)"
author="$PWD/prototypes/airmail/author"
records="$PWD/prototypes/airmail/game/records"
mkdir -p "$work/mesh" "$work/probes" "$work/frames"
bun prototypes/camera-court/massing/godot-export.js "$work/mesh"
bun run guard uv run --python 3.12 --script "$author/kerb_remnants.py" "$work/mesh"
python3 "$author/harbour_atmosphere.py"
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --headless --path "$work/game" --script "$author/pack_harbour.gd" -- "$work/mesh" "$records"
cp "$work/mesh/harbour_plan.json" "$records/"
python3 "$author/office_floor.py"
python3 "$author/harbour_district_inlays.py"
python3 "$author/terrazzo_chips.py"
python3 "$author/harbour_lanes.py"
python3 "$author/architectural_finishes.py"
bun run guard uv run --python 3.12 --script "$author/harbour_irradiance.py" "$work/mesh/city.meshes" "$records/floor_irradiance.png" --stats "$work/bake.json"
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --headless --path "$work/game" --script "$author/harbour_mirror_mesh.gd" -- "$records/harbour_mirrors.scn"
bun run guard godot --path "$work/game" --resolution 384x384 --fixed-fps 30 --audio-driver Dummy --script "$author/harbour_radiance.gd" -- --office-review --skytrain "$work/probes"
python3 "$author/harbour_prefilter.py" "$work/probes" "$records/skytrain_harbour.jpg" --skytrain
bun run guard godot --path "$work/game" --resolution 384x384 --fixed-fps 30 --audio-driver Dummy --script "$author/harbour_radiance.gd" -- --office-review --tickets "$work/probes"
python3 "$author/harbour_prefilter.py" "$work/probes" "$records/quay_reflection.jpg" --tickets
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --path "$work/game" --resolution 384x384 --audio-driver Dummy --script "$author/harbour_radiance.gd" -- --office-review "$work/probes"
bun run guard python3 "$author/harbour_prefilter.py" "$work/probes" "$records/floor_radiance.png"
bun run guard godot --path "$work/game" --resolution 384x384 --fixed-fps 30 --audio-driver Dummy --script "$author/harbour_radiance.gd" -- --office-review --live-water --water "$work/water-probes"
python3 "$author/harbour_prefilter.py" "$work/water-probes" "$records/water_radiance.png" --water
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --path "$work/game" --resolution 1280x720 --fixed-fps 30 --audio-driver Dummy --script "$author/harbour_light_film.gd" -- --office-review "$work/frames" --stills
```

For portrait stills use a 720 × 900 window and append `--portrait`. For portrait **movies**, also set the two `display/window/size/viewport_*` settings in a disposable staged project to 720 × 900 before starting Godot. Movie Maker chooses its encoder dimensions at startup. Remove `--stills`, retain `--portrait` and add `--write-movie "$work/portrait.avi"` before `--script`. Then run `python3 "$author/harbour_phone.py" "$work/portrait.avi" "$work/publish"`. FFmpeg and img2webp produce an 18-second HLS stream, a small downloadable MP4 and an animated preview.

## Measure

`author/harbour_gpu.cjs` plays the route twice in hardware Chrome. The first playback records the interval between engine animation callbacks that rendered a frame. The second opens the scene afresh, counts draw calls and samples GPU time on every eleventh drawn frame. Both runs warm up for 90 frames and measure 360 by default. Set `HARBOUR_FRAMES=7200` for about two minutes of display pacing at 60 Hz. The diagnostic replay stays at 360 frames. The tool reports the draw buffer size, allocated MSAA samples, p95 and p99 frame intervals and the count over 25 ms.

The orbit holds Q with a fixed simulation step so the camera covers the same angles in each replay. Use `still` to run with normal game time. Browser GPU timer spans include effects of queueing. Older results that collected a query in every animation callback also include the overhead of polling the driver during playback. [Khronos timer query specification](https://registry.khronos.org/webgl/extensions/EXT_disjoint_timer_query_webgl2/) · [WebGL guidance on blocking API calls](https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices)

```sh
url='https://records-office.suborned-controls.pages.dev/'
bun run guard node "$author/harbour_gpu.cjs" "$url" "$work/lido-shader.json" full orbit vsync lido
bun run guard node "$author/harbour_gpu.cjs" "$url" "$work/lido-mirror.json" live orbit vsync lido
HARBOUR_FRAMES=7200 bun run guard node "$author/harbour_gpu.cjs" "$url" "$work/cafe-sustained.json" full orbit vsync cafe
```

The tool uses playwright-core and accepts `PLAYWRIGHT_CORE` and `CHROME` to select the local installation. Native fixed-camera comparisons use `--bench` in place of `--stills`. Append `--live-water`, `--engine-once` or `--engine-live` to isolate each reflection method. The ordinary street run includes the crowd, traffic, cell and interface. [Measured release and hardware results](handover-results.json)
