---
name: suborned-city-art
description: Build and review The Suborned’s city art against its chosen concepts in the playable game. Use for Harbour streets, buildings, props, materials, lighting, LODs and screenshot feedback about flatness, stretched textures or a missing sense of scale.
---

# Suborned city art

## Start with the chosen picture

When Sky identifies a reference, carry that choice through the edit. “Match the second image” settles which picture to use. Inspect both images and identify what makes the chosen one work. For a doorway, trace the outer contour, count the ridges, follow one stone joint across them, then compare the size of the grain and width of the highlight. A request about hue or finish preserves the approved shape. A request about the carved profile changes the mesh.

For a new scene or architectural greybox, make the concept first using the repository’s ImageGen workflow. For an existing place, find its accepted concept, original kit and latest **in-game** view before inventing a replacement. The art bible identifies the original store paintings. The Handover guide links the matched views and names the stock used on each surface. Work from the repository root with `contracts/style/art-bible.agent.md` and `prototypes/airmail/HANDOVER.md`.

## Write the livery brief from the reference

When Sky asks for more character, livery or finish, supply the art direction yourself. Open GDD §15, the style contract, the accepted picture and the current player view. Identify who operates the place, which graphic a passer-by should recognise and what makes it belong to a world centuries into its atomic age. Trace where the colour field starts and ends, how a band turns a corner, and where a seal or functional marking sits. Use the existing insignia when the institution already has one.

Write the ImageGen brief in concrete terms. Name the actual part, the dominant field, one distinctive motif and its placement. Specify the substrate and fabrication: vitreous enamel, screen-printed ink, inset nickel or gilded relief each catch different light. For game artwork request a square-on master with neutral light, the intended aspect ratio and clear space for the trim. A narrow coachline may need more width to survive the game mip; choose the width from the captured view.

Put the artwork onto the asset and inspect it first at normal play size, then close and in motion. Compare the colour hierarchy, readability and moving highlight with the reference. If a specific cue disappears, write the next prompt around that observed miss or fix the import when the source already has it. Keep the useful before/after shot with the approved art. Sky can point to a picture or describe a feeling; identifying the production terms is the artist’s job.

## Build the city Sky chose

- Give the Golden Age future a visible use. A glazed ticket counter shows its clerk and real route map. A modelled café window reveals booths behind it. Reserve mapped interiors for windows players see at a distance. Reuse recognisable original furniture or fittings when their silhouettes hold up after optimisation.
- Fit density around playable space. Frame tall, individually recognisable landmarks beyond terraces, side-mounted glass lifts and connecting skywalks. Look along the walking route and down from the squad camera. Leave a clear landing and sightline to the cell. Check traffic and pedestrian paths against the actual width of supports and street furniture.
- Take the colour hierarchy from the picture. Bright sky, directional shadows and reflected daylight give cream stone and saturated enamel room to stand apart. Seafoam is a local accent. The café’s vermilion canvas, gold lift bands and cobalt pier shoes belong to those places. Make the side and upper floors of a flagship as recognisable as its entrance.
- Make clean streets look occupied. Dry public paving takes the satin finish of Exchange Gallery. Keep slab joints and grain visible through the broad sheen. Place scuffs at handled or brushed surfaces, staining beneath a sill and repairs along an actual cut. Set door numbers, posters, lights and inlays where people would use them. Check the plan for repeated covers, isolated dark patches or fittings blocking a route.
- At places where the government would make its presence felt, let official cloth signal who runs the street. Hang it clear of working windows and vents. Keep the brackets on the building and the insignia on replaceable cloth so a later change in civic power can show on the same facade.

## Finish and review in the game

Choose real material stock or generate a neutral ImageGen specimen. Carry its physical scale and aligned colour, roughness and relief into the shared kit. For a faceted edge, stretched bend, weak highlight or a request for more texture resolution, follow [the curved-surface diagnosis](references/curved-surfaces.md). Use the installed `low-poly-surfacing` workflow for a Blender asset and the material-capture guidance in `unity-texturegen` when generating stock for Godot. The game’s own importer and shader define the runtime formats.

Capture the previous and revised builds with the same camera, projection, viewport, daylight and grade. Inspect the player’s usual squad view and the angle that exposes the complaint. A grazing view shows a hard corner. A top-down view exposes misplaced paving details. Move across an LOD boundary and watch the identity cues, such as stocked shelves, a sign or a roof fin. Carry them into the cheaper mesh at their visible size.

For a difference in finish between Blender and Godot, render the authoring model in full colour from the player camera. Inspect the actual packed player beside it. Follow a patch of enamel, glass or metal across the same face and return. Check the source sample, its physical repeat, colour space, relief, roughness and the light reflected in it. For engraved dials and small fittings, transfer pigment, surface normals and lamp response from the source. Keep room depth and glass separate so the view can move. Verify the result in the street and identify any studio lights that still explain a difference.

For a difference in shape, render the packed player mesh and authoring model with the same camera, neutral material, glass and lights. Follow sightlines through the frames and landings, then check the transferred shapes under street light.

Show the detail at phone-readable size. The crop tool uses a rectangle in the previous screenshot’s pixels. For a differently framed concept, supply its own rectangle with `--concept-crop`. Inspect the images and correct visible misses before delivery. Run with Python and Pillow from the skill directory. [Matched crop tool](scripts/compare_crop.py)

```sh
python3 scripts/compare_crop.py before.png after.png --crop 35 22 403 431 --concept concept.png --output review.png
```

Measure the assembled asset and rendered views. Record the texture allocation and draw or frame cost relevant to the change. Use target-device frame times for an M4 Air performance claim. A clean editor render followed by a flat export calls for inspecting the packed materials and shader log. The Godot staging, native mission check and browser checks are in the Handover guide.

When Sky settles a recurring city-wide preference, update its line here. Keep the particular building’s profile, dimensions and finish with its source or in the Handover material table.
