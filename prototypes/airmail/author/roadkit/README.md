# Harbour road and traffic kit

Open the extracted project in Godot 4.7 and run the workshop. Drag to orbit, use the arrow keys to pan and scroll to inspect the kerb profile. The shuttle calls at Fountain Quay and motor traffic circles a connected block through its stud crossings.

## Lay out a street

Instance `roadkit/road_module.tscn` and choose a piece in the inspector. The ten pieces cover 12 m and 13 m streets, a corner return, T and four-way junctions, a stud crossing, a kerbside boarding bay, plain tram track, a tram junction and a signed stop. Each piece is also a separate editable glTF mesh. `roadkit/modules/catalogue.json` gives each connection face, outward heading, width and triangle count. Join equal-width faces at the same position with opposite headings. In the workshop, the junction’s west face at x = −15 meets the stop’s east face at x = +12 with the stop centred at x = −27.

One unit is one metre. The pavement datum is 0 m, asphalt sits 150 mm below it, corner returns have a nominal 4 m radius and the inlaid steel rails are 1.435 m apart. A positive heading turns from +Z toward +X. The asphalt, finish atlas and normal and roughness maps tile in world metres. The district installation also bakes tyre polish into the turning paths. The standalone pieces leave that precinct-specific wear map disabled.

## Run traffic

`roadkit/traffic.gd` loads all five Harbour vehicles with two mesh resolutions each. Call `setup(parent, network, crossings)` once and `advance(delta, elapsed_seconds, people, camera_position)` on the simulation tick. Pass null for people in a traffic-only scene. Motor routes are closed lists of [x,z] points; round the approach and departure at junctions. The tram takes a track z and an ordered list of x stops. The included Harbour lane and crossing files contain the live game's measurements. `workshop.gd` provides a runnable example of both systems. The fleet shares running and braking coachwork materials. Near vehicles also use a shared glass surface that reveals the cabin.

## Rebuild the Harbour installation

Run `uv run prototypes/airmail/author/roadkit/build.py` in the game checkout. The assembler uses the district plan and the precinct's crossing, lift, street-wall and gallery coordinates. It writes the snap pieces, combined district mesh, two walkable decks, surface atlas, rail alignment and traffic circuits. Run Blender in background mode with `-P prototypes/airmail/author/roadkit/fleet.py` to retessellate the archived Harbour vehicles and the new enclosed traction fairings. The ImageGen studies, editable component source and surface notes for the fairings are in the kit’s design folder. The original material swatches and mobility meshes live under `~/Projects/the-suborned-store/testbed-art`.
