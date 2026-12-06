"""Build the standalone Scout study from the Harbour cast, rulebook and shared HUD art."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
from PIL import Image

from handover import district

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RECORDS = ROOT / "prototypes/airmail/game/records"
UI = RECORDS / "ui"


def build(out, paintover):
    assets = out / "assets"
    assets.mkdir(parents=True, exist_ok=True)
    plates = out / "plates"
    plates.mkdir(exist_ok=True)
    for camera in ("gallery", "cafe", "bay", "records"):
        shutil.copyfile(HERE / "plates" / f"{camera}.webp", plates / f"{camera}.webp")
    shared_art = {
        "jost.ttf": UI / "jost-semibold.ttf",
        "jost-regular.ttf": ROOT / "testbed/hud-style/fonts/Jost-Regular-Tab.ttf",
        "OFL-Jost.txt": RECORDS.parent / "arrival/OFL-Jost.txt",
    }
    for name, source in shared_art.items():
        shutil.copyfile(source, assets / name)

    with Image.open(UI / "street-faces.webp") as faces:
        for index, role in enumerate(["scout", "fixer", "tech", "enforcer"]):
            face = faces.crop((index * 128, 0, (index + 1) * 128, 128))
            face.save(assets / f"{role}.webp", quality=88)
    with Image.open(UI / "contact-portraits.webp") as faces:
        for index, role in [(0, "waitress"), (2, "driver")]:
            x, y = (index % 3) * 360, (index // 3) * 360
            face = faces.crop((x, y, x + 360, y + 360))
            face.save(assets / f"{role}.webp", quality=88)

    if paintover:
        with Image.open(paintover) as image:
            image.thumbnail((1440, 810))
            image.convert("RGB").save(assets / "concept.webp", quality=83, method=6)
    else:
        (assets / "concept.webp").unlink(missing_ok=True)

    with tempfile.TemporaryDirectory() as temp_dir:
        work = Path(temp_dir)
        for filename in ["view.mjs", "study.mjs", "journal.mjs", "opportunities.mjs", "field-kit.mjs", "field-display.mjs"]:
            shutil.copyfile(HERE / filename, work / filename)
        (work / "district.json").write_text(json.dumps(district(bool(paintover)), ensure_ascii=False))
        subprocess.run(
            ["bun", "build", "./view.mjs", "--root", ".", "--format=iife", "--outfile", str(out / "view.js")],
            cwd=work, check=True,
        )
    for filename in ["index.html", "field.css", "journal.css", "drone.css"]:
        shutil.copyfile(HERE / filename, out / filename)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--paintover", type=Path)
    args = parser.parse_args()
    build(args.output.resolve(), args.paintover)
