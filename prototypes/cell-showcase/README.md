# Cell movement

An interactive Godot Web showcase of the four playable Handover operatives. Each has 23 shipping clips and 14 showcase studies. The builder fits the studies to staged copies of the game rigs and checks the full catalogue before export. **Walk** plays the current game animation.

**Walk and fire** and **Run and fire** layer each operative’s recoil onto their moving legs. Choose **Getaway car**, **Chair**, **Cover** or **Low cover** and press **Play sequence** to follow a complete transition. The open-cabin getaway sedan exposes the driver’s hands and feet. The chair comes from the Harbour café terrace. Toggle **Show fixture** to inspect the pose from behind the prop.

Choose **Compare all** to see the same action at each operative’s natural cadence. **Match cycle phase** lines up equivalent poses. Selecting a role action in comparison shows each operative’s own action. Use the camera buttons or drag to orbit. The frame buttons advance by 1/30 second. **Copy pose link** or **Note this frame** preserves the camera, operative, move and playback position. Review notes are stored locally and can be downloaded. **Play all moves** tours the entire library.

Choose **Ascend stairs** or **Descend stairs** and the side camera to see heel and toe contact. The review flight has the same tread depth and rise as the Civic Records entrance and uses the game’s foot placement. Each operative covers one tread per footfall at their own cadence.

Scout uses the mission receiver, and Tech works at the open Records cabinet using the real hand-contact modifier. Scout’s separate traversal prototype can be opened from its private, self-contained **Scout movement lab.html** on the Air. The file is read on the device.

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
