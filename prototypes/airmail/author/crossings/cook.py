"""Repack the original Unity crossing FBXs for Godot. Run with a disposable staging directory."""
import argparse
from pathlib import Path
import shutil
import subprocess

cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("stage", type=Path)
args = cli.parse_args()
here = Path(__file__).resolve().parent
kit = here.parents[3] / "unity/Assets/Suborned/Kit"
game = here.parents[1] / "game"
output = game / "roadkit/crossings"
stage = args.stage.resolve()
stage.mkdir(parents=True, exist_ok=True)
(stage / "project.godot").write_text('config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
for category, name in [("Signals", "SignalLens"), ("Ground", "HaloRing"), ("Ground", "LightDotRow_1")]:
    for suffix in ("", "_L1"):
        shutil.copy2(kit / "Models" / category / f"DK_{name}{suffix}.fbx", stage)
for texture in ["cross_bezel_v1", "signal_atlas_v1", "signal_ring_v2"]:
    shutil.copy2(kit / "Textures" / (texture + ".png"), output)
godot = ["godot", "--headless", "--path", str(stage)]
subprocess.run(godot + ["--editor", "--import"], check=True)
subprocess.run(godot + ["--script", str(here / "bake.gd"), "--",
                        str(game / "records/harbour_plan.json"), str(output / "crossings.scn")], check=True)
