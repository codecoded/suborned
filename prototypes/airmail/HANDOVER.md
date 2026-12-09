# The Handover

[Play The Handover in your browser](https://harbour-gardens.suborned-controls.pages.dev/) · [Watch the city flyby](https://records-office.suborned-controls.pages.dev/harbour-tour/) · [Review the Harbour floors](https://records-office.suborned-controls.pages.dev/floors/) · [Compare the floor finishes](https://records-office.suborned-controls.pages.dev/stone.html?view=arcade) · [Download for Apple silicon](https://harbour-gardens.suborned-controls.pages.dev/mac.html)

**Scout drone.** Press **V** with the Scout or cell selected. The upper-right receiver shows the drone’s live first-person view in amber phosphor. Steer with WASD, drag or use the arrow keys to look, and use Q/E for height. R pulses for a visible contact and files the sighting. The link reaches 32 metres from the Scout. Choose **Enlarge** (F) for a closer view. Select another agent to leave the drone hovering while you give orders, then click the picture to fly again. Moving the Scout recalls the drone. V recalls it manually. On touchscreens, drag the left and right halves of the receiver to fly and look. [Open the Scout receiver](https://harbour-gardens.suborned-controls.pages.dev/?drone=1)

The corner café opens onto Fountain Square. Across Orbit Walk, Councillor Uros Popovic has the original file at the Civic Records counter. Explore as long as you like. You can discover the Handover through people at the café, dispatch or the motor pool, or walk into reception yourself. The office chime marks the change of shift. Popovic moves when somebody sets a meeting in motion.

Click the opening objective to select the Scout. Pulse near the café or the official pickup to mark nearby voices. A clear sighting of the waitress, the Records guard or the driver opens a portrait in the journal. Their role and last sighting are enough to find them again. A conversation can give you their name.

Hold a person on the street and choose **Watch** or **Listen** when the selected operative is in position. The Scout can watch from 30 metres. A gallery gives her a view across the square, and stepping back behind its edge can break the sightline. Any operative within five metres of both speakers can listen. Switch to another operative while the conversation plays out. Each portrait shows its own order and the cell shares what anyone learns. A live camera with a clear view of the Scout can appear in her pulse report. Watching in public is safe. When a courier is carrying the file, the objective follows their progress. During a conversation, click a reply or press its number.

The selected operative’s portrait shows their current order. Lamps beside each face show health. Click a contact objective to send the operative. Click it again while they travel to follow them. When a citizen passes your request to someone else, their two portraits appear together on the ticket. The scope plots the cell and its lead on the Harbour survey. Click the scope to return the camera to the selection. Press **1–4** to select an operative or **0** for the whole cell. Hold **Space** to see nearby contacts and controls, or click **Scan** when directing the cell. With the Scout selected, the same control becomes **Pulse [R]**. WASD or the arrow keys pan, Q/E or a right drag orbits, and the wheel or a pinch zooms. **F** follows the selection. **J** opens the portrait journal, where you can read a contact's file, ask a favour or follow a request through the city. The game saves locally. **Log → Start a fresh shift** offers a restart.

In the journal, a **NEW** tag stays on each resident until you open their portrait. Use **1–4** inside the journal to jump to People, Leads, Requests or Log. Escape returns from a portrait to the index.

The sound follows the action. The café bell marks an arrival, the street drops behind a conversation, and the Records chime rings once when the shift changes. Passing cars, the patrol motor and shots are positioned around the camera’s focus. The relay clicks when the Tech throws its switch. The [audio importer](author/harbour_audio.py) rebuilds the 49 Unity recordings from their original WAVs and selects the 21 used in Harbour.

| First contact | What happens in the street | What the cell leaves behind |
| --- | --- | --- |
| Inez at the café | Inez confides in Milena about her Bureau debt and her relationship with Arthur. Help her for $1 or have the Fixer use their secret. A direct $2 payment is also possible. | Arthur knows who rang him. A friendly introduction stands when he returns. If Inez warns him, he closes the wicket on his return and Popovic goes back to his desk. |
| Kjersti at dispatch | Kjersti signs a blue docket. Her workmate Cyril carries it to the driver, who calls Popovic to the loading bay. | The driver remembers Cyril. |
| Aleksander at the car service | Listen to Lukac about his late wages. The Fixer can cover his garage bill for $1. Booking the pickup directly costs $2. | Lukac sees the operative. Paying the garage keeps the passenger name out of dispatch. Booking directly leaves a signed carbon. |
| Popovic at Records | While Arthur is physically away from his post or incapacitated, the Enforcer can take Popovic into custody. Any operative can escort him if he agrees to come. | Popovic can identify the Enforcer. If the Enforcer goes down, Popovic makes for Records with the original. |

Milena catches Inez looking across the square. Inez says Arthur’s name before Milena says who she means. Milena gives her friend a moment to talk. What the player does with that confidence changes the call Arthur receives. At the motor pool, Lukac has his own reason to bargain and a booking book that can give the cell away. The cast bake checks the relationship records. The journal keeps track of who heard each conversation, whom the cell met and who could identify an operative afterward. [Unity Handover conversations](../../contracts/missions/handover/text.json) · [Harbour cast bake](author/office_cast.py)

One candidate for a later city story is already in the people data. Madeleine Rask is Milena’s relative and needs a concourse pass. Imagine Inez bringing the Fixer to Milena after the Handover. Milena puts the application on the table, keeps her hand over Madeleine’s name and asks, “What did Inez promise you for this?” Whether she lifts her hand could turn on what Inez actually told her about the cell. That meeting is a design proposal. The family tie and the missing pass are in the existing cast. [Handover people](../../sim/data/handover.people.json)

The café, dispatch sorting office and Records reception are open throughout the shift. The café retains its original counter and booths. Dispatch has a parcel counter, sorting shelves and a docket register. When Arthur crosses the square to see Inez, his post at the reading-room wicket is unattended. He never hears the cell’s request to take Popovic. A saved game remembers where each operative is standing, including indoors.

The original curved café glazing looks onto the playable counter and booths. The terrace uses the same limestone as the street. A flush, continuous walnut inlay carries recessed opal lights across the entrance. The 22 chairs, eight tables and four parasols use 6,456 triangles at their closest level and share three instanced batches. [See the terrace in Godot](https://records-office.suborned-controls.pages.dev/terrace/) · [Smoked Walnut Veneer by Poly Haven, CC0](https://polyhaven.com/a/smoked_walnut_veneer)

The street, gallery, concourse and city rail are at 0, 9.43, 24 and 36 metres. Ten glass lifts and the district stairs connect the walking surfaces. Click an upper walkway to send the selected agents there. Choose **City** to look at a landmark or book a train. The selected party walks to the platform, boards together and alights at the destination. Crown Circus connects the Sphere and Sunset lines.

The café gallery shares the tall Starline piers. At Zephyr Hall the middle roof rib spans between the two end portals, opening the crossing below. [Compare the walkways from above and at squad height](https://9bce1ccd.suborned-controls.pages.dev/walkways)

The glass lifts follow the Fountain Square painting. Brushed gold bands mark the landings, champagne uprights frame the car, and a polished silver globe crowns each shaft. The open doorway has a grooved metal sill. Pressed nickel uprights carry the surrounding handrails. [See the concept, compare the two finishes and ride the Exchange lift](https://f29397ee.suborned-controls.pages.dev/fittings)

Each public stair reserves a level approach at both ends. Its rise, run and width set the rail openings and how far to cut back an overhead deck. The cut ends on a riser and leaves at least 2.20 m from every tread to the structure above. The city geometry test checks the full walking width, and the route test walks each connection in both directions. [Compare the Quay, Palm House and Clock Hall junctions](https://records-office.suborned-controls.pages.dev/stairs/)

The architecture and pedestrian grids come from the Civic Records massing study. The L-shaped café opens onto its pavement tables. The Records tower rises 118 metres behind the raised entrance. Rocket Market, Orbit Gardens, Radiogram House, Sunset Lido and Zephyr Hall keep their authored positions and connections. The comparison gallery shows both engines from equal camera positions and orthographic plan extents. [Matched views](https://records-office.suborned-controls.pages.dev/layout.html#compare)

Twenty-two exterior lots around Broadcast Works, Sunset Lido and Zephyr Hall draw from six building types. Copper barrel vaults enclose the recording studios. Tuning discs crown the wireless exchange. The Lido has deep sun balconies and a glazed bathing rotunda. Rooflights face across the sorting works, and a high glass bridge joins the booking hall wings. Each building turns its entrance to the adjoining court. The occupied storeys, glazing, metalwork and ceramic trim share the existing opaque city batches. [Concept sheet](https://records-office.suborned-controls.pages.dev/harbour-tour/concept.jpg) · [Look across Broadcast Works](https://records-office.suborned-controls.pages.dev/?look=broadcast-works)

Six story residents share Civic Records with the street crowd, skywalk commuters, a postal runner, a hospitality clerk, a freight porter and a patrol robot. The outer districts use their own walking circuits. The Tech can hold or restore the three camera circuits and use the Records cabinet to send the patrol to the dispatch siding. Street traffic yields at the crossings.

Harbour ships the cast, relationships and published visit rules with the player. Each line in [Arthur’s visit rules](../../contracts/missions/handover/arthur.rules) gives an approach, the relationship it requires, the time Arthur spends at the café and the outcome when he gets back. Durations accept seconds such as `8s` or a shared rulebook value. A saved visit keeps the terms Inez already agreed to.

Run `bun tools/missions/handover/visits.ts --explain` to read your edits in plain English, offline. Use `--apply` to publish all three together to SurrealDB’s `harbour_story` database and the game snapshot. The `--check` option compares the source, database and shipped rules. If you tune the database directly, running the command without an option exports those live terms for playtesting.

These two landmarks test a 60/30/10 palette from the squad camera. Judge the dominant surface, secondary colour and focal accent together as the squad moves. At Sunset Lido the warm stone leads into two blue pools. Tangerine sails mark the public sun deck above them. At Civic Records the lapis arch and brass seal mark the public steps. The same arch appears between the fins of the 118 m archive tower. The entrance board changes when Inez gets Arthur to admit the cell. The gallery pairs each Godot view with its previous build and concept painting. [Sunset Lido and Civic Records](https://records-office.suborned-controls.pages.dev/lido-records/)

At No. 18 Records Square, twin fluted opal lanterns frame the public landing. The left pier carries the address and department plaque. A paper service directory, changeable admission strip and hooded correspondence slot occupy the right pier. Clock Hall and Exchange Gallery use smaller lanterns. Dispatch and the Zephyr parcel office use guarded service lamps. The assemblies share a print atlas and each frontage switches to its simpler mesh at 30 m. [See the five entrances](https://records-office.suborned-controls.pages.dev/civic-entrances/)

Rocket Lane uses a 1950s vision of an atomic-powered city. Large flats have a curved copper sunroom above their balconies. Small stair halls have a ventilated lantern. The pneumatic dispatch drum, route board and microfilm reels each belong to a named suite in the tower plan. Ordinary bays use smoke glass, ivory shades, bronze louvres and occasional furnished windows. The exporter folds the pieces into the existing tower batches. [Compare the Godot facades from matched cameras](https://records-office.suborned-controls.pages.dev/rocket-lane-kit/)

Crown Avenue looks west through the gold observation towers to the 252 m Crown Terminal. The red Sphere, parabolic gateway, Skylon, skyport, liner and berth occupy their Unity survey addresses. The far shore uses six instanced groups. High clouds partly cover the ringed planet, moon and orbital wheel as the view turns. [Explore the avenue](https://records-office.suborned-controls.pages.dev/?look=crown-avenue) · [Watch the skyline from the street, train and harbour](https://records-office.suborned-controls.pages.dev/harbour-tour/)

On the M4 Air, Chrome at 1280 × 720 held 60.0 fps on the second and third camera orbits at Crown Circus, Crown Avenue and Harbour Roofs. At Crown Circus the first orbit averaged 57.6 fps against 59.2 in the previous build. The first pass on the new Crown Avenue view averaged 45.5 fps with one 617 ms frame. The compressed browser game data grew by 2.76 MB.

### First turn at Atlas Daily

The web loader downloads and decompresses the full Godot game pack before play. The earlier build still linked 72 WebGL programs on the first turn at Atlas Daily. The loader now draws the opening street, including the squad outlines, with the simulation paused. After the opening draw it has eight seconds to try the other three bearings and eight district views. It finishes the draw in progress and restores the player's camera before revealing the street.

In fresh Chrome profiles on the M4 Air at 1280 × 720, the worst frame of the first turn fell from 816.6 to 33.4 ms. Graphics preparation occupied 7.23 seconds of the 12.58-second cold start. Over 9,280 frames of turns and travel the new build linked zero additional programs, uploaded zero compressed textures and requested zero game packs or textures. Eight frames still exceeded 50 ms. The longest took 516.7 ms on the return through the district. The cause of that later pause is unresolved. On the M5 Max Studio the six-part route peaked at 16.8 ms. [Play the measured view](https://records-office.suborned-controls.pages.dev/?look=atlas-daily)

With Playwright Core installed, run `node prototypes/airmail/author/harbour_first_use.cjs <game-url> <result.json>` on the test Mac. It records displayed frame intervals, shader links, compressed texture uploads and asset requests during the first turn, repeat and return journey. Add `--soak` for three extra laps totalling 7,200 frames.

The probe also times the game's drawing callback and the gap before the next one. On a second 9,280-frame Air run, the worst interval was 116.7 ms. The preceding callback occupied 123 ms of wall time and the gap between callbacks was 2.8 ms. All 29 intervals over 50 ms were clear of observed IndexedDB save writes. Separating game work from graphics-driver waits inside that callback needs a trace.

## Run from the repository root

```sh
bun run guard godot --headless --single-threaded-scene --path prototypes/airmail/game --editor --import
bun run guard godot --headless --path prototypes/airmail/game res://records/office.tscn -- --office-test
```

For a manual play session, run `godot --rendering-method gl_compatibility --path prototypes/airmail/game res://records/office.tscn`. On a shared Mac, run automated visual checks against the web export in muted, headless Chromium.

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

When shipping the signed Mac ZIP alongside the browser game, pass its path with `--mac-archive` on the last command. The packager keeps the current and previous sets of download parts so a player can finish a download that started before an update.

For comparable frame times, open the browser release with `?benchmark=quay` or run the exported Mac executable with `--resolution 1280x720 -- --quay-benchmark`. Set the browser viewport to the same size. Both run the four operatives and the Quay lookout from a fixed camera and report 600 frame intervals after warm-up. The test uses a fresh shift and preserves the player's save. The Mac writes JSON to stdout and exits. The browser shows a summary and exposes the same JSON in `window.harbourQuayBenchmark`.

Run the Mac executable with `--resolution 1280x720 -- --street-benchmark` to send all four operatives across live traffic. The benchmark reports frame and simulation times, how many operatives reached the far kerb and whether any stepped inside a vehicle or fixed fitting.

The transit test takes all four agents upstairs, saves during a lift ride, transfers between decks, changes an order on the descent and walks beneath the gallery. The mission test walks through all three doors from the street and back, saves inside each room, moves the whole squad into dispatch and verifies the cameras and patrol controls. It also restores positions saved against earlier office layouts, including a character standing in the old counter position. It plays all three routes, crosses the shift change, restores an in-flight handoff, escorts the councillor and completes post-handover favours. The browser test serves the release over loopback, opens the journal and measures frames in which WebGL actually issued a draw. [Measured scene and browser results](handover-results.json)

The Velvet Set work Fountain Quay. A lookout waits by Meridian Tickets and a runner watches the loading doors. A signed fare, a witnessed dispatch handoff, a sighting of Popovic outside or nearby gunfire can call in their violet saloon. The captain and escort get out while the wheelman waits. The crew can hold the getaway across a shift change.

Watch a lookout to read the signal. The Fixer can buy the lookout’s silence for $1. Ask the dispatch clerk to change the pickup and her porter will walk to the loading doors to call the wheelman. At the quay, speak to the captain or the cell’s car to sign for Popovic for one Trail, or refuse the terms. Helping Inez can bring Arthur to the cell’s aid. A witnessed victory earns one district Standing, which dispatch will honour when correcting the pickup book.

Select an operative with 1–4 or the whole cell with 0. Tap a rival for street orders. X draws weapons, ceases an active order, or holsters. With weapons drawn, tap a rival to fire. The crew withdraws after three losses, or two including their captain. Both the captain and the paid-off lookout count toward the crew’s strength. [Play the quay encounter in a separate save](https://harbour-gardens.suborned-controls.pages.dev/?encounter=velvet) · [Character sources and build steps](author/operatives/README.md)

In the firefight, the first report sends nearby pedestrians running. Watch the cars and ticket counter. The Velvet Set duck behind them, rise to fire and move between positions. Rounds that catch a car or counter strike its surface. The crowd returns after the shooting dies down. The street replay starts at the pickup with the whole cell selected and draws their weapons when the crew arrives. Click a rival to order fire or click open pavement to move. Each replay starts fresh. [Play the Fountain Quay firefight](https://harbour-gardens.suborned-controls.pages.dev/?encounter=street)

The Records control cabinet stands on the east pavement at the southern Orbit Walk crossing. Click the cabinet to bring an operative to its meter. The Tech can hold the Records camera picture, switch the entrance lights and issue the dispatch patrol order. The two pilot lamps and the public entrance reflect the saved circuit settings. The camera and lighting controls work independently.

The cabinet uses both original Unity Service Cabinet C meshes and the cabinet atlas from `tools/decokit/art/cabinet`. Rebuild its two opaque mesh tiers and material sheets with the following commands.

```sh
bun run guard blender -b --python-exit-code 1 -P prototypes/airmail/author/civic_control/build.py
uv run --with pillow python prototypes/airmail/author/civic_control/stock.py
```

The original FBX files are in `unity/Assets/Suborned/Kit/Models`. To regenerate the civic mesh and shared material sheets, use the archived `the-suborned-store/testbed-art` directory as the art source.

```sh
art="$HOME/Projects/the-suborned-store/testbed-art"
python3 prototypes/airmail/author/office_finishes.py "$art"
bun run guard blender -b --python-exit-code 1 -P prototypes/airmail/author/office_landmarks.py -- "$art" unity/Assets/Suborned/Kit/Models prototypes/airmail/game/records/civic_landmarks.glb
```

After changing the café, square camera mast, ticket office, terrace furniture or parked cars, run `python3 prototypes/airmail/author/office_occupancy.py` to rebake pedestrian clearance from the shipped meshes. Pass `--check` to compare the committed footprint with the current geometry. The bake uses NumPy, Pillow and SciPy. Godot reads the packed cells during play.

The Harbour floor kit uses the street plan to lay the café apron, radial fountain stones, crossing studs, kerbs, public stairs and Dispatch setts. The same stone, aggregate and metal finishes extend to the market, Palm House and upper walkways. The authoring pass bakes colour, surface slope, roughness and metal into texture sheets. The kerb drain beside the café reuses the Parcel Court chevron casting. Its two covers share one flush quad and a local 512 × 128 set of colour, normal and finish maps.

One directional sun reaches the Pylon Row limestone and the Civic Records portal. The daylight panorama uses the same sun bearing to place its photographed clouds, with a pale horizon and a stronger blue overhead. The paving, water, ticket pavilion and skytrain have local reflections captured under this light. A 33³ colour lookup grades the scene. Run `python3 prototypes/airmail/author/harbour_daylight.py` to rebuild the lookup. [Compare the game and the Pylon Row paintover](https://records-office.suborned-controls.pages.dev/pylon-daylight/)

The same casting follows the Dispatch yard. Its sorting room has flecked linoleum laid in alternating cuts. The Records vestibule, stairs and reading room use brass-divided terrazzo. At Zephyr the stone boarding bridge meets the aircraft’s rolled linoleum flush at the saloon door. On the rail platforms, three brass ribs run along a terrazzo boarding strip. Pool coping stones meet on cuts measured around each basin, with celadon mosaic at the waterline. The landscaped verges use colour, normal and roughness maps sampled at 512 × 512 from Charlotte Baglioni’s two-metre ground scan. [Leafy Grass, CC0](https://polyhaven.com/a/leafy_grass)

The audit casts onto the upper faces of the actual pavement, road, kerb and tread meshes at every outdoor walk-grid point and across every tread. The survey camera clips the storey above each plan view. Its oblique views use the regular game materials and lighting.

Meridian Tickets opens directly onto the Fountain Quay pavement. Clock Hall provides lift access to the 24-metre skywalk, which crosses the roof of Quay House on its way to Rocket Market. Its oxblood porcelain canopy, amber roof lantern and freestanding clock mark the three booking windows. The clock follows the same city minute as the journal. Walk in from the west to reach the clerk’s aisle. Click the map on the Fountain Court side, or choose **City → Skytrain map**, to read the six-station passenger network. The print follows the game’s track curves, boarding positions and three pedestrian interchanges. [Passenger map](https://records-office.suborned-controls.pages.dev/tickets/skytrain-map.png)

At Fountain Quay, the three Meridian booking counters carry fired-enamel pictures of the skytrain, harbour and Lido. The café’s two street planters use a coffee-blossom tile frieze around their curved ends, with myrtle growing above it. The two stone wings below the Records rail show a registration card, a microfilm reel and the archive towers. A single bronze-edged pavement compass points to all three places. The paintings and botanical specimens come from ImageGen job 420. The shared pigment and surface maps and the metre-scale pieces are built by [public_craft](author/public_craft/).

Carobs and palms shade the walk between Fountain Quay, Records Square and Rocket Market. Jasmine and ferns trail from the café and upper gallery edges. The [planting plan](game/records/harbour_gardens.json) places each tree, trough and suspended basket in metres. The [garden workshop](author/civic_gardens/) packs the botanical stock from ImageGen job 421 into a shared atlas and bakes one mesh with distance LODs per street. Street trunks and terrace pots reserve space on their own walkable level. The two planting views are **City & rail → Hanging Gardens** and **Planted Promenade**.

Quay House occupies a 4.15 × 8.75 m plot. Sky chose Quay Exchange as the concept direction for this site. The public phone and entrance face Meridian Tickets to the west. The operator’s window curves around the south corner, and staff enter at the north end. The west gallery brace lands on solid masonry. Two bearings above the 21.3 m roof support the 24 m pedestrian crossing. [Precinct dimensions](game/roadkit/precinct.json)

In the architectural study, two government banners face the traffic on Orbit Walk. The 1.46 m wide oxide-red cloth carries three towers enclosed by a ring and hangs from a rod 19.65 m above the pavement. A narrower ink-blue pennant hangs at 15.52 m on the other side of the stair windows. Both air intakes are clear. The nickel brackets take replaceable cloth. One possible later state opens the ring on a locally sewn linen banner and leaves the stitch marks of the old emblem on the pennant.

At Meridian Tickets a gold-edged hood rises from the recessed public telephone to the curved operator’s window. Its lower panes show the patchboard. Deep blue surrounds and external sunshades frame the two upper rooms. Above the relay office, the west window opens onto the line supervisor’s desk. An enamel diagram names Meridian Tickets, Civic Records and Rocket Market. Beside it, an ivory needle gauge shows the load on the telephone trunks. The worktop carries three test meters, selector keys and a handset. A separate half-round indicator faces the south approach.

On the Blender model, the Orbit Walk staff stair can be seen through clear and amber reeded glass. The two government banners hang on the solid piers beside it. The final flight has 19 risers and ends at the north doorway of line control, 16.65 m above the pavement. The landing turns onto a level aisle along the west window. The roof fork above carries the two bridge bearings. The north staff entrance has a porthole, an inspection hatch and hooded extract grilles.

The three terracotta tiers turn down at their north ends. The roof shoulders rise through 71–83 cm into the horizontal setbacks. Formed champagne-gold edges run around all four sides and around both levels of the operator’s bow. The Godot district mesh and Blender model use the same cornice and canopy sections. The fork carries two separate bearings up to the underside of the 24 m crossing. [Roof and canopy geometry](../camera-court/massing/quay-exchange.js)

The playable building has a glazed ground-floor switchboard, a recessed public telephone and an upper control window with a circuit diagram and an analogue load gauge. From the west gallery you can see two flights turn on the landing behind the rounded lapis window frame. Daylight reaches the stair from Orbit Walk through the opposite window. The game uses the treads, landing slabs, rails and window surrounds measured from the Blender study. The 65 cm ironspot sample supplies colour, glaze roughness and fine surface relief. Alternate 98 cm courses have 14 mm bedding joints. The lapis enamel and nickel use the stocks packed in Blender at their original scale. The two workrooms use the actual switchboard and instrument faces, including the original task-light bakes. Their windows and cabinets remain separate surfaces in depth. The fascia carries the civic standard’s three-bar seal in twin gilt lines. Its artwork and the enamel public telephone share one atlas with the Blender fittings. The building uses three mesh surfaces, with 10,018 triangles up close and 1,158 at the most distant level. The four dedicated print and finish maps occupy 1.75 MiB including mipmaps on the Studio. [Compare the finishes](https://quay-exchange.suborned-controls.pages.dev/materials/) · [Play at Quay Exchange](https://quay-exchange.suborned-controls.pages.dev/?look=quay-exchange) · [Window fittings](../camera-court/massing/quay-rooms.js) · [Material bake](author/quay_face_bake.py) · [Atlas packing](author/quay_transfers.py)

The local review at `paid/419-quay-house-concepts/exteriors/quay-exchange-exteriors.html` opens on the roof in Godot. Switch between the two revisions from the same camera, then inspect the concept, four elevations or rotatable Blender model. The adjacent `quay-exchange-in-game.mp4` shows the building from the pavement and gallery. In `Quay Exchange exterior.blend`, the `local_standard` property selects civic issue at 0 or locally remade cloth at 1. The original ground plan is in `paid/419-quay-house-concepts/turnaround/quay-exchange-ground-plan.png`.

The ticket office, Dispatch sorting room and Civic Records reading room share nine modular fittings. Umber trim marks Dispatch and ink-blue enamel marks Records. Each room has its own arrangement and a single opaque furniture surface at each level of detail. Sealed shops such as Crown Arcade use view-dependent interior mapping for the walls, floor and furniture behind the glass. [In-game views and phone film](https://records-office.suborned-controls.pages.dev/tickets/)

The [Godot fitting library](game/roadkit/civic_shop_fittings.glb) contains all nine pieces at their own placement origins with one embedded PBR material. It has 1,652 triangles in total. Use the individual pieces to block out the next room, then combine the fixed fittings for each viewing distance as in Dispatch. The [authoring notes](author/shopfit/README.md) cover placement, material bakes and exporting another interior.

Fountain Square uses the original `AtomFountain_Testbed` from the Unity civic kit. The silver globe, trumpet pedestal, three gold orbits, carved marble coping, fluted ceramic drum and twelve jets come from the testbed geometry. At squad distance the authored meshes total 13,216 triangles before Godot’s mesh LOD. Inside ten metres the closer body brings the total to 21,408. The three orbits share the opaque body draw and turn at the source speeds. The jet arcs share a second draw and the water surface uses the street water material. Two 512 × 512 compressed material sheets carry the marble, ceramic and metal finishes. A third sheet holds the original glass mosaic beneath the water. Its alpha channel stores distance to the twelve jets so the water shader can animate the landing rings with the same texture lookup. [Fountain source](../../tools/decokit/art/fountain/PROVENANCE.json) · [Review the fountain and water](https://records-office.suborned-controls.pages.dev/water/)

The original testbed project and the art store supply the geometry and surface maps. Regenerate them from the repository root.

```sh
art="$HOME/Projects/the-suborned-store/testbed-art/civic-fountain"
records=prototypes/airmail/game/records
bun prototypes/airmail/author/civic_fountain.mjs "$HOME/Projects/the-suborned/testbed/src" "$art" "$records/atom_fountain.glb"
python3 prototypes/airmail/author/civic_fountain_maps.py "$art" "$records"
```

At a frozen squad view on the M5 Max, toggling the original body and jets raised the entire frame from 333 to 336 draws, including shadows. The water surface was present in both runs. [Fountain measurements](harbour-water-results.json)

The released floor survey covers 53,571 navigation samples at four elevations in five areas. All 747 treads across 13 public stairways passed at their centre and both sides. The same Fountain Square camera is available at 10, 24 and 57 metres. [22 in-game views](https://22c4f253.suborned-controls.pages.dev/floors/) · [Phone film](https://22c4f253.suborned-controls.pages.dev/floors/floor-walk.mp4)

For the floor survey build, Chrome ran a 360-frame orbit at each site on the M4 MacBook Air with a 1280 × 720 drawing buffer, 4× MSAA and VSync. The café averaged 60.0 fps, Exchange Gallery 58.4 and Zephyr Hall 58.9. Their 95th-percentile frame intervals were 16.7, 16.8 and 16.7 ms respectively. The café’s median WebGL draw count rose from 771 in the previous release to 820.

```sh
bun prototypes/camera-court/massing/godot-export.js "$work/mesh"
uv run --python 3.12 --script prototypes/airmail/author/harbour_floor_audit.py "$work/mesh"
mkdir -p "$work/floors"
bun run guard godot --path "$work/game" --resolution 1080x810 --fixed-fps 30 --audio-driver Dummy --script "$PWD/prototypes/airmail/author/harbour_floor_review.gd" -- --office-review "$work/floors"
```

Fountain Square has 1.2 m squares of warm ivory limestone, with darker taupe and dusty rose cuts. Two courses of wedge-cut stone follow the basin. The café windows cast a soft reflection across the honed slabs as the camera turns. [Compare the two finishes and the district concept](https://e6a25259.suborned-controls.pages.dev/slabs)

Rebuild the paving from the checked-in quarry scans and the exported Harbour plan. The other commands regenerate the planetarium and garden border.

```sh
python3 prototypes/airmail/author/office_floor.py
python3 prototypes/airmail/author/roadkit/planetarium.py
bun run guard blender -b --python-exit-code 1 -P prototypes/airmail/author/office_border.py
```

Rebuild the diffuse light and district reflections when geometry, reflected colours, window emission or the sun change. A roughness or sealer edit uses the existing prefiltered lighting. Regenerate the affected finish sheet to bring it into the game. The material study includes the offline bake, the street camera, the mobile player and the M4 Air measurements. [Harbour floor lighting](FLOOR-LIGHTING.md)

The Harbour kit shares its finishes by material. Choose `surface: finish.canvas` for a shade of either colour and `finish.walnut` for a timber block. Cloth patterns use local metres. Measure along both edges of an awning cut and down its fold. For a sewn valance, the strip carries distance from its bottom edge. Benches and cabinet fronts take grain along the longest dimension and a separate crosscut at the ends. These pieces stay in the existing sector or room draws.

The 512 × 512 grain sheet contains ImageGen-derived cotton duck, needlework, powder coat, satin cast aluminium and the face and end grain of walnut. Each slot has equal texel density in both directions, 16 wrapped border texels and mipmaps. The independent alpha channel stores brightness variation. The other channels carry shallow surface slopes and roughness inferred from the source. The café pavement inlay uses its original scanned veneer.

The offline source is [a lossless greyscale master](author/harbour_grain_source.webp). Run `python3 prototypes/airmail/author/surface_grain.py` to regenerate the game sheet. The production ledger records the original material sources under `393-harbour-materials` and the cast-metal specimen under `418-records-portal-casting`. Compare a material at street and squad distance, and check the compressed player on the Air. [In-game material comparison](https://records-office.suborned-controls.pages.dev/material-scans/)

### What supplies each city texture

For a physical material, choose a source that has the right grain and scale, then let the generator lay out the actual pieces. The street and squad captures show what remains visible after Godot imports the textures. [Compare the material changes in the game](https://records-office.suborned-controls.pages.dev/material-stock/)

| Where | Source and treatment |
| --- | --- |
| Radiogram House, Crown Circus, Zephyr and the Lido | ImageGen crosscut travertine, fossil limestone, basalt and green serpentine supply the mineral figure. Each slab is cut at its real width and depth, turned and offset at the joint. The Lido uses a pale, sandblasted lot of rose stone. |
| Dispatch and Zephyr saloon | A half-metre swatch of calendered linoleum supplies the flecks. Welds follow the width of the roll in Zephyr. Dispatch lays smaller cuts in alternate directions. One 256 × 256 image carries pigment, shallow slope and roughness. |
| Records, rail platforms and upper concourses | The archive's ivory terrazzo supplies the colours and shapes of cast aggregate. The generator lays the brass divisions and boarding ribs. |
| Building walls, portals and glazed fascias | Full-colour ImageGen specimens supply the shell limestone, ivory faience, trowelled lime plaster and kiln enamel. The Civic Records porch has a dressed limestone base, glazed coping and 1.60 × 0.72 m wall courses. Its carved jambs carry a narrow reed beside the broader rolls. The foot course is 0.86 m high, with 0.80 m drums above it. Cast aluminium follows the rolled edge of the canopy over a recessed brass lip. [Wall materials](https://records-office.suborned-controls.pages.dev/civic-facing/) · [Entrance beside the concept](https://records-office.suborned-controls.pages.dev/records-columns/) |
| Railings and glass-lift frames | Archived brushed steel, the rail trim atlas and measured ferrules and brass collars supply the finish. |
| Citrus at Sunset Lido | A continuous crop of the original shrub image supplies the different leaf shapes. An overlap through matching foliage closes the repeat. The 256 × 256 opaque tile has mipmaps. |
| Main paving, tarmac, grass, walnut inlay, fountain and train | The kit already uses quarry, road, turf, veneer, ceramic and coachwork sources. Their existing finishes supply the material detail. |
| Network map, dials, lane markings, window divisions, lighting and crowd motion | Code encodes actual stops, angular or metric positions, captured light, visibility or vertex positions. These textures are rebuilt from the corresponding plan, camera or animation. |

The four paving quarry cuts and linoleum originals belong to production job `394-harbour-stock`. The separate wall specimens belong to job `404-civic-facing`. Its [colour master](author/civic_facing_source.webp) preserves the pigments, while surface height and roughness are estimated per material. The renderer shares one 2048² colour page and one 1024² linear data page. The data page stores surface slope in red and green, roughness in blue and joint runoff in alpha. Run the following from the repo root to recook the maps. The completed maps are included in the game checkout.

```sh
a=prototypes/airmail/author
art_store="$HOME/Projects/the-suborned-store"
python3 "$a/harbour_stock.py"
python3 "$a/architectural_finishes.py"
python3 "$a/office_floor.py"
python3 "$a/terrazzo_chips.py" --source "$art_store/source-art/DecoKit/Textures/gen/terrazzo_ivory_v1.png"
python3 "$a/lido_surfaces.py" "$art_store/source-art/DecoKit/Textures/gen/shrub_leaves_v1.png"
```

Rail vehicles and guideways use the same four-bit finish code on every LOD. Keep the glass door shader and the coachwork decoder aligned when regenerating the packed train. The massing exporter reads the small trim swatches from `rail-stock.json` and writes the rail atlas with the rest of the city. To replace the source master, pass `--sources ART_STORE QUARRY_IMAGE LINO_IMAGE` to `harbour_stock.py`. Roughness and relief are inferred from the source and tuned to the finish in Godot.

To film a staged build, run the same 30-second move order and camera track used for the comparison. The review mode starts a fresh shift and bypasses the player's save.

```sh
bun run guard godot --path "$work/game" --fixed-fps 30 --audio-driver Dummy --write-movie "$work/street.avi" --script "$PWD/prototypes/airmail/author/office_street_film.gd" -- --office-review
```

For the 48-second Harbour tour, use [the city camera track](author/harbour_city_tour.gd) in the same command. Stage a 1920 × 1080 or 864 × 1080 viewport. The portrait track gives the moving train extra room. Pass `--places=/absolute/path/places.vtt` after `--office-review` to write the location captions. The published edit uses the original Suborned teaser music, street ambience and a tram pass.

With the Unity kit and Old Town art installed, the commands below rebuild the Godot skyline assets. The Sphere combines the original hull with the first steelwork LOD. The planet, moon and orbital station share one mipmapped sky atlas. Unity’s horizon silhouette and cirrus are baked into the daylight panorama.

```sh
bun run guard blender -b --factory-startup --python-exit-code 1 -P prototypes/airmail/author/horizon_kit.py -- unity/Assets/Suborned/Kit prototypes/airmail/game/records/outer_harbour.glb --harbour-shore
bun run guard python3 prototypes/airmail/author/orbital_sky.py
bun run guard python3 prototypes/airmail/author/harbour_atmosphere.py
```

## Rebuild the city from the greybox

The native mesh and walking data are checked in together. After an architectural change, run the exporter from the repository root with the camera study’s dependencies installed. The packer uses Godot 4.7.2.

```sh
scratch="$(mktemp -d)"
bun prototypes/camera-court/massing/godot-export.js "$scratch"
bun run guard godot --headless --path prototypes/airmail/game --script "$PWD/prototypes/airmail/author/pack_harbour.gd" -- "$scratch" "$PWD/prototypes/airmail/game/records"
cp "$scratch/harbour_plan.json" prototypes/airmail/game/records/
```

The railings, lift frames and moving cars share a 512 × 256 trim sheet. Three full-width strips supply the handgrip, enamel posts and terrace fascia. Four panels in the last strip supply the grooved sill, gold bands, champagne uprights and silver globe. RGB stores colour and alpha controls the exposed metal and polish. The public handgrip repeats over 2.6 metres and each post uses one complete strip so its plated foot stays at floor level. The exporter packs the fixed metalwork into the city batches and shares one moving car mesh across the ten lifts. [Gold lift measurements](gold-lift-results.json) · [Earlier rail and enamel measurements](transit-fittings-results.json)

Harbour Passenger Railway shares its coach and guideway profiles between the camera study and the Godot player. Pearl enamel carries the railway name and gold leaf. The polished nickel, seat tooling and glass respond to a reflection captured above Rocket Market. A three-car set uses 33,064 triangles at the platform, 7,488 across the street and 388 on the skyline. Doors and articulated gangways continue moving at the middle distance. Godot selects the train by its height on screen and selects each guideway span independently. The four exposed track ends have sealed, stamped covers. [Coach and guideway close-ups](https://records-office.suborned-controls.pages.dev/skytrain/coachwork/)

The 75 skytrain piers share a continuous cobalt stone wrap and a rolled brass collar. Their limestone feet and the low-rise street walls meet the surveyed pavement, asphalt or gravel. At Exchange Gallery, stone capitals join the beams to their piers. Nearby contact shade is baked into one chart from the static geometry during the Harbour export. The close-up film circles the stone at pavement level. [Compare the foundations and gallery joints](https://records-office.suborned-controls.pages.dev/pier-workshop/)

The coach finish recipe reads the existing pavilion PBR maps and DecoKit brushed steel from the art store. The tooling bake projects the rolled metal, enamel, Fresnel lens and dimpled upholstery from high-resolution dies. The route boards and passenger map use the running timetable. Rebuild the route prints after changing a station. [Coach finish authoring](author/coach_enamels.py) · [Blender tooling bake](author/skytrain_tooling.py)

```sh
python3 prototypes/airmail/author/skytrain_print.py
python3 prototypes/airmail/author/shopfit/atlas.py
```

To reshoot the running service, use `harbour_skytrain_film.gd` with `--fixed-fps 30`, `--write-movie <file.avi>` and `-- --office-review <capture-directory>`. The gallery pairs four concept sheets with the Godot renders. [Harbour skytrain gallery](https://records-office.suborned-controls.pages.dev/skytrain/)

Pass `--check` after the packer’s two paths to compare the native surface arrays, transforms, lift car and trim pixels with the checked-in assets.

The native mission test measures the Records crown, checks the district addresses and lift landings, resumes the squad mid-stair and mid-train, and rides from Civic Records through the three outer districts and back. The camera study’s tests cover the source layout. Run them with `cd prototypes/camera-court && bun test massing/*.test.js`.

### Residents of Harbour

Shift-click a nearby pedestrian to see their name, job and visible activity. At the café, the two people who matter to the Handover still have to be physically present for anyone to overhear them. A disturbance can interrupt a visit. Afterward the two residents can meet again.

The resident atlas lets you search by name, follow a connection and scrub through a day on the original district survey. Select **Read my browser save** on the same device to see visits from your own Handover campaign. **Open a save file** also works with the native player. [Harbour resident atlas](https://harbour-gardens.suborned-controls.pages.dev/lives/)

The Godot edition bakes the published Harbour people graph at build time. Each resident has a home, an occupation or a household role, and an individual day. The civic street walkers reserve separate standing places and follow walkable routes to their destinations. Shared breaks use existing social ties. Gallery and outlying district residents use local public routes with their own stops. The remaining population advances by timetable off camera. The campaign keeps the most recent 32 observations for each resident, including arrivals, physical meetings and interruptions.

With the local SurrealDB service running, use the following commands from the repository. The campaign database keeps imported observations after they age out of the local save. The watcher imports new events when the player saves. Repeating an import is safe.

```sh
bun run district:lives --check
bun run district:lives day "Milena Rask"
bun run district:lives watch "$HOME/Library/Application Support/Suborned Civic Records/civic-handover-v1.json"
bun run district:lives track path/to/civic-handover-v1.json
bun run district:lives trace RUN_ID PERSON_ID
bun run district:lives map out/resident-atlas
```

Use `bun run district:bake` to prepare the district graph on a fresh SurrealDB instance, followed by `bun run district:lives bake`. The player reads the baked edition and its own local save, so the Air and the public web build run offline after loading.
