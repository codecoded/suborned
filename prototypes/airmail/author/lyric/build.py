"""Build the Lyric cinema, projection lantern and attached rehearsal wing at both viewing distances."""
from pathlib import Path
import argparse
from PIL import Image
from stock import make, GAME, BRASS, IVORY, CLARET, RED, NICKEL, JET, GLASS, REVUE, JUPITER
from roadkit.mesh import Part, write_glb
from frontage import blade, canopy
from light_fittings import cafe_mesh
from foyer import millwork, street_windows
from metalwork import board
from planting import trees
from salon import salon
from palace_stock import make_palace
from palace_elevations import promenade, studios
from projection_roof import roof
from light_charts import ReceiverPart, layout
import palace_stock as palace_material

def ends(p,near):
    # The sections of the street wall carry the auditorium over the public arcade.
    p.box((-6.74,2.08,-6.04),(5.05,4.16,.56),IVORY)
    p.box((8.90,2.88,4.45),(.80,5.76,3.06),IVORY)
    p.box((-6.55,.37,5.27),(2.35,.74,.55),IVORY)
    board(p,(-9.37,2.26,-5.36),1.15,1.78,'west',REVUE,near)
    board(p,(8.77,2.62,6.02),1.25,1.87,'front',JUPITER,near)
    # Slender mullions divide the two recessed strips on both the road and garden elevations.
    for z in (-4.43,-2.41,-.27,.92):
        p.box((-4.71,8.52,z),(.088,1.88,.076),BRASS)
    for x in (-2.23,.03,2.40,4.80,7.14):
        p.box((x,8.52,2.95),(.082,1.88,.11),BRASS)
    # The garden room opens onto the existing 72 cm-high terrace; its mullions sit in a stone shoe.
    p.box((1.54,.37,4.45),(14.97,.74,2.99),IVORY)
    p.box((1.54,.73,4.53),(14.97,.064,2.98),JET)
    # A real opaline lintel holds the garden entrance; it reads from the stairs at play height.
    p.box((1.63,5.01,5.72),(13.8,.26,.21),BRASS)
    p.box((1.63,4.955,5.84),(13.65,.13,.035),IVORY,signal=2)

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--leaf-source',type=Path,help='Optional original DecoKit shrub_leaves_v1_alpha.png to refresh the runtime cutout')
    cli.add_argument('--bake-light',type=Path,metavar='city.meshes',help='Rebake wall and soffit lighting against the exported city')
    args=cli.parse_args()
    if args.leaf_source:
        image=Image.open(args.leaf_source).convert('RGBA')
        image.thumbnail((384,384),Image.Resampling.LANCZOS)
        image.save(GAME/'lyric_leaves.webp', lossless=False, quality=89, method=6)
    make(); make_palace(); cafe_mesh(GAME)
    parts=[]
    for near in (True,False):
        tier='Near' if near else 'Far'
        metal=ReceiverPart('Marquee'+tier,(IVORY,CLARET,RED,JET))
        leaves=Part('CanopyLeaves'+tier)
        glass=Part('FoyerGlass'+tier)
        faces=(palace_material.STONE,palace_material.RUBY,palace_material.PLASTER,palace_material.BRONZE,
               palace_material.SHUTTER,palace_material.OPAL)
        palace=ReceiverPart('Palace'+tier,faces)
        wing=ReceiverPart('Rehearsal'+tier,faces)
        studio_glass=Part('StudioGlass'+tier)
        canopy(metal,near); blade(metal,near); ends(metal,near)
        salon(metal,near); millwork(metal,near); street_windows(metal,glass,near); trees(metal,leaves,near)
        roof(palace,glass,near); promenade(palace,glass,near); studios(wing,studio_glass,near)
        for part in (metal,glass,leaves,palace,wing,studio_glass):
            print(part.name,len(part.indices)//3,'triangles')
            parts.append(part)
    charts=layout(parts)
    if args.bake_light:
        from facade_bake import bake
        bake(args.bake_light,parts,charts,GAME/'lyric_wall_light.png')
    write_glb(GAME/'lyric_marquee.glb',parts)

if __name__=='__main__':main()
