"""Measure a changed script on warm imports through first game update, with editors launched headlessly."""
import argparse
import json
from pathlib import Path
import subprocess
import time
import tempfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument("root", type=Path, help="Scratch directory containing fresh copies of unity/ and godot/")
p.add_argument("--unity", required=True)
p.add_argument("--godot", default="godot")
a = p.parse_args()
root = a.root.resolve()
results = []
with tempfile.TemporaryDirectory() as temp:
    temp = Path(temp)
    for i, engine in enumerate(("godot", "unity", "unity", "godot", "godot", "unity")):
        scene = root / engine
        source = scene / ("Assets/CityBench.cs" if engine == "unity" else "city.gd")
        original = source.read_bytes()
        ready = temp / f"ready{i}"
        log = root / f"{engine}-iteration-{i}.log"
        if engine == "unity":
            cmd = [a.unity, "-batchmode", "-nographics", "-projectPath", str(scene), "-executeMethod", "BenchBuild.Play", "-logFile", str(log), "-cityReady", str(ready)]
            comment = "//"
        else:
            cmd = [a.godot, "--headless", "--path", str(scene), "--", "-cityReady", str(ready)]
            comment = "#"
        try:
            with log.open("ab") as out:
                start = time.perf_counter()
                source.write_bytes(original + f"\n{comment} iteration {i}\n".encode())
                with subprocess.Popen(cmd, stdout=out, stderr=out) as child:
                    while not ready.exists() and child.poll() is None and time.perf_counter() - start < 110:
                        time.sleep(0.01)
                    elapsed = time.perf_counter() - start
                    if not ready.exists():
                        child.terminate()
                        raise RuntimeError(f"No first game update in {engine}, see {log}")
                    child.wait(25)
                results.append({"engine": engine, "seconds": round(elapsed, 3)})
                print(engine, results[-1]["seconds"], flush=True)
        finally:
            source.write_bytes(original)
(root / "iteration.json").write_text(json.dumps(results, indent=2))
