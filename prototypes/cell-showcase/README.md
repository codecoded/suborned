# Cell movement

An interactive Godot Web showcase of the four playable Handover operatives. The builder reads their shipping GLBs and refuses to export if a take is missing from the move library. Each operative has 23 clips. The original walk captures appear under **Original takes**. **Walk** plays the current game animation.

Choose **Compare all** to see the same action at each operative’s natural cadence. **Match cycle phase** lines up equivalent poses. Selecting a role action in comparison shows each operative’s own action. Use the camera buttons or drag to orbit. The frame buttons advance by 1/30 second. **Copy pose link** or **Note this frame** preserves the camera, operative, move and playback position. Review notes are stored locally and can be downloaded. **Play all moves** tours the entire library.

Choose **Ascend stairs** or **Descend stairs** and the side camera to see heel and toe contact. The review flight has the same tread depth and rise as the Civic Records entrance and uses the game’s foot placement. Each operative covers one tread per footfall at their own cadence.

Scout uses the mission receiver, and Tech works at the open Records cabinet using the real hand-contact modifier. Scout’s separate traversal prototype can be opened from its private, self-contained **Scout movement lab.html** on the Air. The file is read on the device.

## Build and check

From the repository root, use Python with Pillow, Godot matching Handover, and its single-threaded Web release template. The optional template flag overrides the installed export template.

```sh
q="$PWD/out/scratch/aster/cell-showcase"
bun run guard python3 prototypes/cell-showcase/build.py "$q/site" --web-template "$PWD/out/scratch/aster/npc-sim-bench/web_nothreads_release.zip"
PLAYWRIGHT_CORE="$HOME/.codex/skills/anima/node_modules/playwright-core" \
CHROMIUM="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  bun run guard node prototypes/cell-showcase/review.cjs "$q/site" "$q/proof"
```

The export checks playback and seeking on every imported operative and take. The browser check also accepts a hosted URL in place of the site directory. Set `SCOUT_STUDY_HTML` to an existing private study to exercise the optional file picker.
