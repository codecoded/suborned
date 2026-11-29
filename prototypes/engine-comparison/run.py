"""Run the two native macOS release players sequentially and check workload/viewport parity."""
import argparse
import json
import math
import platform
import plistlib
import statistics
import subprocess
from pathlib import Path

SCENES = {"district": (49, 128, 4096, 0), "dense": (169, 512, 32768, 0), "crossing": (49, 512, 65536, 5)}


def expected_checksum(n):
    contacts = [(i * 13 + 11) & 1023 for i in range(n)]
    for tick in range(60):
        for i in range(tick % 16, n, 16):
            contacts[i] = (contacts[i] + contacts[(i * 37 + 17) & (n - 1)] + 7) & 1023
    return sum(contacts)


def app_binary(path):
    with (path / "Contents/Info.plist").open("rb") as f:
        exe = plistlib.load(f)["CFBundleExecutable"]
    return path / "Contents/MacOS" / exe


def run(app, engine, case, output, shot=None, measure_memory=False):
    log = output.with_suffix(".log")
    flags = ["-cityCase", case, "-cityOutput", str(output)]
    if shot:
        flags += ["-cityShot", str(shot)]
    cmd = [app_binary(app)]
    if engine == "unity":
        cmd += ["-screen-width", "1280", "-screen-height", "720", "-screen-fullscreen", "0", "-logFile", str(log)]
    else:
        cmd += ["--resolution", "1280x720", "--disable-vsync", "--audio-driver", "Dummy", "--"]
    memory = output.with_suffix(".time")
    if measure_memory:
        cmd = ["/usr/bin/time", "-l", "-o", str(memory), *cmd]
    with log.open("ab") as stream:
        subprocess.run(cmd + flags, stdout=stream, stderr=stream, timeout=120, check=True)
    data = json.loads(output.read_text())
    if measure_memory:
        peak, = [line.split()[0] for line in memory.read_text().splitlines() if "peak memory footprint" in line]
        data["peakBytes"] = int(peak)
    actual = tuple(data[k] for k in ("blockCount", "localPeople", "residents", "pageTurns"))
    assert actual == SCENES[case], (output, actual)
    assert data["checksum"] == expected_checksum(data["residents"]), output
    assert (data["width"], data["height"], data["instancing"], data["blockTriangles"], data["personTriangles"]) == (1280, 720, True, 1706, 1500), output
    assert "metal" in data["api"].lower() and "apple" in data["device"].lower(), data["device"]
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("unity", type=Path)
    parser.add_argument("godot", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--footprints", action="store_true", help="Run a separate paired peak process footprint pass")
    args = parser.parse_args()
    dest = args.out.resolve()
    dest.mkdir(parents=True, exist_ok=True)
    apps = {"unity": args.unity.resolve(), "godot": args.godot.resolve()}
    results = {"machine": platform.machine(), "runs": []}
    if args.footprints:
        for repeat in range(2):
            for case in SCENES:
                for engine in (("unity","godot") if repeat == 0 else ("godot","unity")):
                    output = dest / f"{engine}-{case}-memory-{repeat}.json"
                    d = run(apps[engine], engine, case, output, measure_memory=True)
                    results["runs"].append({"scenario":case, "engine":engine, "repeat":repeat+1, "peakBytes":d["peakBytes"]})
                    print(engine, case, round(d["peakBytes"] / 1048576, 2), "MiB", flush=True)
        (dest / "footprints.json").write_text(json.dumps(results, indent=2) + "\n")
        return
    for engine, app in apps.items():
        data = run(app, engine, "district", dest / f"{engine}-visual.json", dest / f"{engine}.png")
        print(engine, data["engine"], data["device"], flush=True)
    for r in range(3):
        for case in list(SCENES)[r:] + list(SCENES)[:r]:
            for engine in (("unity", "godot") if (r + list(SCENES).index(case)) % 2 == 0 else ("godot", "unity")):
                out = dest / f"{engine}-{case}-{r}.json"
                data = run(apps[engine], engine, case, out)
                samples = data.pop("frameMs")
                for field in ("gpu", "step"):
                    values = sorted(x for x in data.pop(field + "Ms") if x > 0)
                    data[field + "Samples"] = len(values)
                    data[field + "P95"] = values[math.ceil(.95 * len(values)) - 1] if values else None
                assert len(samples) == 300 and min(samples) > 0
                sorted_ms = sorted(samples)
                p95 = sorted_ms[math.ceil(0.95 * len(samples)) - 1]
                # Interval f -> f+1 includes work issued on frame f. First sampled f = 60.
                paging = [samples[f - 60] for f in data["pagingFrames"] if 60 <= f < 360]
                results["runs"].append(dict(data, repeat=r + 1, p50=statistics.median(samples), p95=p95, fps=1000/statistics.mean(samples),
                                            worst=max(samples), over20=sum(v > 20 for v in samples), over33=sum(v > 1000 / 30 for v in samples),
                                            pageMs=paging))
                print(engine, case, r + 1, round(p95, 2), flush=True)
                (dest / "measurements.json").write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()
