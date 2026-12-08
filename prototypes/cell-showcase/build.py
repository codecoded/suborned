"""Build an isolated Godot Web export from the four shipping Handover operatives."""
import argparse
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
from PIL import Image
from motion.fit import bake, TAKES
from motion.check import verify_actions
from motion.docket_elbows import fit_elbows
from docket_stock import dispatch_assets

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "prototypes/airmail/game"
AUTHOR = GAME.parent / "author"
CATALOG = json.loads((HERE / "moves.json").read_text())


def gltf(path):
    with path.open("rb") as stream:
        header = stream.read(20)
        return json.loads(stream.read(struct.unpack_from("<I", header, 12)[0]))


def stage(project,captures):
    project.mkdir()
    visited = set()

    def copy(name):
        if name in visited:
            return
        visited.add(name)
        source = GAME / name
        target = project / name
        target.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(source, target)
        importer = source.with_name(source.name + ".import")
        if importer.is_file():
            shutil.copyfile(importer, target.with_name(target.name + ".import"))
        if name.endswith(".glb"):
            for image in gltf(source).get("images", []):
                if "uri" in image:
                    copy(str(Path(name).parent / image["uri"]))
        elif source.suffix in {".gd", ".tres", ".gdshader", ".gdshaderinc"}:
            for ref in re.findall(r'"res://([^"]+)"', source.read_text()):
                copy(ref)

    common = [entry[0] for _, moves in CATALOG["groups"] for entry in moves if entry[0] != "special"]
    lengths = {}
    for role, (special, _) in zip(CATALOG["roles"], CATALOG["specials"], strict=True):
        name = f"assets/{role.lower()}.glb"
        copy(name)
        expected = set(common + [special])
        studies = set(TAKES) | {"walk_fire", "run_fire"}
        shipping = {a["name"] for a in gltf(GAME / name)["animations"]}
        if expected - studies != shipping:
            raise ValueError(f"{role}: catalogue and shipping clips differ: {(expected - studies) ^ shipping}")
        bake(project / name,role,captures)
        verify_actions(project / name,role)
        doc = gltf(project / name)
        durations = {clip["name"]: max(doc["accessors"][s["input"]]["max"][0] for s in clip["samplers"])
                     for clip in doc["animations"]}
        if expected != set(durations):
            raise ValueError(f"{role}: showcase clips differ: {expected ^ set(durations)}")
        lengths[role] = durations
    for name in ("cell_gaits.json", "cell_rules.json", "harbour_floor_light.json", "operative_motion.gd", "scout_receiver.gd", "stair_feet.gd",
                 "records_control.glb", "records_control.tres", "records_service.gd", "cafe_terrace.glb", "combat/presentation.gd"):
        copy("records/" + name)
    for name in ("contacts.json", "review_car.glb"):
        shutil.copyfile(HERE / "motion" / name, project / name)
    dispatch_assets(HERE,GAME,project,copy,captures)
    shutil.copyfile(AUTHOR / "operatives/motion_review.gd", project / "review.gd")
    for name in ("showcase.gd", "fixtures.gd", "action_props.gd", "review.tscn", "project.godot", "moves.json", "stage_floor.gdshader"):
        shutil.copyfile(HERE / name, project / name)
    with Image.open(GAME / "assets/paving_course.jpg") as courses:
        w,h = courses.size
        courses.crop((0,0,w//2,h//2)).save(project / "review_pavers.jpg",quality=91)
    return lengths


def publish_film(output, film, stem, player, title, description, stage_url, aspect, poster_time):
    if film.resolve()!=(output/(stem+".mp4")).resolve():
        shutil.copyfile(film,output/(stem+".mp4"))
    shell=(HERE/"action-film.html").read_text()
    for token,value in (("TITLE",title),("DESCRIPTION",description),("STEM",stem),("STAGE",stage_url),("ASPECT",aspect)):
        shell=shell.replace("__"+token+"__",value)
    (output/player).write_text(shell)
    subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-y","-ss",str(poster_time),"-i",str(film),
                    "-frames:v","1","-q:v","4",str(output/(stem+".jpg"))],check=True)


def publish_docket(output, film=None, hands_film=None):
    page=(HERE/"docket.html").read_text()
    links=[]
    if film:
        publish_film(output,film,"blue-docket","docket-film.html","The blue docket",
                     "A blue dispatch docket passes from Kjersti through Cyril to Lukac","docket.html","4/5",5.8)
        # Keep the entire following take, including both releases, the carry and the turn.
        subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-y","-ss","21.5","-i",str(film),
                        "-an","-c:v","libx264","-crf","18","-pix_fmt","yuv420p","-movflags","+faststart",
                        str(output/"blue-docket-handoffs.mp4")],check=True)
        links.extend(['<a href="docket-film.html">Watch the phone film</a>',
                      '<a href="blue-docket-handoffs.mp4">Continuous close view · 22s</a>'])
    if hands_film:
        publish_film(output,hands_film,"blue-docket-hands","docket-hands.html","Hands close-up",
                     "The signature, the handoffs and the call to Records","docket.html#camera=hands","4/5",6.42)
        links.append('<a href="docket-hands.html">Hands close-up · 22s</a>')
    (output/"docket.html").write_text(page.replace("<!--DOCKET_FILM-->","".join(links)))


def build(output, template, motion_library, film, docket_film=None, hands_film=None):
    output.mkdir(parents=True, exist_ok=True)
    old_manifest = output / "asset-map.json"
    previous = json.loads(old_manifest.read_text()) if old_manifest.is_file() else {}
    with tempfile.TemporaryDirectory(prefix="cell-showcase-", dir=output.parent) as work:
        work = Path(work)
        project, export, packed = work / "project", work / "export", work / "packed"
        blender = shutil.which("blender") or "/Applications/Blender.app/Contents/MacOS/Blender"
        if not Path(blender).is_file() or not motion_library.is_dir():
            raise FileNotFoundError("The movement studies need Blender and the local Mixamo FBX library. Set --motion-library to its directory.")
        captures = work / "performances.npz"
        subprocess.run([blender,"-b","-noaudio","--python-exit-code","1","-P",str(HERE/"motion/extract.py"),
                        "--",str(motion_library.resolve()),str(captures)],check=True)
        lengths = stage(project,captures)
        preset = (HERE / "export_presets.cfg").read_text()
        if template:
            preset += 'custom_template/release=' + json.dumps(str(template.resolve(strict=True))) + '\n'
        (project / "export_presets.cfg").write_text(preset)
        export.mkdir()
        engine = ["godot", "--headless", "--audio-driver", "Dummy", "--path", str(project)]
        subprocess.run(engine + ["--editor", "--import"], check=True)
        fit_elbows(project,engine,work/"elbows.bin")
        checked = subprocess.run(engine + ["--", "--showcase-test"], capture_output=True, text=True, timeout=90)
        if checked.returncode or "SHOWCASE TEST PASS" not in checked.stdout or "SCRIPT ERROR" in checked.stderr:
            raise RuntimeError(checked.stdout + checked.stderr)
        print(checked.stdout, end="")
        docket = subprocess.run(engine + ["res://docket/stage.tscn","--","--docket-test"],
                                capture_output=True,text=True,timeout=45)
        if docket.returncode or "DOCKET PASS" not in docket.stdout or "SCRIPT ERROR" in docket.stderr:
            raise RuntimeError(docket.stdout + docket.stderr)
        print(docket.stdout,end="")
        samples=work/"arm-clearance"
        samples.mkdir()
        subprocess.run(engine+["--script",str(HERE/"motion/sample_docket_skin.gd"),"--",str(samples)],check=True,timeout=45)
        subprocess.run([blender,"-b","-noaudio","--python-exit-code","1","-P",str(HERE/"motion/check_docket_skin.py"),
                        "--",str(samples)],check=True,timeout=120)
        subprocess.run(engine + ["--export-release", "Web", str(export / "index.html")], check=True)
        subprocess.run(["python3", str(AUTHOR / "office_web.py"), str(export), str(packed)], check=True)
        # Reuse the game's streaming decompressor and native web template. Only the
        # showcase shell, its art and its engine assets belong on this website.
        for pattern in ("index.js", "index.*.gz.bin", "*.worklet.js", "index.icon.png", "asset-map.json", "_headers"):
            for file in packed.glob(pattern):
                shutil.copyfile(file, output / file.name)
        files = json.loads((packed / "asset-map.json").read_text())
        raw = (export / "index.html").read_text()
        config = json.loads(re.search(r'const GODOT_CONFIG\s*=\s*(\{[^\n]+\});', raw)[1])
        child = (HERE / "stage.html").read_text().replace("__CONFIG__", json.dumps(config))
        (output / "stage.html").write_text(child)
        inventory = dict(CATALOG, lengths=lengths, revision=files["index.pck"]["sha256"][:10])
        html = (HERE / "index.html").read_text().replace("__CATALOG__", json.dumps(inventory))
        if film:
            publish_film(output,film,"cell-actions","action-film.html","Cell in motion",
                         "The four operatives firing on the move, driving, sitting and taking cover",
                         "./#role=fixer&amp;move=enter_car&amp;sequence=1","4/5",3.9)
            html=html.replace("<!--ACTION_FILM-->",'<a href="action-film.html">Watch the action film</a>')
        publish_docket(output,docket_film,hands_film)
        (output / "index.html").write_text(html)
        for name in ("style.css", "responsive.css", "controls.js", "notes.js", "docket.js"):
            shutil.copyfile(HERE / name, output / name)
        for name in ("wordmark.png", "OFL-Jost.txt"):
            shutil.copyfile(GAME / "arrival" / name, output / name)
        shutil.copyfile(GAME / "records/ui/jost-semibold.ttf", output / "jost.ttf")
        shutil.copyfile(ROOT / "testbed/hud-style/fonts/Jost-Regular-Tab.ttf", output / "jost-regular.ttf")
        for role in CATALOG["roles"]:
            name = f"{role.lower()}_cameo.png"
            shutil.copyfile(GAME / "assets" / name, output / name)
        legal = ("Locomotion uses Carnegie Mellon University Graphics Lab motion capture, supported by NSF "
                 "EIA-0196217. BVH conversion by Bruce Hahne. Stair ascent and descent use take 113_20. "
                 "The cell use Adobe Mixamo’s Standard Walk. Fixer plays the original take on her v158 rig. "
                 "Watch uses one glance from Adobe Mixamo’s Unarmed Idle Looking Ver. 2. "
                 "The car, chair and cover studies use Adobe Mixamo’s Entering Car, Driving, Exiting Car, "
                 "Stand To Sit, Sitting Idle, Sit To Stand, Taking Cover, Taking Cover Idle, Stand To Cover, "
                 "Cover Idle and Cover To Stand. The dispatch workers turn using Adobe Mixamo’s Standing Turn Left 90.\n")
        (output / "motion-credits.txt").write_text(legal)
        # The static host caches the hashed bytes; shell and sibling modules advance together.
        with (output / "_headers").open("a") as headers:
            for route in ("stage.html", "controls.js", "notes.js", "style.css", "responsive.css", "docket.html", "docket.js"):
                headers.write(f"/{route}\n  Cache-Control: no-cache\n")
        current_parts = {part for asset in files.values() for part in asset["files"]}
        for asset in previous.values():
            for part in asset["files"]:
                if part not in current_parts and re.fullmatch(r"index\.(pck|wasm)\.[a-f0-9]{14}\.\d+\.gz\.bin",part):
                    (output / part).unlink(missing_ok=True)
        print(f"{sum(len(v) for v in lengths.values())} character clips; {sum(f['gzipBytes'] for f in files.values())/1e6:.1f} MB compressed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--web-template", type=Path, help="Matching Godot web_nothreads_release.zip")
    parser.add_argument("--motion-library",type=Path,default=Path.home()/"Projects/Tools/Anim/mixamo_library",
                        help="Directory containing the named Mixamo FBX takes used by the showcase")
    parser.add_argument("--film",type=Path,help="Include the recorded cell-action MP4 and its native phone player (requires ffmpeg)")
    parser.add_argument("--docket-film",type=Path,help="Include the rendered blue-docket MP4 and phone player")
    parser.add_argument("--hands-film",type=Path,help="Include the continuous wrist close-up and phone player")
    args = parser.parse_args()
    build(args.output.resolve(), args.web_template, args.motion_library, args.film, args.docket_film, args.hands_film)
