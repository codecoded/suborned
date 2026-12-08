# Cell movement

An interactive Godot Web showcase of the four playable Handover operatives. Each has 23 shipping clips and 14 showcase studies. The builder fits the studies to staged copies of the game rigs and checks the full catalogue before export. **Walk** plays the current game animation.

**Walk and fire** and **Run and fire** layer each operative’s recoil onto their moving legs. Choose **Getaway car**, **Chair**, **Cover** or **Low cover** and press **Play sequence** to follow a complete transition. The open-cabin getaway sedan exposes the driver’s hands and feet. The chair comes from the Harbour café terrace. Toggle **Show fixture** to inspect the pose from behind the prop.

Choose **Compare all** to see the same action at each operative’s natural cadence. **Match cycle phase** lines up equivalent poses. Selecting a role action in comparison shows each operative’s own action. Use the camera buttons or drag to orbit. The frame buttons advance by 1/30 second. **Copy pose link** or **Note this frame** preserves the camera, operative, move and playback position. Review notes are stored locally and can be downloaded. **Play all moves** tours the entire library.

Choose **Ascend stairs** or **Descend stairs** and the side camera to see heel and toe contact. The review flight has the same tread depth and rise as the Civic Records entrance and uses the game’s foot placement. Each operative covers one tread per footfall at their own cadence.

Scout uses the mission receiver, and Tech works at the open Records cabinet using the real hand-contact modifier. Scout’s separate traversal prototype can be opened from its private, self-contained **Scout movement lab.html** on the Air. The file is read on the device.

## The blue docket

The Fixer asks Kjersti for a pickup. Kjersti signs the docket and gives it to Cyril, who carries it to Lukac. The driver reads it and calls Records. This standalone Handover study shortens the walk between Dispatch and the motor pool so the whole exchange fits in one uninterrupted squad shot. It uses the mission’s starting camera angle, distance and lens. Cyril wears a dispatch satchel and Lukac wears a blue motor-pool jacket so their shared worker model reads as two people.

Use **Follow the docket** for the performers’ upper bodies or **Hands** for the pen, paper and receiver. Switching cameras preserves the current pose. The chapter buttons and frame controls let you inspect either side of a handoff. The phone film plays the squad and following shots in sequence. The hands film follows the whole exchange in one close-up. [Interactive study](https://cell-showcase.suborned-controls.pages.dev/docket.html) · [Phone film](https://cell-showcase.suborned-controls.pages.dev/docket-film.html) · [Hands film](https://cell-showcase.suborned-controls.pages.dev/docket-hands.html)

Kjersti braces the docket while she signs. The three handlers grip separate edges with thumb and forefinger. Lukac steadies the sheet with his free hand, shifts his weight and takes two steps to the phone. The close camera pulls back for the turn so both boots stay in frame. [Continuous close view](https://cell-showcase.suborned-controls.pages.dev/blue-docket-handoffs.mp4)

## Build and check

From the repository root, use Blender, Python with Pillow, NumPy and SciPy, Godot matching Handover, and its single-threaded Web release template. The builder reads the original FBXs from `~/Projects/Tools/Anim/mixamo_library`. Set `--motion-library` to use another location. Source take names and hashes are recorded in `motion/extract.py`. The browser download contains the fitted game rigs. The optional template flag overrides the installed export template.

```sh
q="$PWD/out/scratch/aster/cell-showcase"
bun run guard python3 prototypes/cell-showcase/build.py "$q/site" --web-template "$PWD/out/scratch/aster/npc-sim-bench/web_nothreads_release.zip"
PLAYWRIGHT_CORE="$HOME/.codex/skills/anima/node_modules/playwright-core" \
CHROMIUM="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  bun run guard node prototypes/cell-showcase/review.cjs "$q/site" "$q/proof"
```

The export checks playback and seeking on every imported operative and take. The browser check also accepts a hosted URL in place of the site directory. Set `SCOUT_STUDY_HTML` to an existing private study to exercise the optional file picker.

Pass `--film /path/to/cell-actions.mp4` to include the phone player. It uses native video controls and loads the MP4 independently of Godot.

The builder fits each closed hand to its prop for the entire time it is held. It bakes the elbow and palm paths together and distributes the turning motion along the forearm. The playback check measures wrist bend, twist, abrupt changes and movement of each closed grip at 60 Hz. At 30 Hz the builder tests the deformed hands and sleeves against the wearer, the finger pads against the props, and Lukac’s planted heel and toe through the turn. Counter placement and backward seeking are checked in Godot. Use the same browser environment as above to check the web controls or record a film.

```sh
node prototypes/cell-showcase/docket-review.cjs "$q/site" "$q/docket-proof"
node prototypes/cell-showcase/docket-review.cjs "$q/site" "$q/docket-film" --film
node prototypes/cell-showcase/docket-review.cjs "$q/site" "$q/docket-film" --hands
```

Pass `--docket-film "$q/docket-film/blue-docket.mp4"` and `--hands-film "$q/docket-film/blue-docket-hands.mp4"` on the next build to publish the native phone players.
