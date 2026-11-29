# Parcel Court camera study

[Open the playable study](https://parcel-court-camera.suborned-controls.pages.dev/). It runs in a WebGL 2 browser. The study uses the four operative models, Meridian architecture, trams and animated resident library from the native Parcel Court prototype.

The camera starts over the post counter. Compare the three presets, adjust the elevation, heading and distance, or open **Lens & street life** to change perspective, population and motion. **Stage cell at** places the four agents at a repeatable location. **Lock angle** keeps the framing controls fixed while you pan and issue orders. **Save view** stores one view in this browser. **Copy view link** includes the lens, position, location and crowd setting.

Click pavement or an elevated walk to move. Drag to pan and right-drag or Option-drag to orbit. Scroll to zoom. The portraits and keys 1–4 select individuals, Shift adds a member, and 0 selects everyone. F centres the selected agents. At the three lift landings a route can change floors. The untimed message at the flower market lets you watch a resident carry an order while the cell splits up.

The frame counter reports wall-clock animation intervals over the latest 300 foreground frames. The sight count tests the centre of each operative against the building footprints and upper walks. It is a browser greybox with its own layout and rendering workload.

## Build

From this folder, with Bun, Python 3 and Pillow installed:

```sh
bun install --frozen-lockfile
bun test
bun run build
```

The build writes a self-contained `Parcel Court Camera.html` and a hosted version under `out/build/review/Parcel Court/Camera playground/`. The standalone file opens from disk. [Download the offline copy](https://parcel-court-camera.suborned-controls.pages.dev/offline.zip). To prepare a CDN build with origin-relative assets, supply an output directory followed by `--cdn` and publish its `web/` subdirectory. The Cloudflare Pages preview branch is `parcel-court-camera` in the `suborned-controls` project.
