# The Scout’s Field Glass

An interactive HUD concept set above the Harbour café and Atlas Daily. It uses four photographs of the playable Godot district. Each operative keeps their own lookout while the player switches between them.

## What the Scout can learn

Watching records a public routine. Listening from the Exchange balcony can identify a connection. At the pavement tables the Scout can hear a personal request and put a face to a name. The cell journal keeps the observer, place and source of each discovery. A named contact can be passed to the Fixer. Both encounters can be revisited at any time.

The build reads the operative Watch ranges and the five-metre close Listen range from the [rulebook](../../contracts/rules/rulebook.json). In Unity, any operative can Watch within reach and sight. The Scout can Listen immediately, follow the subject or listen from a seat. The existing [order logic](../../sim/Suborned.Sim/GameOrders.cs) and [listening behaviour](../../sim/Suborned.Sim/GameListenFollow.cs) implement those rules.

Area listening from above is the proposed mechanic. The study uses a 27 m three-dimensional hearing radius at open balconies, with authored obstructions for the roof and deck lip. It uses the Harbour plan’s real elevations and the Handover cast. Dialogue and responses are staged examples. The prototype saves its journal in its own browser storage.

## Build and test

From the repository root, run the following commands. The build needs Bun, Python and Pillow.

```sh
python3 prototypes/scout-overlook/build.py out/scratch/aster/scout-overlook/site
bun test prototypes/scout-overlook/study.test.ts
```

Pass `--paintover path/to/concept.png` to include the optional art page in the journal. The built site opens from disk. Use muted headless Chromium for automated screenshots.
