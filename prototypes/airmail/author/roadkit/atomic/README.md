# Fountain Quay traction fairings

The existing Harbour streetcar sets the length, width, silhouette, glazing and livery above the running gear. Two ImageGen plates explore replacement traction covers. The first uses an in-game photograph at Fountain Quay and shows three styles. The second develops option A. Use the mesh datums for measurements. The printed dimensions on the concept sheet are illustrative.

Each articulated section carries its own fairing with a warm ivory belly, a coral return that sweeps down at the nose, a tapered satin-nickel side moulding and a flush service hatch. The two pans part at the centre coupling. Recessed petrol guide shoes meet the two rails at the existing 1.435 m gauge. The near mesh includes the hatch reveal. The far mesh retains the coral sweep, ivory skirt, central gap and nickel flash.

| Part | Finish and surface | Reference |
| --- | --- | --- |
| Enamel fairing | Coral upper return, warm ivory lower faces, dark recessed underside | Option A, side and end elevations |
| Side moulding | Thin satin nickel with a taper at either end | Side elevation and three-quarter view |
| Access hatch | Flush panel with narrow dark rebate, captive fastener on source mesh | Side elevation |
| Track interface | Recessed petrol shoes with small nickel contact pads | Proposed underside in the construction plate |

The Blender source has named, editable components and a metric datum at the railhead. Run Blender with `-b --python-exit-code 1 -P source.py -- /absolute/path/Harbour-Traction.blend` to regenerate it. The fleet bake removes the old wheel-and-axle islands and folds the new running gear into the two existing rendering levels. The other four fleet vehicles use their original build.
