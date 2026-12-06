"""Bake walk-height footprints from the same meshes and placements used by Harbour."""
import argparse
import base64
import json
import math
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

GAME = Path(__file__).resolve().parents[1] / "game"
RECORDS = GAME / "records"
STEP = 0.0625
RADIUS = 0.32
MOTOR_STOP_Z = -15.65


class Library:
    def __init__(self, path):
        raw = path.read_bytes()
        length = struct.unpack_from("<I", raw, 12)[0]
        self.doc = json.loads(raw[20:20 + length])
        self.data = raw[28 + length:]
        self.pieces = {n["name"]: self.doc["meshes"][n["mesh"]]
                       for n in self.doc["nodes"] if "mesh" in n}

    def array(self, index):
        acc = self.doc["accessors"][index]
        view = self.doc["bufferViews"][acc["bufferView"]]
        dtype = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[acc["componentType"]])
        cols = {"SCALAR": 1, "VEC3": 3}[acc["type"]]
        offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        return np.ndarray((acc["count"], cols), dtype, buffer=self.data, offset=offset,
                          strides=(view.get("byteStride", cols * dtype.itemsize), dtype.itemsize))

    def triangles(self, piece, at, yaw=0., scale=(1., 1., 1.)):
        s, c = math.sin(yaw), math.cos(yaw)
        rotation = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
        for prim in self.pieces[piece]["primitives"]:
            pts = (self.array(prim["attributes"]["POSITION"]) * scale) @ rotation + at
            yield pts[self.array(prim["indices"]).reshape(-1, 3)]


def clip(poly, height, sign):
    result = []
    for i, end in enumerate(poly):
        start = poly[i - 1]
        a, b = sign * (start[1] - height), sign * (end[1] - height)
        if (a < 0) != (b < 0):
            result.append(start + (end - start) * (a / (a - b)))
        if b >= 0:
            result.append(end)
    return result


def bake(name, batches, floor=0.):
    tris = np.concatenate([a for batch in batches for a in batch])
    low, high = floor + .16, floor + 1.80
    tris = tris[(tris[:, :, 1].min(axis=1) <= high) & (tris[:, :, 1].max(axis=1) >= low)]
    planar = tris[:, :, [0, 2]].reshape(-1, 2)
    origin = np.floor((planar.min(axis=0) - RADIUS - .25) / STEP) * STEP
    size = np.ceil((planar.max(axis=0) + RADIUS + .25 - origin) / STEP).astype(int)
    image = Image.new("L", tuple(size))
    draw = ImageDraw.Draw(image)
    for tri in tris:
        poly = clip(clip(tri, low, 1), high, -1)
        if len(poly) >= 3:
            xy = ((np.array(poly)[:, [0, 2]] - origin) / STEP).astype(int)
            draw.polygon([tuple(p) for p in xy], fill=1)
    # Cover a standing body and half a texel. Runtime checks one bit per sample.
    distance = distance_transform_edt(np.asarray(image) == 0) * STEP
    bits = np.packbits((distance <= RADIUS + STEP * .71).flatten(), bitorder="little")
    return dict(name=name, origin=origin.tolist(), size=size.tolist(),
                bits=base64.b64encode(bits).decode("ascii"))


def generate():
    plan = json.loads((RECORDS / "harbour_plan.json").read_text())
    office = json.loads((RECORDS / "office_precinct.json").read_text())
    civic = Library(RECORDS / "civic_landmarks.glb")
    terrace = Library(RECORDS / "cafe_terrace.glb")
    tickets = Library(RECORDS / "meridian_tickets.glb")
    fleet = Library(GAME / "roadkit/fleet.glb")
    c = plan["cafe"]
    sx, sz = c["rect"][3] / 18.4, c["rect"][2] / 10.4
    centre = (c["doorX"] + 2 * sz, -.90, c["rect"][1] + 9.4 * sx)
    cafe = [civic.triangles(n, centre, math.pi / 2, (sx, 1., sz))
            for n in ("CornerCafe", "CornerCafeGlass")]
    for table in plan["cafeTables"]:
        at = (table["x"], .023, table["z"])
        cafe.append(terrace.triangles("table", at))
        if table["parasol"]:
            cafe.append(terrace.triangles("parasol", at))
        for chair in table["chairs"]:
            cafe.append(terrace.triangles("chair", (chair["x"], .023, chair["z"]), chair["yaw"]))
    patches = [bake("Corner café and terrace", cafe)]
    mast_x, mast_z = plan["squareMast"]
    mast_yaw = math.radians(office["squareOptics"]["yaw"])
    patches.append(bake("Fountain Square mast", [civic.triangles("SquareMast", (mast_x, 0., mast_z), mast_yaw)]))
    x, z, w, d = plan["ticketHall"]["rect"]
    patches.append(bake("Meridian Tickets", [tickets.triangles("BookingNear", (x+w/2, 0., z+d/2))]))
    x, z = office["getaway"]
    patches.append(bake("GetawaySedan", [civic.triangles("GetawaySedan", (x,-.15,z), math.pi/2)]))
    # The chauffeur pulls forward when the barrier opens. Keep the swept parking
    # bay reserved and leave the passenger boarding pad clear down its side.
    x, z = office["official"]
    travel = np.linspace(z, MOTOR_STOP_Z, 1 + math.ceil(abs(MOTOR_STOP_Z-z)/RADIUS))
    patches.append(bake("Official motor bay", [civic.triangles("OfficialSedan", (x,0.,pos)) for pos in travel]))
    patches.append(bake("Matinee sedan", [fleet.triangles("SedanNear", (17.35, -.145, -35.65))]))
    return json.dumps(dict(step=STEP, radius=RADIUS, motorStopZ=MOTOR_STOP_Z, patches=patches), separators=(",", ":")) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    path = RECORDS / "street_occupancy.json"
    data = generate()
    if args.check:
        if path.read_text() != data:
            raise SystemExit("Rebake Harbour footprints with office_occupancy.py")
    else:
        path.write_text(data)
