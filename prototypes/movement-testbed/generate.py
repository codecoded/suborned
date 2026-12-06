"""Generate one private FBX take using the official HY-Motion Space. Python standard library."""
import argparse
import hashlib
import json
from pathlib import Path
import tempfile
from urllib.parse import urljoin, urlsplit
from urllib.request import Request, urlopen

SPACE = "https://tencent-hy-motion-1-0.hf.space"
API = SPACE + "/gradio_api/call/generate_motion_func"
PROMPT = ("A person runs two steps forward, plants their right palm on a waist-high rail, "
          "vaults both bent legs sideways over it and lands facing forward.")


def open_url(url, payload=None):
    body = None if payload is None else json.dumps(payload).encode()
    request = Request(url, data=body, headers={"Content-Type": "application/json",
                                               "User-Agent": "SubornedMovementLab/1"})
    return urlopen(request, timeout=210)


def result(event_id):
    event = ""
    with open_url(f"{API}/{event_id}") as stream:
        for raw in stream:
            line = raw.decode().strip()
            if line.startswith("event:"):
                event = line[6:].strip()
            elif line.startswith("data:") and event in ("complete", "error"):
                data = json.loads(line[5:])
                if event == "error":
                    raise RuntimeError(f"HY-Motion generation failed: {data}")
                return data
    raise RuntimeError("The generator closed the stream before delivering the take.")


def generate(directory, prompt, seed, seconds):
    settings = dict(prompt=prompt, seed=seed, seconds=seconds, guidance=5.0)
    record = directory / "take.json"
    target = directory / "motion.fbx"
    if record.is_file() and target.is_file():
        previous = json.loads(record.read_text())
        if (previous["settings"] == settings and
                hashlib.sha256(target.read_bytes()).hexdigest() == previous["sha256"]):
            return record
    if directory.exists():
        raise ValueError(f"Choose an unused take directory: {directory}")
    directory.parent.mkdir(parents=True, exist_ok=True)
    with open_url("https://huggingface.co/api/spaces/tencent/HY-Motion-1.0") as response:
        revision = json.load(response)["sha"]
    with open_url(API, {"data": [prompt, "", str(seed), seconds, settings["guidance"]]}) as reply:
        event = json.load(reply)["event_id"]
    detail, files = result(event)
    fbx = next((f for f in files or [] if f["orig_name"].lower().endswith(".fbx")), None)
    if not fbx:
        raise RuntimeError(f"No generated FBX returned: {str(detail)[:250]}")
    url = urljoin(SPACE, fbx["url"])
    if (urlsplit(url).scheme, urlsplit(url).hostname) != ("https", urlsplit(SPACE).hostname):
        raise ValueError("Unexpected download origin")
    with open_url(url) as response:
        data = response.read()
    if not data.startswith(b"Kaydara FBX Binary") or (fbx.get("size") and len(data) != fbx["size"]):
        raise ValueError("Incomplete or invalid generated FBX")
    run = dict(provider="Tencent HY-Motion 1.0", space=SPACE, space_revision=revision,
               event=event, settings=settings, sha256=hashlib.sha256(data).hexdigest())
    with tempfile.TemporaryDirectory(dir=directory.parent) as temp:
        ready = Path(temp) / "take"
        ready.mkdir()
        (ready / target.name).write_bytes(data)
        (ready / record.name).write_text(json.dumps(run, indent=2) + "\n")
        ready.rename(directory)
    return record


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--prompt", default=PROMPT)
    parser.add_argument("--seed", type=int, default=17)
    parser.add_argument("--seconds", type=float, default=3.0)
    args = parser.parse_args()
    if not 0.5 <= args.seconds <= 12:
        parser.error("Duration must be between 0.5 and 12 seconds.")
    print(generate(args.directory, args.prompt, args.seed, args.seconds))
