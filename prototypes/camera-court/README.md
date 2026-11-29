# Parcel Court camera study

[Open the playable study](https://parcel-court-camera.suborned-controls.pages.dev/). It runs in a WebGL 2 browser. The study uses the four operative models, Meridian architecture, trams and animated resident library from the native Parcel Court prototype.

The camera starts over the post counter at a 22.05° downward tilt, 14.5 m from the cell. **Hold tilt** keeps that slope while you turn, pan and zoom from 8 to 64 m. Switch it off to change elevation by dragging vertically during a turn. The presets and elevation dial can set a new tilt at any time. **Stage cell at** puts the agents at a repeatable location. **Save view** stores one view in this browser. **Copy view link** includes the lens, heading, position, location and crowd setting. Previously shared locked views now hold the tilt.

The camera starts following the **Whole cell**. Choose **Active agent** to follow the last operative you selected, or double-click their portrait. Press **C** to cycle free pan, whole cell and active agent. Drag or use the arrow keys to return to free pan. Right-drag or Option-drag to turn, Q/E to turn a quarter, and scroll or pinch to zoom while following. **Home** or **Centre view** centres the current subject, or the selected operatives in free pan. Saved views and shared links remember the follow mode. Earlier links open at their saved position in free pan.

Click pavement or an elevated walk to move. The portraits and keys 1–4 select individuals, Shift adds or removes a member, and 0 selects everyone. At the three lift landings a route can change floors. The untimed message at the flower market lets you watch a resident carry an order while the cell splits up.

Two violet-ringed rivals stand near each staging point. Hold the secondary mouse button on a rival for 0.4 s and release to issue a lasting fire order. On a Mac trackpad, Control-hold also works. On a touchscreen, hold and release with one finger. Keep the pointer still to charge. A drag rotates or pans as usual. During a fight, a quick secondary click on another rival changes focus. **F** or **Draw** draws or holsters the selection. **X** cancels its fire order. Left click still selects or moves. **Restage encounter** under **Lens & street life** lets you replay from the same camera.

The order uses the operative's original draw, aim and fire animation tracks, hand prop and shot audio. The build reads the weapon cadence, reach, damage and base accuracy from the game rulebook. A mixed group fires with its drawn members. An entirely holstered selection draws together. Rivals answer fire, nearby passers-by react and each operative's health persists for the encounter. You can aim at a resident deliberately. The camera study uses its own two-rival encounter and local Alert and Trail counters.

When a building blocks an on-screen operative, its roof, walls and attached signs leave the view together. The building returns a moment after the last operative clears it. An elevated walk opens one span at a time, keeping the landing beneath anyone standing on it. You can select the cell and click the exposed street at your chosen angle. Buildings continue to occupy their ground on the route map.

The frame counter reports wall-clock animation intervals over the latest 300 foreground frames. The sight count tests the operatives against the architecture currently drawn.

## Build

From this folder, with Bun, Python 3 and Pillow installed:

```sh
bun install --frozen-lockfile
bun test
bun run build
```

The build writes a self-contained `Parcel Court Camera.html` and a hosted version under `out/build/review/Parcel Court/Camera playground/`. The standalone file opens from disk. [Download the offline copy](https://parcel-court-camera.suborned-controls.pages.dev/offline.zip). To prepare a CDN build with origin-relative assets, supply an output directory followed by `--cdn` and publish its `web/` subdirectory. The Cloudflare Pages preview branch is `parcel-court-camera` in the `suborned-controls` project.
