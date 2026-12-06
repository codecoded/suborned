"""Translate the Unity Harbour plan and Handover block into the Records player's metre frame."""

import json
import math
from pathlib import Path

root = Path(__file__).resolve().parents[3]
source = root / "contracts/world"
game = root / "prototypes/airmail/game/records"
district = json.loads((source / "harbour-district.plan.json").read_text())
block = json.loads((source / "civic-block.json").read_text())
mission = json.loads((root / "contracts/missions/handover/mission.json").read_text())
frame = district["civic"]["blockToPlan"]


def local(at):
    return [round(at[0] - 64, 3), round(-at[1] - 44, 3)]


def from_plan(at):
    dx, dy = (at[i] - frame["origin"][i] for i in range(2))
    return local([dx * axis[0] + dy * axis[1] for axis in (frame["x"], frame["y"])])


def rect(box):
    left, right, bottom, top = box
    return [*local((left, top)), right - left, top - bottom]


def centre(poly):
    return [(min(p[i] for p in poly) + max(p[i] for p in poly)) / 2 for i in range(2)]


dest = {p["name"]: local(p["at"]) for p in mission["destinations"]}
points = {p["id"]: local(p["at"]) for p in mission["points"]}
objects = {p["id"]: p for p in block["objects"] + block["structures"]}
dressing = block["dressing"]
plots = {key: rect(box) for key, box in district["civic"]["blocks"].items()}
tables = [local(t["at"]) for t in dressing["parasols"]["on"]]
lamps = [local(t["at"]) for t in dressing["lamps"]["at"] if "mast" not in t]
plants = [local(t["at"]) for t in dressing["cypress"]["at"]]
troughs = [
    local(t["at"]) for r in dressing["planterRuns"]["runs"] for t in r["modules"]
]
beds = [
    [local(vertex) for vertex in obj["polygon"]]
    for obj in block["objects"]
    if obj["kind"] == "planter" and not obj["id"].startswith("cafe-palm")
]
pieces = {
    "monument": "CrownMonument",
    "sphere": "Planetarium",
    "skylon": "Skylon",
    "skyport-tower": "Skyport",
    "liner-berth": "LinerBerth",
    "disc-west": "GateDisc",
    "disc-east": "GateDisc",
    "space-hq": "CrownTerminal",
    "ocean-liner": "OceanLiner",
}
flags = [
    {
        "id": l["id"],
        "name": l["name"],
        "mesh": pieces[l["id"]],
        "at": from_plan(l["c"]),
        "height": l.get("top", l.get("height")),
        "yaw": l.get("yawDeg", 0),
    }
    for l in district["landmarks"] + district["signatures"]
    if l["id"] in pieces
]
arch = next(l["gateway"] for l in district["landmarks"] if "gateway" in l)
flags.append(
    {
        "id": "crown-arch",
        "name": arch["name"],
        "mesh": "AvenueArch",
        "at": from_plan(arch["c"]),
        "height": arch["top"],
        "yaw": 90,
    }
)
# Plan directions are expressed east/north. In the player's frame north is -X.
roads = [
    {
        "id": r["id"],
        "width": r["w"],
        "path": [from_plan(district["nodes"][node]) for node in r["path"]],
    }
    for r in district["roads"]
]
pads = {
    c["id"]: local(centre(objects[c["id"]]["polygon"]))
    for c in block["structures"]
    if c["id"].startswith("civic-") and "cabinet" in c["id"]
}
cameras = {
    c["id"]: {
        "at": local(c["at"]),
        "target": dest[c["looksAt"]],
        "reach": c["reachM"],
        "half_width": c["halfM"],
    }
    for c in mission["cameras"]
}
square_mast = next(t for t in dressing["lamps"]["at"] if "mast" in t)
watchers = json.loads((root / "sim/data/handover.takedown.json").read_text())
mast_camera = next(c for c in watchers["watchers"] if c["kind"] == "mast-camera" and c["id"].startswith("street/records-square/"))
data = {
    "neighbourhood": [
        {
            "id": p["id"],
            "use": p["use"],
            "a": from_plan((p["rect"][0], p["rect"][2])),
            "b": from_plan((p["rect"][1], p["rect"][3])),
        }
        for p in district["plots"]
        if "rect" in p
    ],
    "plots": plots,
    "roads": roads,
    "crossings": [local(c["at"]) for c in dressing["crossings"]["at"]],
    "cafeDoor": dest["Café door"],
    "fountain": local(centre(objects["atom-fountain"]["polygon"])),
    "getaway": dest["Getaway bay"],
    "official": dest["Official drop-off"],
    "tables": tables,
    "lamps": lamps,
    "cypress": plants,
    "troughs": troughs,
    "beds": beds,
    "cabinet": pads["civic-control-cabinet"],
    "cabinetStand": points["cabinet"],
    "bayStand": points["panel-pickup"],
    "squareMast": local(square_mast["at"]),
    "squareOptics": {"yaw": square_mast["yawDeg"], "reach": mast_camera["range"]/100,
                     "slope": round(math.tan(math.radians(mast_camera["coneDeg"]/2)), 6)},
    "cameras": cameras,
    "patrol": [points[k] for k in ("patrol-a", "patrol-b", "patrol-reroute")],
    "landmarks": flags,
    "rail": [from_plan(p) for p in district["skyrail"][0]["paths"][0]["pts"]],
}
(game / "office_precinct.json").write_text(
    json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"
)
