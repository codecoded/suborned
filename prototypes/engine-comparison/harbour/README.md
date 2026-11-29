# Harbour's production NPC simulation

Both native players run the copy of `Suborned.Sim.dll` shipped with the Unity game. The staging tool checks the DLL and district inputs against the shipped manifest. The shared C# trial times `Game.Step()` at the game's 10 Hz simulation rate. The players run headless and omit rendering.

| 95th-percentile cost per tick | Quiet district | Indirect street closure | Handover witness response |
| --- | ---: | ---: | ---: |
| M4 Air · Unity Mono | 3.740 ms | 1.819 ms | 0.124 ms |
| M4 Air · Godot .NET | 0.887 ms | 0.656 ms | 0.038 ms |
| M5 Max Studio · Unity Mono | 0.738 ms | 0.731 ms | 0.102 ms |
| M5 Max Studio · Godot .NET | 1.140 ms | 0.402 ms | 0.034 ms |

Each row is one ARM64 release run. The quiet district advances 1,200 ticks with 739 resident records, 139 street vehicles, 13 trams and 67 robots. In the 3,405-tick favour run, Claudine asks Olivier, Olivier asks Kelly, and Kelly holds Market Street for 75 simulated seconds. She credits Olivier. The trial saves between the handoffs, resumes and checks the final state. The separate Handover witness incident lands two reports, recognises one face and dispatches six units. All four runs match the same three final hashes, including the shipped N48 fixture.

On the Air a fresh Godot process took 419 ms to parse the input bundle and a further 364 ms to open Harbour. Reconstructing the mid-handoff save took 239 ms. These operations belong at a load boundary. The results include those costs, maximum tick times and the actual device runs. [Raw results](results.json)

## Reproduce

Stage in a disposable folder from the repository root with .NET 10 installed. Use Unity's pinned editor version and Godot 4.7.2 .NET with its matching export templates.

```sh
work="$(mktemp -d)"
python3 prototypes/engine-comparison/harbour/prepare.py "$work" --packages "$GODOT_NUPKGS" --mac-template "$GODOT_MAC_TEMPLATE"
HARBOUR_BUILD="$work/Unity.app" bun run guard "$UNITY_EDITOR" -batchmode -nographics -quit -projectPath "$work/unity" -executeMethod HarbourBuild.Build -logFile "$work/unity.log"
dotnet build "$work/godot/HarbourLogic.csproj"
bun run guard "$GODOT_MONO" --headless --path "$work/godot" --editor --import
bun run guard "$GODOT_MONO" --headless --path "$work/godot" --export-release macOS "$work/Godot.app"
codesign --force --deep --sign - "$work/Godot.app"
bun run guard "$work/Godot.app/Contents/MacOS/HarbourLogic" --headless -- -npcData "$work/data" -npcOutput "$work/godot.json"
bun run guard "$work/Unity.app/Contents/MacOS/Harbour Logic" -batchmode -nographics -npcData "$work/data" -npcOutput "$work/unity.json"
```

The Godot mission uses an offline extract of this graph and its own playable mission logic. [Play the Records Office](../../airmail/HANDOVER.md)
