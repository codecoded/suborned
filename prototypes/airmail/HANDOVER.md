# The Handover

[Play The Handover in your browser](https://records-office.suborned-controls.pages.dev/) · [Watch the same walk in both builds](https://records-office.suborned-controls.pages.dev/daylight.html#compare) · [Download for Apple silicon](https://records-office.suborned-controls.pages.dev/mac.html)

Bring Councillor Uros Popovic and his original file to the cell's car. The corner café opens onto Fountain Square. Walk around the fountain, cross Orbit Walk at the signal studs and take the public steps or the service entrance to Records. The café and Records doors are 75 metres apart. When the office chimes, Popovic takes his file round to dispatch. You can still arrange the handover and leave with him.

Click a doorway to walk inside. Click it again from indoors to leave, or click a reachable patch of pavement. Click a resident to walk over and speak to them. The wheel zooms. Right-drag orbits, the arrow keys pan, Q and E turn, and F resumes following. Keys 1–4 select an agent and 0 selects the cell. J opens the portrait journal. It records who has met you, what was passed on, and what happened to the paper trail. The game saves locally. The journal's **Play again** starts a fresh shift after confirmation.

| First contact | What happens in the street | What the cell leaves behind |
| --- | --- | --- |
| Inez at the café | Cover a $1 till shortage or return the lunch tray. Inez calls Arthur, the guard she trusts. He opens the reading room. Walk in and meet Popovic at the counter. | Arthur credits Inez. |
| Kjersti at dispatch | Kjersti signs a blue docket. Her workmate Cyril carries it to the driver, who calls Popovic to the loading bay. | The driver remembers Cyril. |
| Aleksander at the car service | Pay $2 to arrange the side pickup yourself. | The driver knows your face and files a signed carbon. Dispatch can correct the entry later. |

The café, dispatch sorting office and Records reception are open throughout the shift. The café retains its original counter and booths. Dispatch has a parcel counter, sorting shelves and a docket register. Arthur releases the brass wicket between the public reception and the reading room when Inez vouches for you. A saved game remembers where each operative is standing, including indoors.

Exchange Gallery crosses Orbit Walk at 9.43 metres. Four working lifts link the street with the gallery and Quay Concourse at 24 metres. Click the paving on either deck to route an operative or the whole cell there. A lift sign calls the next landing. Clock Hall serves all three levels and the Quay lift returns to Meridian Tickets and the tram. The camera follows the ride, and a saved game can resume between floors. Beneath the gallery, the shops, public counters and covered walk divide the square into short passages.

The two original Records towers rise 38 metres above the office. Beyond the apartments, Crown Terminal, the Sphere, the paired avenue towers, Crown Avenue arch, Skyport and the docked liner occupy their positions on Unity’s Harbour plan. The distant train runs above its district right of way. At street level, the Fountain Quay shuttle stops beside a glazed shelter on Rocket Lane. Its articulated sections carry separate enclosed Atomic Age traction fairings. Eleven motor vehicles travel two circuits and yield at the crossings. [Gallery loop film](https://records-office.suborned-controls.pages.dev/gallery-loop.mp4) · [Harbour road and traffic kit](https://records-office.suborned-controls.pages.dev/harbour-road-kit.zip)

A postal runner, hospitality clerk, freight porter and patrol robot work the district alongside six story residents and forty street pedestrians, with another eight commuters on the upper walks. The Tech can hold or restore any of the three camera circuits. The Records cabinet can also call the patrol to the dispatch siding. An operator who sees Popovic during the escort adds an entry to the journal. The cars and tram use Rocket Lane.

The district uses original Unity mesh LODs, instanced street fronts, shared finishes and baked ground detailing. The selected operative brings the camera closer indoors. The building’s roof clears at the café entrance and the office shell clears on entry to Records. [Street plan and interior views](https://records-office.suborned-controls.pages.dev/views.html) · [Recorded Handover](https://records-office.suborned-controls.pages.dev/handover.mp4)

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

The transit test takes all four agents upstairs, saves during a lift ride, transfers between decks, changes an order on the descent and walks beneath the gallery. The mission test walks through all three doors from the street and back, saves inside each room, moves the whole squad into dispatch and verifies the cameras and patrol controls. It also restores positions saved against the two earlier office layouts. It plays all three routes, crosses the shift change, restores an in-flight handoff, escorts the councillor and completes post-handover favours. The browser test serves the release over loopback, opens the journal and measures frames in which WebGL actually issued a draw. [Measured scene and browser results](handover-results.json)

The original FBX files are in `unity/Assets/Suborned/Kit/Models`. To regenerate the civic mesh and shared material sheets, use the archived `the-suborned-store/testbed-art` directory as the art source.

```sh
art="$HOME/Projects/the-suborned-store/testbed-art"
python3 prototypes/airmail/author/office_finishes.py "$art"
bun run guard blender -b --python-exit-code 1 -P prototypes/airmail/author/office_landmarks.py -- "$art" unity/Assets/Suborned/Kit/Models prototypes/airmail/game/records/civic_landmarks.glb
```

The terrace finish follows the original paving plan. The garden border reuses the civic shrubs and flowers as a single 236-triangle instance. The planetarium occupies the original Harbour plot. Rebuild these assets from the repository root.

```sh
python3 prototypes/airmail/author/office_floor.py
python3 prototypes/airmail/author/roadkit/planetarium.py
bun run guard blender -b --python-exit-code 1 -P prototypes/airmail/author/office_border.py
```

To film a staged build, run the same 30-second move order and camera track used for the comparison. The review mode starts a fresh shift and bypasses the player's save.

```sh
bun run guard godot --path "$work/game" --fixed-fps 30 --audio-driver Dummy --write-movie "$work/street.avi" --script "$PWD/prototypes/airmail/author/office_street_film.gd" -- --office-review
```
