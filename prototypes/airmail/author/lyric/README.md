# The Lyric, Orbit Gardens

The programme faces the public steps. An oxblood enamel ribbon turns onto the street, and the cream-glass blade carries the name above the auditorium roof for passengers on the railway. The box office has an open hatch, a work lamp and a ticket drawer. Its lettering uses the project’s Jost Bold. The two programme cases carry the original Harbour Robot Revue and See Jupiter prints. The lower lamp race uses baked sockets and opal domes. The underside and rolled hems have their own profiles so they take real shadows and catch the sun.

The approved paintover is `paid/398-pylon-row-colour/codex/pylon-row-at-the-lyric.png`. The rounded corner, fascia lettering and bulb spacing draw on Carol M. Highsmith’s Library of Congress theatre photographs. These photographs are visual references. The prints and material stock shipped with the model come from the project. [Bruin Theatre](https://www.loc.gov/resource/pplot.13725/?sp=13) · [Pantages Theatre, collection and rights](https://www.loc.gov/resource/highsm.24281/)

Run `python3 prototypes/airmail/author/lyric/build.py` from the repository with Pillow, NumPy and SciPy installed. The output is a two-level GLB with one opaque surface per level, a 1024-pixel colour and type atlas, and a 512-pixel packed normal and roughness map. The two tiers share a bound and switch at 54 metres. The finish reuses the static Harbour panorama.

The shell and paving shadow proxy are in `prototypes/camera-court/massing/orbit-buildings.js`. Repack the city and rebake floor irradiance and floor radiance using the project’s floor-lighting workflow after changing that envelope. The layout supplies the location of the cinema and the existing surveyed steps.
