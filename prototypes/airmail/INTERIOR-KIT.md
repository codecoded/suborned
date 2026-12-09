# Interior material kit

Civic Records and Dispatch draw their joinery and architectural stock from a 2048 × 1024 sRGB colour atlas and a registered 1024 × 512 linear surface map. Interior paint and paper share a separate 1024 × 512 colour atlas and 512 × 256 surface map. Both sets store the two OpenGL normal components in red and green and roughness in blue. The materials use mipmaps, anisotropic sampling and platform GPU compression. Each swatch has a wrapped 16-pixel colour border and an 8-pixel response border. [Runtime materials](game/interiors/interior_stock.gd) · [Atlas sampling](game/interiors/interior_atlas.gdshaderinc)

| Finish | Detail | First use |
| --- | --- | --- |
| Honed limestone | Fossil grains and subtle mineral bedding, varied at cut joints | Stair treads and stone reveals |
| Satin terrazzo | Crema, porphyry and basalt aggregate in a warm binder | Reading-room and gallery floors |
| Ink-blue enamel | Fired pigment and fine orange peel | Wicket and balustrades |
| Lime plaster | Fine sand and broad trowel marks | Staff walls, gallery soffits and Dispatch |
| Smoked walnut | Quarter-cut grain aligned with the joinery | Index drawers, reading table and Dispatch dado |
| Oxblood leather | Fine pebbled hide | Reception banquette and register cover |
| Champagne brass | Directional brushed finish | Handrails, thresholds and Dispatch mouldings |
| Reeded glass | The rib profile controls light and transparency | Curved enquiry screen |
| Eggshell wall paint | Fine roller stipple with a low satin highlight | Grey-green public walls, olive staff dado and warm white ceilings |
| Civic block-print wallpaper | A copper sunrise and five olive fan shapes printed on sized oat paper | Framed archive bays and the district index |

Use `Stock.material("walnut")` once for a batch of cabinet parts. The dimensions in `Stock.STOCK` give the physical width of one repeat in metres. Use metre UVs for the developing arc of reeded glass. On hinged components the material moves with the mesh. For other buildings, the default shader uses the location's ordinary Godot lighting. Civic Records supplies its own bake to a shader variant. [Reading-room palette](game/records/records_finishes.gd) · [Indoor lighting bake](author/records_room_light.py)

ImageGen supplied the two orthographic source sheets. The authoring tool crops the eight samples, joins neighbouring grain at opposite edges, derives the surface response and packs both atlases. A third source sheet supplies the fittings used in Civic Records. Its drawer pulls and paper slips, municipal enamel, open ledger and optical-reader screen share one mipmapped 1024 × 1024 colour atlas. The same archive image appears in both public rooms, with six different department labels. [Fittings packer](author/records_fittings.py) · [Runtime atlas regions](game/records/records_print.gd)

The archive has a separate 512 × 256 light texture. It stores the intensity and direction of light from the openings and fixtures plus two reflection views for the reading room and stair. The reflection direction changes as the camera moves past walnut, brass and opal glass. The room uses this baked lighting with the Harbour sun. [Light bake](author/records_room_light.py) · [Indoor shading](game/records/records_room_light.gdshaderinc)

The wallcoverings come from one additional ImageGen sheet of roller paint and a single printed device. Each wallpaper row drops half a repeat relative to the next. Its 0.92 m tile carries two rows. The response follows the tooth of the paper, with a slightly smoother ink film. Use `eggshell` or `block_print` on continuous wall panels above a dedicated skirting or chair rail. [Wallcovering packer](author/interior_wallcoverings.py)

The source images and prompts are in art job 426 on the Studio. A clean checkout builds the game from the committed runtime textures. To rebake with the Studio source archive, run the following from the repository root.

```sh
python3 prototypes/airmail/author/interior_stock.py \
  paid/426-district-office-interior/codex/interior-architecture.png \
  paid/426-district-office-interior/codex/interior-joinery.png \
  prototypes/airmail/game/interiors

python3 prototypes/airmail/author/records_fittings.py \
  paid/426-district-office-interior/codex/archive-fittings.png

python3 prototypes/airmail/author/interior_wallcoverings.py \
  paid/426-district-office-interior/codex/interior-wallcovering.png \
  prototypes/airmail/game/interiors
```
