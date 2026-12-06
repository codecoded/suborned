"""Stage the independent Records Office player while leaving the Parcel Court entry point available."""
import argparse
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess

cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("work", type=Path)
cli.add_argument("--web-template", type=Path)
args = cli.parse_args()
source = Path(__file__).resolve().parents[1] / "game"
project = args.work.resolve()
if project == source or project.is_relative_to(source):
    raise SystemExit("Stage the player outside the source project")
project.mkdir(parents=True, exist_ok=True)
try:
    revision = subprocess.check_output(["git","-C",str(source),"rev-parse","--short=8","HEAD"],
                                       text=True,stderr=subprocess.DEVNULL).strip()
except (OSError,subprocess.CalledProcessError):
    revision = "1.0"
(project/"project.godot").write_text('''config_version=5
[application]
config/name="The Suborned - The Handover"
config/use_custom_user_dir=true
config/custom_user_dir_name="Suborned Civic Records"
config/version="REVISION"
boot_splash/bg_color=Color(0.043,0.086,0.082,1)
boot_splash/show_image=false
run/main_scene="res://arrival/loader.tscn"
run/main_scene.web="res://arrival/web_start.tscn"
config/features=PackedStringArray("4.7","GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/dpi/allow_hidpi=false
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.macos.arm64="mobile"
rendering_device/driver.macos="metal"
textures/vram_compression/import_etc2_astc=true
textures/vram_compression/import_s3tc_bptc=true
lights_and_shadows/directional_shadow/size=2048
'''.replace("REVISION",revision))
# GDScript preloads inside scripts need explicit selection in a scenes-only export.
# Collect the transitive art/script dependencies so the separate Parcel Court assets stay out of the player.
needed = set()
eager_deps = {}
def collect(name):
    if name in needed:
        return
    path = source / name
    if not path.is_file():
        raise FileNotFoundError(path)
    needed.add(name)
    if path.suffix in (".tres", ".tscn", ".gd", ".gdshader", ".gdshaderinc"):
        text = path.read_text()
        refs = re.findall(r'"res://([^"]+)"', text)
        # Keep review-only or deliberately lazy load() calls out of the opening.
        eager_deps[name] = re.findall(r'\bpreload\s*\(\s*"res://([^"]+)"', text) if path.suffix == ".gd" else refs
        for ref in refs:
            collect(ref)
    elif path.suffix == ".glb":
        with path.open("rb") as stream:
            header = stream.read(20)
            data = json.loads(stream.read(struct.unpack_from("<I",header,12)[0]))
        for img in data.get("images",[]):
            if "uri" in img:
                ref = str(Path(name).parent / img["uri"])
                eager_deps.setdefault(name, []).append(ref)
                collect(ref)
collect("records/office.tscn")
collect("arrival/web_start.tscn")
collect("arrival/OFL-Jost.txt")
collect("records/ui/OFL-CrimsonText.txt")
web_resources = sorted(needed)
collect("arrival/loader.tscn")
for name in needed:
    dest = project / name
    dest.parent.mkdir(parents=True, exist_ok=True)
    for suffix in ("", ".import", ".uid"):
        original = source / (name + suffix)
        if not original.is_file():
            continue
        target = project / (name + suffix)
        if suffix != ".import":
            shutil.copy2(original,target)
            continue
        # Remaps before [params] belong to the import on this machine. Preserve
        # them on a second staging pass, including the actual GPU codec and files.
        settings = original.read_text()
        if original.suffixes[-2] in (".png",".jpg"):
            settings = settings.replace("compress/high_quality=true","compress/high_quality=false")
        if target.is_file() and "[params]" in settings:
            settings = target.read_text().partition("[params]")[0]+"[params]"+settings.partition("[params]")[2]
        if not target.is_file() or target.read_text() != settings:
            target.write_text(settings)
# Hold the existing resource dependencies in their load order and let the Web
# entry open them over several browser frames. Godot reuses these same resources
# when it loads the mission. The native loader already uses a background thread.
opening = []
seen = set()
def add_opening(name):
    if name in seen:
        return
    seen.add(name)
    for ref in eager_deps.get(name, []):
        add_opening(ref)
    if Path(name).suffix in {".glb", ".scn", ".tres", ".png", ".jpg", ".webp", ".ogg", ".wav", ".ttf"}:
        opening.append(json.dumps("res://" + name))
add_opening("records/office.tscn")
web_entry = project / "arrival/web_start.tscn"
with web_entry.open("a") as entry:
    entry.write("opening_assets = PackedStringArray(" + ", ".join(opening) + ")\n")
preset = '''[preset.0]
name="macOS"
platform="macOS"
runnable=true
export_filter="resources"
export_files=RESOURCES
include_filter="records/*.json,roadkit/*.json,arrival/OFL-Jost.txt,records/ui/OFL-CrimsonText.txt"
exclude_filter=""
[preset.0.options]
binary_format/architecture="universal"
application/name="The Handover"
application/bundle_identifier="games.suborned.records"
application/short_version="1.0"
application/version="1.0"
codesign/codesign=1
[preset.1]
name="Web"
platform="Web"
runnable=true
export_filter="resources"
export_files=RESOURCES
include_filter="records/*.json,roadkit/*.json,arrival/OFL-Jost.txt,records/ui/OFL-CrimsonText.txt"
exclude_filter=""
[preset.1.options]
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
progressive_web_app/enabled=false
'''
for selection in (sorted(needed),web_resources):
    preset = preset.replace("RESOURCES","PackedStringArray(" + ", ".join(json.dumps("res://"+n) for n in selection) + ")",1)
pinch_script = Path(__file__).with_name("office_web_pinch.js").read_text()
preset += 'html/head_include=' + json.dumps('<meta name="suborned-build" content="'+revision+'">\n<script>\n' + pinch_script + '</script>') + '\n'
if args.web_template:
    preset += 'custom_template/release=' + json.dumps(str(args.web_template.resolve())) + '\n'
(project/"export_presets.cfg").write_text(preset)
