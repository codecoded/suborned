"""Build the standalone Scout study from the Harbour cast, rulebook and shared HUD art."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RECORDS = ROOT / "prototypes/airmail/game/records"
UI = RECORDS / "ui"
ICONS = ROOT / "unity/Assets/Suborned/UI/Resources/Kit/icons/singles"


def read(path):
    return json.loads(path.read_text())


def district(has_paintover):
    rulebook = read(ROOT / "contracts/rules/rulebook.json")
    plan = read(RECORDS / "harbour_plan.json")
    cast = read(RECORDS / "civic_shift.json")["cast"]
    sites = {site["name"]: site["at"] for site in plan["sites"]}
    viewpoints = {
        "gallery": sites["Exchange balcony"],
        "concourse": sites["Café overlook"],
        "cafe": sites["Café pavement tables"],
        "kiosk": {"x": -57.5, "z": -22, "level": 0},
    }
    return {
        "cast": {key: person["name"] for key, person in cast.items()},
        "watch": {
            role: rulebook["values"][ref.removeprefix("v:")]["v"]
            for role, ref in rulebook["sight"]["watch"]["reach"].items()
        },
        "earshot": rulebook["values"]["listen-reach-m"]["v"],
        "areaEarshot": 27,  # Proposed open-air listening reach, measured in three dimensions.
        "stations": {
            key: {"x": site["x"], "z": site["z"], "height": plan["heights"][site["level"]]}
            for key, site in viewpoints.items()
        },
        "paintover": has_paintover,
    }


def build(out, paintover):
    assets = out / "assets"
    assets.mkdir(parents=True, exist_ok=True)
    shutil.copytree(HERE / "plates", out / "plates", dirs_exist_ok=True)
    shared_art = {
        "jost.ttf": UI / "jost-semibold.ttf",
        "jost-regular.ttf": ROOT / "testbed/hud-style/fonts/Jost-Regular-Tab.ttf",
        "crimson.ttf": UI / "crimson-semibold-italic.ttf",
        "OFL-Jost.txt": RECORDS.parent / "arrival/OFL-Jost.txt",
        "OFL-CrimsonText.txt": UI / "OFL-CrimsonText.txt",
        "stock.webp": RECORDS.parents[1] / "author/field-paper.webp",
        "book.png": UI / "papers.png",
        "listen.png": ICONS / "listen@2x.png",
        "watch.png": ICONS / "watch@2x.png",
    }
    for name, source in shared_art.items():
        shutil.copyfile(source, assets / name)

    with Image.open(UI / "street-faces.webp") as faces:
        for index, role in enumerate(["scout", "fixer", "tech", "enforcer"]):
            face = faces.crop((index * 128, 0, (index + 1) * 128, 128))
            face.save(assets / f"{role}.webp", quality=88)
    with Image.open(UI / "handover-faces.jpg") as faces:
        for index, role in [(0, "waitress"), (4, "clerk")]:
            face = faces.crop((index * 148, 0, (index + 1) * 148, 148))
            face.save(assets / f"{role}.webp", quality=88)

    if paintover:
        with Image.open(paintover) as image:
            image.thumbnail((1440, 810))
            image.convert("RGB").save(assets / "concept.webp", quality=83, method=6)
    else:
        (assets / "concept.webp").unlink(missing_ok=True)

    with tempfile.TemporaryDirectory() as temp_dir:
        work = Path(temp_dir)
        for filename in ["view.mjs", "study.mjs"]:
            shutil.copyfile(HERE / filename, work / filename)
        (work / "district.json").write_text(json.dumps(district(bool(paintover)), ensure_ascii=False))
        subprocess.run(
            ["bun", "build", str(work / "view.mjs"), "--format=iife", "--outfile", str(out / "view.js")],
            check=True,
        )
    for filename in ["index.html", "field.css"]:
        shutil.copyfile(HERE / filename, out / filename)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--paintover", type=Path)
    args = parser.parse_args()
    build(args.output.resolve(), args.paintover)
