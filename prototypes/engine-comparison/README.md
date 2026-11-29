# Suborned city system test

The Unity URP and Godot Forward+ players run the same district in native Metal. The mesh pack is generated from Parcel Court's Dispatch Bay, Step Spire and resident el1. Each 26 m block contains three shop bays, a spire and pavement in one opaque mesh. The crowd uses one shared mesh and instanced transforms. A 52° perspective lens follows a fixed route at a 22.05° downward angle.

| Run | Loaded blocks | Nearby moving figures | Persistent contact records |
|---|---:|---:|---:|
| District | 49 | 128 | 4,096 |
| Dense district | 169 | 512 | 32,768 |
| Crossing five block boundaries | 49 | 512 | 65,536 |

The memory-resident tile mesh has 1,706 triangles and each citizen mesh has 1,500. All local figures receive a new transform every frame. Every sixth frame one of sixteen resident buckets updates from its contacts, including people outside the view. The crossing run retires and creates seven block nodes at each boundary. Both players carry the same records across all five boundaries. The runner checks final resident checksums against an independent implementation, plus mesh counts, viewport, graphics backend, instancing and paging.

## November 29 results

On the M5 Max Studio at 1280 × 720, the dense district averaged 57.69 fps in Unity and 60.00 fps in Godot (median of three runs, both targeting 60). The 95th-percentile frame intervals were 18.58 ms and 18.27 ms. Across all 5,400 timed frames, the longest interval was 19.34 ms. Peak process memory in two dense-district launches was 1,401–1,566 MiB for Unity and 481–484 MiB for Godot.

Crossing five block boundaries with 65,536 contact records and 512 nearby figures gave a 95th-percentile city update of 0.147 ms in Unity C# and 0.806 ms in Godot GDScript. On the M4 Air a changed script in a warm project took a median 4.69 s in Unity and 0.14 s in Godot to reach the first headless game update. Unity was 6000.6.2f1 and Godot was 4.7.2 on both machines. The Godot Metal backend returned zero for the viewport GPU timer on the Studio, so we report wall-clock frame intervals and gameplay update measurements. These runs support a streamed Godot district prototype. Production migration depends on the real simulation, saves, art streaming, animation and lighting on the target laptop. [Per-run results](results.json)

## Reproduce on macOS

Use the versions in [the results](results.json). Commands below start in the repository root. Point the player builds and measurements into scratch. Use a separate writable copy of the fixture on a machine running a licensed Unity Editor. Both native players must run successively on the same Mac for the comparison.

```sh
fixture="$PWD/prototypes/engine-comparison"
results="$PWD/out/scratch/aster/engine-comparison-local"
mkdir -p "$results"
python3 "$fixture/prepare.py" "$fixture/unity/Assets/Resources/city.bytes" "$fixture/godot/city.bytes"
bun run guard godot --headless --editor --path "$fixture/godot" --import
bun run guard godot --headless --path "$fixture/godot" --export-release macOS "$results/GodotCity.app"
export CITY_BUILD="$results/UnityCity.app"
bun run guard "/Applications/Unity/Hub/Editor/6000.6.2f1/Unity.app/Contents/MacOS/Unity" -batchmode -nographics -projectPath "$fixture/unity" -executeMethod BenchBuild.Build -quit -logFile "$results/unity-build.log"
bun run guard python3 "$fixture/run.py" "$results/UnityCity.app" "$results/GodotCity.app" "$results/timing"
bun run guard python3 "$fixture/run.py" "$results/UnityCity.app" "$results/GodotCity.app" "$results/memory" --footprints
```

Each player requests 60 fps with VSync off at 1280 × 720. Each run discards 60 warm-up frames and records the next 300 update intervals from a monotonic clock. Three passes rotate case and engine order. Separate runs take the two verification images. Game update time covers camera positioning, changing block nodes, contact updates and crowd transforms. Its scope includes the Unity crowd draw submission and the Godot instance buffer upload. The wall-clock interval also includes the rest of the engine and native presentation scheduling. The memory pass records macOS peak process footprint in bytes in two fresh launches per case.

For edit timing, copy the small fixture into a scratch directory and warm the imports of both projects. Run `python3 iteration.py SCRATCH --unity /absolute/path/to/Unity --godot /absolute/path/to/godot`. Each timed run changes one script comment, starts the headless editor or game process and stops at the first gameplay update. The test restores the source after each launch. This measures changed-script launch into play. A designer working in an already-open editor will see different times.

## Scope

This is a test of a city with a detailed local area and a larger persistent population. Citizens share a mesh and a lightweight in-memory relationship calculation. Geometry is prelit and resident in memory. Production skinning, shadows, materials, collision, traffic, full NPC schedules, SurrealDB save/load and loading new art from disk need their own measurements. The project already has a separate C# simulation library targeting .NET Standard 2.1. Integrating it into a Godot .NET player and exercising a real campaign save would test the cost of a port. [Simulation project](../../sim/Suborned.Sim/Suborned.Sim.csproj)
