# The Handover

[Play The Handover in your browser](https://records-office.suborned-controls.pages.dev/).

Bring Councillor Uros Popovic and his original file to the cell's car. The public entrance, café arcade and rear dispatch bay form a walkable loop. When the office chimes, Popovic takes his file round to dispatch. You can still arrange the handover and leave with him.

Click the paving to move. Click someone to approach and talk. The wheel zooms, right-drag or the arrows pan, Q and E turn, and F resumes following. Keys 1–4 select an agent and 0 selects the cell. J opens the portrait journal. It records who has met you, what was passed on, and what happened to the paper trail. The game saves locally. The journal's **Play again** starts a fresh shift after confirmation.

| First contact | What happens in the street | What the cell leaves behind |
| --- | --- | --- |
| Inez at the café | Cover a $1 till shortage or return the lunch tray. Inez calls Arthur, the guard she trusts. He opens the reading room. Walk in and meet Popovic at the counter. | Arthur credits Inez. |
| Kjersti at dispatch | Kjersti signs a blue docket. Her workmate Cyril carries it to the driver, who calls Popovic to the loading bay. | The driver remembers Cyril. |
| Aleksander at the car service | Pay $2 to arrange the side pickup yourself. | The driver knows your face and files a signed carbon. Dispatch can correct the entry later. |

The four cell members, six story characters, 40 walking extras, traffic and the articulated postal robot share the block. Paving wear, the drain line, the pneumatic cover and the queue markings share one ground surface. The skyline is grouped, repeated pedestrians animate in eight instanced batches, and the camera can hide a whole building that obscures the cell.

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

The mission test plays all three routes, crosses the shift change, restores an in-flight handoff, escorts the councillor and completes post-handover favours. The browser test serves the release over loopback, opens the journal and measures frames in which WebGL actually issued a draw. [Measured scene and browser results](handover-results.json)
