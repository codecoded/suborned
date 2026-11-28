"""Pack the Scout's authored materials into one gameplay draw and copy the cell cameos."""

from pathlib import Path

# UV coordinates use the lower left corner. The fourth tile holds leather swatches.
SCOUT_TILES = {"scout_body": (0, .5), "scout_part3": (.5, .5),
               "scout_part4": (0, 0), "scout_part5": (0, 0)}
LEATHER = {"scout_part1": (0.625, (0.1428, 0.1559, 0.1601)),
           "scout_part2": (0.75, (0.0932, 0.1061, 0.1121)),
           "scout_part6": (0.875, (0.1284, 0.1428, 0.1517))}


def scout_body(objects):
    import bpy
    parts = sorted((ob for ob in objects if ob.type == "MESH" and ob.name.endswith("LOD0")), key=lambda ob: ob.name)
    for ob in parts:
        mesh = ob.data
        layer = mesh.uv_layers.active or mesh.uv_layers.new()
        layer.name = "Uniform"
        uv = layer.data
        for face in mesh.polygons:
            name = mesh.materials[face.material_index].name
            for index in face.loop_indices:
                if name in SCOUT_TILES:
                    x, y = SCOUT_TILES[name]
                    u, v = uv[index].uv
                    uv[index].uv = (x + (2 + 508 * min(1, max(0, u))) / 1024,
                                    y + (2 + 508 * min(1, max(0, v))) / 1024)
                else:
                    uv[index].uv = (LEATHER[name][0], .25)
            face.material_index = 0
        mesh.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    return parts[0]


def make_sheets(repo, directory):
    from PIL import Image, ImageDraw
    import shutil
    directory.mkdir(exist_ok=True, parents=True)
    source = repo / "unity/Assets/Suborned"
    fabrics = source / "People/Figures/scout/Textures"
    sheet = Image.new("RGB", (1024, 1024))
    for name in ("scout_body", "scout_part3", "scout_part4"):
        x, y = SCOUT_TILES[name]
        path = next(p for p in fabrics.glob(name + "_albedo.*") if p.suffix in (".jpg", ".png"))
        tile = Image.open(path).convert("RGB").resize((508, 508), Image.Resampling.LANCZOS)
        ox, oy = int(x * 1024), int((.5 - y) * 1024)
        sheet.paste(tile.resize((512, 512)), (ox, oy))
        sheet.paste(tile, (ox + 2, oy + 2))
    draw = ImageDraw.Draw(sheet)
    for centre, rgb in LEATHER.values():
        swatch = tuple(round(255 * (1.055 * value ** (1/2.4) - .055)) for value in rgb)
        draw.rectangle((centre * 1024 - 58, 520, centre * 1024 + 58, 1016), fill=swatch)
    sheet.save(directory / "scout_uniform.jpg", quality=92, subsampling=0)
    for role in ("scout", "fixer", "tech", "enforcer"):
        cameo = source / "UI/Resources/Kit/portraits" / ("cameo_" + role + "_normal@2x.png")
        shutil.copyfile(cameo, directory / (role + "_cameo.png"))


if __name__ == "__main__":
    import sys
    make_sheets(*map(Path, sys.argv[1:]))
