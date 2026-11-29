"""Stage disposable Unity and Godot .NET players from the very same shipped sim bundle."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from xml.etree import ElementTree as ET

here = Path(__file__).resolve().parent
repo = here.parents[2]
cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("work", type=Path)
cli.add_argument("--packages", type=Path, help="directory of .nupkg files bundled with Godot .NET")
cli.add_argument("--mac-template", type=Path)
args = cli.parse_args()
work = args.work.resolve()
unity = work / "unity"
godot = work / "godot"
data = work / "data"
for path in [unity/"Assets/Editor", unity/"Assets/Plugins", unity/"Packages", unity/"ProjectSettings", godot/"lib", data]:
    path.mkdir(parents=True, exist_ok=True)
bundle = repo / "unity/Assets/StreamingAssets/sim"
meta = json.loads((bundle / "engine.json").read_text())
def verified(src, dest, sha):
    if hashlib.sha256(src.read_bytes()).hexdigest() != sha:
        raise ValueError("Shipped manifest differs for " + str(src))
    shutil.copyfile(src, dest)
for name, sha in meta["inputs"].items():
    verified(bundle/name, data/name, sha)
for dest in [unity/"Assets/Plugins", godot/"lib"]:
    verified(repo/"unity"/meta["dll"], dest/"Suborned.Sim.dll", meta["dllSha256"])
gold = next(s for s in json.loads((bundle/"headless.json").read_text())["scenarios"] if s["id"] == "N48")
(data/"n48.hash").write_text(gold["finalHash"] + "\n")
for src, dest in [("HarbourUnity.cs", unity/"Assets"), ("HarbourTrial.cs", unity/"Assets"),
                  ("HarbourBuild.cs", unity/"Assets/Editor"), ("HarbourGodot.cs", godot), ("HarbourTrial.cs", godot)]:
    shutil.copyfile(here/src, dest/src)
(unity/"Packages/manifest.json").write_text('{"dependencies":{}}\n')
shutil.copyfile(here.parent/"unity/ProjectSettings/ProjectVersion.txt", unity/"ProjectSettings/ProjectVersion.txt")
(godot/"project.godot").write_text('''config_version=5
[application]
config/name="HarbourLogic"
run/main_scene="res://Main.tscn"
config/features=PackedStringArray("4.7", "C#", "GL Compatibility")
[dotnet]
project/assembly_name="HarbourLogic"
[rendering]
renderer/rendering_method="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
''')
(godot/"Main.tscn").write_text('''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://HarbourGodot.cs" id="1"]
[node name="Trial" type="Node"]
script = ExtResource("1")
''')
(godot/"HarbourLogic.csproj").write_text('''<Project Sdk="Godot.NET.Sdk/4.7.2">
  <PropertyGroup><TargetFramework>net10.0</TargetFramework><EnableDynamicLoading>true</EnableDynamicLoading></PropertyGroup>
  <ItemGroup><Reference Include="Suborned.Sim"><HintPath>lib/Suborned.Sim.dll</HintPath></Reference></ItemGroup>
</Project>\n''')
if not (godot/"HarbourLogic.sln").exists():
    subprocess.run(["dotnet", "new", "sln", "--name", "HarbourLogic", "--format", "sln"], cwd=godot, check=True)
    subprocess.run(["dotnet", "sln", "HarbourLogic.sln", "add", "HarbourLogic.csproj"], cwd=godot, check=True)
if args.packages:
    config = ET.Element("configuration")
    sources = ET.SubElement(config, "packageSources")
    ET.SubElement(sources, "clear")
    ET.SubElement(sources, "add", key="Godot", value=str(args.packages.resolve()))
    ET.SubElement(sources, "add", key="NuGet", value="https://api.nuget.org/v3/index.json")
    ET.ElementTree(config).write(godot/"NuGet.Config", encoding="utf-8")
preset = (here.parent/"godot/export_presets.cfg").read_text().replace('include_filter="city.bytes"', 'include_filter=""')
preset = preset.replace("Suborned City Test", "Harbour Logic").replace("games.suborned.city-test", "games.suborned.harbour-logic")
if args.mac_template:
    for mode in ("debug", "release"):
        preset += "custom_template/" + mode + "=" + json.dumps(str(args.mac_template.resolve())) + "\n"
(godot/"export_presets.cfg").write_text(preset)
