"""Create the independent, runnable Godot kit without importing or shipping the rest of Handover."""
import argparse
import json
import re
import zipfile
from pathlib import Path

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('zip',type=Path)
parser.add_argument('--traction-source',type=Path,help='Editable running-gear Blender source')
args=parser.parse_args()
here=Path(__file__).resolve().parent
game=here.parents[1]/'game'
needed=set()
def add(name):
    if name in needed:return
    src=game/name
    if not src.is_file():raise FileNotFoundError(src)
    needed.add(name)
    if src.suffix in ['.gd','.tscn','.gdshader']:
        for ref in re.findall(r'"res://([^"]+)"',src.read_text()):add(ref)
add('roadkit/workshop.tscn')
add('roadkit/modules/catalogue.json')
project='''config_version=5
[application]
config/name="Harbour road workshop"
run/main_scene="res://roadkit/workshop.tscn"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
[rendering]
renderer/rendering_method="gl_compatibility"
textures/vram_compression/import_s3tc_bptc=true
textures/vram_compression/import_etc2_astc=true
'''
args.zip.parent.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(args.zip,'w',zipfile.ZIP_DEFLATED,compresslevel=7) as bundle:
    bundle.writestr('project.godot',project)
    bundle.write(here/'README.md','README.md')
    bundle.writestr('design/.gdignore','')
    for name in ('README.md','traction.py','source.py','traction-options.jpg','traction-sections.jpg'):
        bundle.write(here/'atomic'/name,'design/traction/'+name)
    if args.traction_source: bundle.write(args.traction_source,'design/traction/Harbour-Traction.blend')
    for name in sorted(needed):
        bundle.write(game/name,name)
        # Keep the curated import options where available (mip chains, compression and LODs).
        options=game/(name+'.import')
        if options.exists():
            source=options.read_text()
            header='\n'.join(line for line in source.split('[deps]')[0].splitlines() if line.startswith(('importer=','importer_version=','type=','uid=')))
            bundle.writestr(name+'.import','[remap]\n'+header+'\n\n[params]'+source.partition('[params]')[2])
print(len(needed),'resources;',args.zip.stat().st_size,'bytes')
