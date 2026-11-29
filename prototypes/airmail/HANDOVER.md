# The Handover

[Play The Handover in your browser](https://records-office.suborned-controls.pages.dev/).

Bring Councillor Uros Popovic and his original file to the cell's car. The public entrance, café arcade and rear dispatch bay form a walkable loop. When the office chimes, Popovic takes his file round to dispatch. You can still arrange the handover and leave with him.

Click the paving to move. Click someone to approach and talk. The wheel zooms, right-drag or the arrows pan, Q and E turn, and F resumes following. Keys 1–4 select an agent and 0 selects the cell. J opens the portrait journal. It records who has met you, what was passed on, and what happened to the paper trail. The game saves locally. The journal's **Play again** starts a fresh shift after confirmation.

| First contact | What happens in the street | What the cell leaves behind |
| --- | --- | --- |
| Inez at the café | Cover a $1 till shortage or return the lunch tray. Inez calls Arthur, the guard she trusts. He opens the reading room. Walk in and meet Popovic at the counter. | Arthur credits Inez. |
| Kjersti at dispatch | Kjersti signs a blue docket. Her workmate Cyril carries it to the driver, who calls Popovic to the loading bay. | The driver remembers Cyril. |
| Aleksander at the car service | Pay $2 to arrange the side pickup yourself. | The driver knows your face and files a signed carbon. Dispatch can correct the entry later. |

The 38 m twin towers, public entrance, café, atomic fountain and street vehicles come from the original Harbour models. The reading room sits on the entrance’s 0.75 m landing. Behind it, a service walk connects dispatch to the motor court. The tram avenue continues past the block on both sides. Zooming out shows the crowns and elevated train, and zooming in brings the camera back to the cell.

The four cell members, six story characters and 40 walking extras share the forecourt with traffic and the postal robot. The architecture uses a shared finish atlas and mesh LODs. The café has separate glass so its furnishings remain visible. Repeating pedestrians use eight instanced batches. Street paving and wear are baked into one surface, and the camera hides a building when it obscures the selected agents.

This standalone mission reads an offline extract from Harbour's SurrealDB relationship and schedule data. Its Godot code handles dialogue, movement, attribution, gates and the escort. The full Harbour C# simulation runs in a separate native comparison. [Production simulation benchmark](../engine-comparison/harbour/README.md)

## Run from the repository root

```sh
bun run guard godot --headless --single-threaded-scene --path prototypes/airmail/game --editor --import
bun run guard godot --rendering-method gl_compatibility --path prototypes/airmail/game res://records/office.tscn
bun run guard godot --headless --path prototypes/airmail/game res://records/office.tscn -- --office-test
```

To export with Godot 4.7.2, stage the release project outside the source tree and install the matching templates. A custom single-thread Web template can be passed to the staging script with `--web-template`.

```sh
work="$(mktemp -d)"
python3 prototypes/airmail/author/office_stage.py "$work/game"
bun run guard godot --headless --single-threaded-scene --path "$work/game" --editor --import
bun run guard godot --headless --path "$work/game" --export-release macOS "$work/The Handover.app"
mkdir "$work/web"
bun run guard godot --headless --path "$work/game" --export-release Web "$work/web/index.html"
python3 prototypes/airmail/author/office_web.py "$work/web" "$work/publish"
```

The mission test also restores positions saved against the earlier office footprint. It plays all three routes, crosses the shift change, restores an in-flight handoff, escorts the councillor and completes post-handover favours. The browser test serves the release over loopback, opens the journal and measures frames in which WebGL actually issued a draw. [Measured scene and browser results](handover-results.json)

The original FBX files are in `unity/Assets/Suborned/Kit/Models`. To regenerate the civic mesh and shared material sheets, use the archived `the-suborned-store/testbed-art` directory as the art source.

```sh
art="$HOME/Projects/the-suborned-store/testbed-art"
python3 prototypes/airmail/author/office_finishes.py "$art"
bun run guard blender -b --python-exit-code 1 -P prototypes/airmail/author/office_landmarks.py -- "$art" unity/Assets/Suborned/Kit/Models prototypes/airmail/game/records/civic_landmarks.glb
```
