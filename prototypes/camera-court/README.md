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

## Civic Records architecture study

Three station districts open directly in the browser. At Boulevard, pass between the transmitter fins to the tuning desk or take either stair to the studio gallery. At Sunset Promenade, the path winds around two bathing pools and through a glazed changing rotunda. At Western Park, walk beneath the docked atomic rocket ferry, take the lift or boarding stair to the gallery, and cross the bridge into its passenger saloon. The ticket clerk can have the steward switch the reading lamps on or off. On the old beacon, a bronze relief commemorates the original Zephyr airship. The broadcast engineer and pool keeper also operate their local displays. [Radiogram House](https://civic-massing.suborned-controls.pages.dev/?start=radio) · [Sunset Lido](https://civic-massing.suborned-controls.pages.dev/?start=lido) · [Zephyr Hall](https://civic-massing.suborned-controls.pages.dev/?start=flight) · [Rocket port film for phones](https://civic-massing.suborned-controls.pages.dev/zephyr-ferry.html) · [District walkthrough](https://civic-massing.suborned-controls.pages.dev/three-districts.mp4)

Use **Look at a landmark** to survey the architecture while the cell continues its orders. Drag the pavement or use WASD and the arrow keys to pan. Hold Q/E or right-drag to orbit. Shift-scroll pans sideways. Two fingers pan, pinch and twist on a touchscreen. Press **F** to return to the cell and recover your previous lens.

[Walk the greybox](https://civic-massing.suborned-controls.pages.dev/) · [Watch the walk from Fountain Court to Rocket Market](https://civic-massing.suborned-controls.pages.dev/courts-and-terraces.mp4) · [Street and terrace concept](https://civic-massing.suborned-controls.pages.dev/rocket-terraces-concept.jpg)

Across Apron Road, **Orbit Gardens** fits inside the skytrain’s eastern bend. The Lyric Cinema opens onto the street under a coral butterfly canopy. At the Pneumatic Post you can watch a capsule pass over the public counter, then take the glass lift to the sorting gallery. Both ends of the Palm House open onto the gardens. A footbridge runs through its glass vault above the palms. Two street crossings, two stairs and the bridge back to Records connect the three places. [Enter Orbit Gardens](https://civic-massing.suborned-controls.pages.dev/?start=gardens) · [Watch the walk](https://civic-massing.suborned-controls.pages.dev/orbit-walk.mp4) · [Street plan](https://civic-massing.suborned-controls.pages.dev/orbit-plan.jpg) · [Architectural concept](https://civic-massing.suborned-controls.pages.dev/orbit-concept.jpg)

At the Lyric ticket window, choose **Ask the usher to dress the foyer**. The usher takes a slip to the Post, and the gardener brings flowers to the cinema. You can follow either resident or carry on exploring.

**City skyrail.** Four trains serve six stations on three lines. The Sphere Line heads north from Clock Hall to Boulevard and Crown Circus. The Sunset Line leaves Rocket Market for Sunset Promenade, Western Park and Crown Circus. Cross the island at Crown to change between the two, or use the transfer stairs at Clock Hall and Rocket Market to reach the Civic circuit. Each outer station has a working street lift. Open **Rail map** for the whole network. Choose a destination on the platform and board with the squad or a selected agent. **Wait for next train** advances the city until boarding begins. [Start at Crown Circus](https://civic-massing.suborned-controls.pages.dev/?start=network) · [Ride and change lines](https://civic-massing.suborned-controls.pages.dev/network-ride.mp4) · [Network map](https://civic-massing.suborned-controls.pages.dev/rail-network.jpg)

Two articulated, three-car skytrains run a 453 m circuit between Rocket Market and Clock Hall. Start on the Rocket Market platform and choose **Ride to Clock Hall** to board with the selected agents. Commuters use the end cars. Open **Plan** at concourse level to watch both trains around the 40 m bends. [Board at Rocket Market](https://civic-massing.suborned-controls.pages.dev/?start=skytrain) · [Ride and walk through the district](https://civic-massing.suborned-controls.pages.dev/skytrain-walk.mp4) · [Skytrain concept](https://civic-massing.suborned-controls.pages.dev/skytrain-concept.jpg)

There are two ways to walk between the platforms at 24 m. The Starline skywalk passes the café overlook. The eastern route passes Records and the Quay. Below them, the 9.43 m gallery crosses Rocket Lane on the Market footbridge and loops over the street tram stop. Seven glass lifts open onto side landings. At Rocket Market, stairs connect the street and gallery, and the glass lift serves all three levels. [Circuit and concourse plan](https://civic-massing.suborned-controls.pages.dev/skytrain-plan.jpg)

The local towers are 98–168 m high, including the 118 m Records Office. The 405 m Tide Exchange and 464 m Central Registry share a sightline from the starting pavement. Their storeys repeat a single facade texture at real scale. Walk to **Quay overlook** to see the city above the tram stop. [Skyline concept](https://civic-massing.suborned-controls.pages.dev/skyline-concept.jpg) · [Walk to the overlook](https://civic-massing.suborned-controls.pages.dev/skyline-walk.mp4)

The café takes its L-shaped counter wing and recessed dining court from the October Handover testbed. The street floor fits the Grand Café's 22 × 11.3 m envelope. Two upper storeys step back over the long wing. Eight tables and 22 chairs line the pavement under the striped awning and parasols. The centre aisle leads from Fountain Court to the café door. [Café from the street](https://civic-massing.suborned-controls.pages.dev/street-cafe.jpg) · [Dining court plan](https://civic-massing.suborned-controls.pages.dev/dining-plan.jpg)

Six shallow steps lead to the Records Office entrance. Across Fountain Court, four steps lead up to the vaulted Exchange. Two crossings open onto 57 m of public frontage on the far side of Rocket Lane. Walk to **Rocket Market terrace** and take either stair to its sheltered counters. Cars and trams give way at the crossings. [Expanded street plan](https://civic-massing.suborned-controls.pages.dev/expanded-block-plan.jpg)

The press uses northlights, and Clock Hall has a street passage under the concourse. The seven local towers have individual sections and crowns. The district opens in warm ivory, seafoam enamel and blue-green glass. Toggle **Clay** to compare the same view as an unpainted model. [Street models](https://civic-massing.suborned-controls.pages.dev/street-models.png) · [Towers at one scale](https://civic-massing.suborned-controls.pages.dev/tower-models.png) · [Architectural concept](https://civic-massing.suborned-controls.pages.dev/building-forms-concept.jpg)

In **Walk to**, choose **Clock hall lift**. When the group reaches the doors, choose **Concourse**. Hold Q or E or right-drag to orbit during the ride. **Plan** opens a north-up, zoomable view. Choose a level and click to send the cell to that floor. The online build and the [single-file offline copy](https://civic-massing.suborned-controls.pages.dev/offline.zip) use the same simulation.

From `prototypes/camera-court`, run `bun install --frozen-lockfile`, then `bun massing/build.ts`. The default output is `out/build/review/Civic Records Massing` at the repo root. Run `bun test massing/*.test.js src/streets.test.js` to check the connected paths, alternate routes and lift transfers. The walkable floors live in `massing/plan.js` and the tower sites and heights in `massing/tower-sites.js`. The playable [Godot Handover](https://records-office.suborned-controls.pages.dev/) has its own build.
