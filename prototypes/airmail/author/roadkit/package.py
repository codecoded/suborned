"""Create the independent, runnable Godot kit without importing or shipping the rest of Handover."""
import argparse
import json
import re
import zipfile
from pathlib import Path

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('zip',type=Path)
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
'''
args.zip.parent.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(args.zip,'w',zipfile.ZIP_DEFLATED,compresslevel=7) as bundle:
    bundle.writestr('project.godot',project)
    bundle.write(here/'README.md','README.md')
    for name in sorted(needed):
        bundle.write(game/name,name)
        # Keep the curated import options where available (mip chains, compression and LODs).
        if (game/(name+'.import')).exists():bundle.write(game/(name+'.import'),name+'.import')
print(len(needed),'resources;',args.zip.stat().st_size,'bytes')
