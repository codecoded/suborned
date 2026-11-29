"""Build the shared little-endian mesh pack directly from the checked-in city kit."""
import argparse
import json
import math
from pathlib import Path
import struct

HERE = Path(__file__).resolve().parent
ART = HERE.parent / "airmail/game/assets"


def glb_part(filename, mesh_name):
    data = (ART / (filename + ".glb")).read_bytes()
    json_size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + json_size])
    binary_start = 28 + json_size

    def values(accessor_id):
        a = doc["accessors"][accessor_id]
        view = doc["bufferViews"][a["bufferView"]]
        width = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        unpack = struct.Struct("<" + {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[a["componentType"]] * width)
        start = binary_start + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", unpack.size)
        return [unpack.unpack_from(data, start + i * stride) for i in range(a["count"])]

    part, = next(m for m in doc["meshes"] if m["name"] == mesh_name)["primitives"]
    return values(part["attributes"]["POSITION"]), values(part["attributes"]["NORMAL"]), [i for i, in values(part["indices"])]


def append(mesh, part, offset, scale, rotation, tint):
    vertices, indices = mesh
    base = len(vertices)
    positions, normals, triangles = part
    c, s = math.cos(rotation), math.sin(rotation)
    for (x, y, z), (nx, ny, nz) in zip(positions, normals):
        light = 0.60 + 0.37 * max(0, 0.35 * (c * nx - s * nz) + 0.8 * ny + 0.48 * (s * nx + c * nz))
        color = [min(255, round(channel * light)) for channel in tint]
        vertices.append((offset[0] + scale * (c * x - s * z), offset[1] + scale * y,
                         offset[2] + scale * (s * x + c * z), *color, 255))
    indices.extend(base + index for index in triangles)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, nargs="+")
    args = parser.parse_args()
    shop = glb_part("meridian", "DispatchBay_L1")
    spire = glb_part("sky_district", "StepSpire")
    citizen = glb_part("street_extras", "el1")
    block = ([], [])
    ground = ([(-13, 0, -13), (-13, 0, 13), (13, 0, 13), (13, 0, -13)], [(0, 1, 0)] * 4, [0, 1, 2, 0, 2, 3])
    append(block, ground, (0, -0.025, 0), 1, 0, (130, 139, 136))
    for x, shade in [(-5.8, (206, 182, 147)), (0, (133, 173, 163)), (5.8, (202, 193, 159))]:
        append(block, shop, (x, 0, 8.4), 0.9, 0, shade)
    append(block, spire, (4, 0, -5.4), 0.14, 0, (198, 183, 147))
    person = ([], [])
    append(person, citizen, (0, 0, 0), 1, 0, (229, 133, 82))
    data = bytearray(b"SBC1")
    for vertices, indices in (block, person):
        data.extend(struct.pack("<II", len(vertices), len(indices)))
        for vertex in vertices:
            data.extend(struct.pack("<3f4B", *vertex))
        data.extend(struct.pack("<%dI" % len(indices), *indices))
        print(f"{len(vertices)} vertices, {len(indices) // 3} triangles")
    for target in args.output:
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)


if __name__ == "__main__":
    main()
