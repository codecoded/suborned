# Light on Harbour stone

Exchange Gallery is the finish reference for all dry public paving. The café’s green terrazzo, Radiogram’s pale travertine, Crown’s rose marble and Zephyr’s dark basalt each keep their own grain, joints and inlays. A broad reflection moves across the stone as the camera turns. Brass, glass and the wet mosaic at Sunset Lido catch sharper highlights. The phone film opens on Exchange Gallery, reaches Zephyr at three seconds and the Lido at six. [Compare Zephyr Hall](https://records-office.suborned-controls.pages.dev/stone.html?view=zephyr) · [Watch the short film](https://records-office.suborned-controls.pages.dev/watch)

## What the engine renders

| Surface detail | How it reaches the screen |
| --- | --- |
| Daylight bouncing off architecture | A 2048 × 2048 irradiance atlas has charts for the five districts on four public levels. The bake samples actual receiving surfaces. At 865,659 points it traces 64 cosine-weighted rays per point against the city mesh. Intersected surfaces return reflected daylight and window emission. The café awning also has a visibility-tested disk-light approximation. Godot supplies the direct sun and moving shadows. |
| The view moving across a stone tile | Nine local captures and five district skylines share a prefiltered radiance atlas. For a tile inside a local capture, the shader intersects its reflected eye ray with the capture box and samples that direction from the capture’s original eye. Outside it, the district skyline supplies distant light. Roughness selects between adjacent prefiltered bands. |
| A person or close column reflected in water | A second camera supplies the fountain, the Lido pools and their wet rims. Its 384 × 216 image at 16:9 has a 38–76 m far plane. The camera sleeps unless a water mesh or its surrounding splash area intersects the player’s view within range. Updates run at up to 24 Hz during a turn and 12 Hz at rest. The wet mask blends this image into the baked reflection at the water’s edge. |
| Finish and wear | Mineral colour, surface slope, roughness, sealing and metal coverage are separate. The eight-module sheet and district inlays follow the plan. Tyre wear follows 20 road centrelines. Low-roughness brass, damp rims, honed stone and dry service setts respond differently to the same incoming light. The rougher café binder spreads the window reflection across its chips. |

For diffuse stone the cosine-weighted sample average estimates irradiance divided by π. The specular bake draws six square faces at three exposures and convolves five roughness bands with a GGX distribution using α = roughness². Godot applies its view-dependent Fresnel and environment BRDF after inserting the sampled radiance. The artist controls the exposure of this reflection and the attenuation of the pale stone beneath it. These values were tuned against the elevated squad camera. They are an artistic approximation of sealed stone. [Epic’s real-time shading course](https://cdn2.unrealengine.com/Resources/files/2013SiggraphPresentationsNotes-26915738.pdf) · [Filament’s material model](https://google.github.io/filament/main/filament.html) · [Godot’s Compatibility shader](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/shaders/scene.glsl)

Baking the fixed street takes work out of every gameplay frame. Local parallax anchors the architectural reflection as the camera turns. Both techniques have been used in shipped games. Harbour uses its own source geometry and camera measurements. [Activision’s large-scale lighting](https://research.activision.com/publications/2021/09/large-scale-global-illumination-in-call-of-duty) · [Sébastien Lagarde on local image-based lighting](https://seblagarde.wordpress.com/2012/09/29/image-based-lighting-approaches-and-parallax-corrected-cubemap/)

Dry mineral, narrow metal inlays and asphalt use baked district radiance, including the road’s worn tracks and damp gutters. The live image covers nearby pools and the pavement wetted by them. Upper decks, orthographic views, distant buildings and architecture outside the mirror frustum use baked reflections. The planar approximation loses contact accuracy on stairs and slopes. People seen only in a distant or upper-deck capture do not have live reflections there. A moving sun or rearranged city requires a new lighting bake. Godot’s stock ReflectionProbe can also capture buildings once or on every frame. [Godot reflection probes](https://docs.godotengine.org/en/4.7/tutorials/3d/global_illumination/reflection_probes.html)

## Results on the M4 Air

### Stair and shadow edges

Harbour’s 13 public flights have level treads, raised stone edges and a continuous sloping underside. At Zephyr Hall the old tread boxes formed a second staircase underneath that was visible in the silhouette and the cast shadow. The Records Office player uses 4× MSAA and four directional shadow cascades within its 2048-pixel atlas. The floor light maps were baked again against the rebuilt flights.

In matched 720 × 900 captures, the shadow edge’s 95th-percentile variation across adjacent image rows fell from 3.81 to 1.35 pixels. The M4 Air held 60 fps in the 360-frame browser turn at both 1280 × 720 and a 2880 × 1620 game viewport. At 720p, the uncapped 95th-percentile GPU time increased from 7.41 to 8.33 ms. [Before and after at Zephyr Hall](https://219774bc.suborned-controls.pages.dev/edges) · [Measurements and method](harbour-edge-results.json)

### City paving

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
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --headless --path "$work/game" --script "$author/pack_harbour.gd" -- "$work/mesh" "$records"
cp "$work/mesh/harbour_plan.json" "$records/"
python3 "$author/office_floor.py"
python3 "$author/harbour_district_inlays.py"
python3 "$author/terrazzo_chips.py"
python3 "$author/harbour_lanes.py"
bun run guard uv run --python 3.12 --script "$author/harbour_irradiance.py" "$work/mesh/city.meshes" "$records/floor_irradiance.png" --stats "$work/bake.json"
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --headless --path "$work/game" --script "$author/harbour_mirror_mesh.gd" -- "$records/harbour_mirrors.scn"
bun run guard godot --path "$work/game" --resolution 384x384 --audio-driver Dummy --script "$author/harbour_radiance.gd" -- --office-review "$work/probes"
bun run guard python3 "$author/harbour_prefilter.py" "$work/probes" "$records/floor_radiance.png"
python3 "$author/office_stage.py" "$work/game"
bun run guard godot --headless --path "$work/game" --editor --import
bun run guard godot --path "$work/game" --resolution 1280x720 --fixed-fps 30 --audio-driver Dummy --script "$author/harbour_light_film.gd" -- --office-review "$work/frames" --stills
```

For portrait stills use a 720 × 900 window and append `--portrait`. For portrait **movies**, also set the two `display/window/size/viewport_*` settings in a disposable staged project to 720 × 900 before starting Godot. Movie Maker chooses its encoder dimensions at startup. Remove `--stills`, retain `--portrait` and add `--write-movie "$work/portrait.avi"` before `--script`. Then run `python3 "$author/harbour_phone.py" "$work/portrait.avi" "$work/publish"`. FFmpeg and img2webp produce an 18-second HLS stream, a small downloadable MP4 and an animated preview.

## Measure

`author/harbour_gpu.cjs` measures 360 drawn frames after 90 warm-up frames in hardware Chrome. It records real drawing buffer dimensions, frame intervals and disjoint-aware WebGL GPU timer queries. The orbit holds Q with a fixed simulation step so the camera crosses the same angles at different render rates. The display-paced gameplay run uses normal game time. Browser GPU timings depend on clock speed and queueing. Compare paired uncapped runs on the same laptop and report display pacing separately. [Khronos timer query specification](https://registry.khronos.org/webgl/extensions/EXT_disjoint_timer_query_webgl2/)

```sh
url='https://records-office.suborned-controls.pages.dev/'
old='https://a48e6504.suborned-controls.pages.dev/'
bun run guard node "$author/harbour_gpu.cjs" "$old" "$work/zephyr-before.json" full orbit uncapped zephyr
bun run guard node "$author/harbour_gpu.cjs" "$url" "$work/lido-baked.json" atlas orbit uncapped lido
bun run guard node "$author/harbour_gpu.cjs" "$url" "$work/zephyr-satin.json" full orbit uncapped zephyr
VIEWPORT=1920x1200 bun run guard node "$author/harbour_gpu.cjs" "$url" "$work/cafe.json" full orbit vsync cafe
```

The tool uses playwright-core and accepts `PLAYWRIGHT_CORE` and `CHROME` to select the local installation. Native fixed-camera comparisons use `--bench` in place of `--stills`. Append `--atlas-only`, `--engine-once` or `--engine-live` to isolate each reflection method. The ordinary street run includes the crowd, traffic, cell and interface. [Measured release and hardware results](handover-results.json)
