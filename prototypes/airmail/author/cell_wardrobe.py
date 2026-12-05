"""Pack the Scout and Tech wardrobes into one surface per rig and copy the cell cameos."""

from pathlib import Path

# Pixel rectangles from the top left of each 1K sheet. The Scout's shoes share the
# head's colour and relief in Unity, but have their own rubber-and-leather mask.
SCOUT_TILES = {"scout_body": (0,0,512), "scout_part3": (512,0,512),
               "scout_part4": (0,512,512), "scout_part5": (516,516,224)}
TECH_TILES = {"tech_body": (0,0,864), "tech_visor": (864,0,160)}
LEATHER = {"scout_part1": (0.625, (0.1428, 0.1559, 0.1601)),
           "scout_part2": (0.75, (0.0932, 0.1061, 0.1121)),
           "scout_part6": (0.875, (0.1284, 0.1428, 0.1517))}


def atlas_uv(uv, rect, margin):
    x,y,size=rect
    u,v=uv
    inner=size-2*margin
    return ((x+margin+min(1.,max(0.,u))*inner)/1024,
            1.-(y+margin+(1.-min(1.,max(0.,v)))*inner)/1024)


def join_parts(parts):
    import bpy
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts: ob.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    return parts[0]


def scout_body(objects):
    parts=sorted((ob for ob in objects if ob.type=="MESH" and ob.name.endswith("LOD0")),key=lambda ob:ob.name)
    for ob in parts:
        mesh=ob.data
        layer=mesh.uv_layers.active or mesh.uv_layers.new()
        layer.name="Uniform"
        for face in mesh.polygons:
            name=mesh.materials[face.material_index].name
            for index in face.loop_indices:
                uv=layer.data[index]
                uv.uv=atlas_uv(uv.uv,SCOUT_TILES[name],2) if name in SCOUT_TILES else (LEATHER[name][0],.25)
            face.material_index=0
        mesh.materials.clear()
    return join_parts(parts)


def tech_body(objects):
    parts=[next(o for o in objects if o.name==name) for name in ("tech_LOD0","prop_visor")]
    for ob,slot in zip(parts,TECH_TILES):
        if ob.data.shape_keys: ob.shape_key_clear()
        for loop in ob.data.uv_layers.active.data:
            loop.uv=atlas_uv(loop.uv,TECH_TILES[slot],3)
    return join_parts(parts)


def make_sheets(repo, directory):
    from PIL import Image, ImageDraw
    import shutil
    directory.mkdir(exist_ok=True, parents=True)
    source = repo / "unity/Assets/Suborned"
    sheet = Image.new("RGB", (1024, 1024))
    draw = ImageDraw.Draw(sheet)
    for centre, rgb in LEATHER.values():
        swatch = tuple(round(255 * (1.055 * value ** (1/2.4) - .055)) for value in rgb)
        draw.rectangle((centre * 1024 - 58, 520, centre * 1024 + 58, 1016), fill=swatch)
    for figure,tiles,margin,target,filename in [
        ("scout",SCOUT_TILES,2,sheet,"scout_uniform.jpg"),
        ("tech",TECH_TILES,3,Image.new("RGB",(1024,1024)),"tech_workwear.jpg"),
    ]:
        for slot,(x,y,size) in tiles.items():
            colour="scout_part4" if slot=="scout_part5" else slot
            fabrics=source/"People/Figures"/figure/"Textures"
            path=next(p for p in fabrics.glob(colour+"_albedo.*") if p.suffix in (".jpg",".png"))
            with Image.open(path) as src:
                tile=src.convert("RGB").resize((size-2*margin,)*2,Image.Resampling.LANCZOS)
            target.paste(tile.resize((size,size)),(x,y))
            target.paste(tile,(x+margin,y+margin))
        target.save(directory/filename,quality=93 if figure=="tech" else 92,subsampling=0)
    for role in ("scout", "fixer", "tech", "enforcer"):
        cameo = source / "UI/Resources/Kit/portraits" / ("cameo_" + role + "_normal@2x.png")
        shutil.copyfile(cameo, directory / (role + "_cameo.png"))


if __name__ == "__main__":
    import sys
    make_sheets(*map(Path, sys.argv[1:]))
