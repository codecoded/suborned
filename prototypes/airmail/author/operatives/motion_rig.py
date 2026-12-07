"""Author animation on the shipping glTF bind poses. Preserve mesh, skin, images and sockets byte for byte."""
import hashlib
import json
import struct
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation as R

SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
DTYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
AXES = np.eye(3)


class Asset:
    def __init__(self, path, *, authoring=True):
        self.path = Path(path)
        data = self.path.read_bytes()
        size = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20 + size])
        self.bin = bytearray(data[28 + size:])
        doc = self.doc
        arrays = ["bufferViews", "accessors", "animations"]
        base = doc.get("extras", {}).get("cellMotionBase")
        if base and authoring:
            for key in arrays:
                del doc[key][base[key]:]
            del self.bin[base["length"]:]
        self.base = {key: len(doc[key]) for key in arrays} | {"length": len(self.bin)}
        self.nodes = doc["nodes"]
        self.names = {node.get("name", ""): i for i, node in enumerate(self.nodes)}
        self.parent = {child: i for i, node in enumerate(self.nodes) for child in node.get("children", [])}
        self.order = []
        def visit(i):
            self.order.append(i)
            for child in self.nodes[i].get("children", []):
                visit(child)
        for i in range(len(self.nodes)):
            if i not in self.parent:
                visit(i)
        self.joints = sorted({j for skin in doc["skins"] for j in skin["joints"]})
        self.clips = {a["name"]: a for a in doc["animations"]}
        self.lookup = {}
        self.cache = {}

    def array(self, index):
        return self.array_view(index).copy()

    def array_view(self, index):
        acc = self.doc["accessors"][index]
        view = self.doc["bufferViews"][acc["bufferView"]]
        dtype = np.dtype(DTYPES[acc["componentType"]])
        dim = SIZE[acc["type"]]
        return np.ndarray((acc["count"], dim), dtype, buffer=self.bin,
                          offset=view.get("byteOffset", 0) + acc.get("byteOffset", 0),
                          strides=(view.get("byteStride", dtype.itemsize * dim), dtype.itemsize))

    def tracks(self, name):
        if name not in self.lookup:
            tracks = {}
            clip = self.clips[name]
            for channel in clip["channels"]:
                sample = clip["samplers"][channel["sampler"]]
                target = channel["target"]
                tracks[target["node"], target["path"]] = (self.array(sample["input"]).ravel(), self.array(sample["output"]))
            self.lookup[name] = tracks
        return self.lookup[name]

    def pose(self, clip="idle", time=0.):
        """Sample a clip in seconds, or use None for the unanimated node transforms."""
        pos = np.array([n.get("translation", [0, 0, 0]) for n in self.nodes], dtype=float)
        rot = np.array([n.get("rotation", [0, 0, 0, 1]) for n in self.nodes], dtype=float)
        scale = np.array([n.get("scale", [1, 1, 1]) for n in self.nodes], dtype=float)
        tracks = self.tracks(clip) if clip is not None else {}
        for (i, path), (times, vals) in tracks.items():
            idx = np.searchsorted(times, time, side="right") - 1
            a = min(max(idx, 0), len(times)-1)
            b = min(a + 1, len(times)-1)
            u = np.clip((time-times[a])/max(times[b]-times[a], 1.e-8), 0., 1.)
            v = vals[b]
            if path == "rotation" and np.dot(vals[a], v) < 0:
                v = -v
            {"rotation": rot, "translation": pos, "scale": scale}[path][i] = vals[a]*(1-u) + v*u
        return Pose(self, pos, R.from_quat(rot).as_matrix(), scale)

    def put(self, arr, kind):
        data = np.asarray(arr, dtype="<f4").reshape(-1, SIZE[kind])
        raw = data.tobytes()
        key = (kind, hashlib.sha256(raw).digest())
        if key in self.cache:
            return self.cache[key]
        self.bin.extend(b"\0" * (-len(self.bin) % 4))
        view = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(raw)}
        self.bin.extend(raw)
        views, access = self.doc["bufferViews"], self.doc["accessors"]
        acc = {"bufferView": len(views), "componentType": 5126, "count": len(data), "type": kind}
        if kind == "SCALAR":
            acc.update(min=[float(data.min())], max=[float(data.max())])
        views.append(view)
        self.cache[key] = len(access)
        access.append(acc)
        return self.cache[key]

    def animation(self, name, poses, times):
        channels, samplers = [], []
        for j in self.joints:
            rotations = R.from_matrix(np.array([p.rot[j] for p in poses])).as_quat()
            for i in range(1, len(rotations)):
                if np.dot(rotations[i-1], rotations[i]) < 0:
                    rotations[i] *= -1
            for path, values, kind in (("rotation", rotations, "VEC4"),
                                       ("translation", [p.pos[j] for p in poses], "VEC3"),
                                       ("scale", [p.scale[j] for p in poses], "VEC3")):
                values = np.array(values)
                constant = np.max(abs(values - values[0])) < .00003
                key_times = [0.] if constant else times
                target = self.put(values[:1] if constant else values, kind)
                channels.append({"sampler": len(samplers), "target": {"node": j, "path": path}})
                samplers.append({"input": self.put(key_times, "SCALAR"), "output": target})
        self.doc["animations"].append({"name": name, "channels": channels, "samplers": samplers})

    def copy_baked_animation(self, previous, clip):
        """Copy a baker-authored clip from the same rig while compacting its buffers."""
        samplers = []
        for sampler in clip["samplers"]:
            copied = sampler.copy()
            # Match animation(): it writes joint samples before their time keys.
            for key in ("output", "input"):
                idx = sampler[key]
                if idx >= self.base["accessors"]:
                    kind = previous.doc["accessors"][idx]["type"]
                    copied[key] = self.put(previous.array_view(idx), kind)
            samplers.append(copied)
        self.doc["animations"].append({**clip, "samplers": samplers})

    def save(self):
        self.doc.setdefault("extras", {})["cellMotionBase"] = self.base
        self.doc["buffers"][0]["byteLength"] = len(self.bin)
        manifest = json.dumps(self.doc, separators=(",", ":"), ensure_ascii=False).encode()
        manifest += b" " * (-len(manifest) % 4)
        self.bin.extend(b"\0" * (-len(self.bin) % 4))
        header = struct.pack("<4sIII4s", b"glTF", 2, 28+len(manifest)+len(self.bin), len(manifest), b"JSON")
        tmp = self.path.with_suffix(".tmp")
        tmp.write_bytes(header + manifest + struct.pack("<I4s", len(self.bin), b"BIN\0") + self.bin)
        tmp.replace(self.path)


def unit(v):
    return v / max(np.linalg.norm(v), 1.e-9)


def turn(axis, angle):
    return R.from_rotvec(unit(axis)*angle).as_matrix()


def align(a, b):
    a, b = unit(a), unit(b)
    cross = np.cross(a, b)
    cosine = np.clip(np.dot(a, b), -1., 1.)
    if cosine < -.999999:
        return turn(np.cross(a, AXES[np.argmin(abs(a))]), np.pi)
    return turn(cross, np.arctan2(np.linalg.norm(cross), cosine))


class Pose:
    def __init__(self, asset, pos, rot, scale):
        self.asset, self.pos, self.rot, self.scale = asset, pos, rot, scale
        self.xyz = np.zeros_like(pos)
        self.basis = np.zeros_like(rot)
        self.size = np.ones_like(scale)
        for i in asset.order:
            self.update(i)

    def clone(self):
        return Pose(self.asset, self.pos.copy(), self.rot.copy(), self.scale.copy())

    def update(self, i):
        p = self.asset.parent.get(i)
        if p is None:
            self.xyz[i], self.basis[i], self.size[i] = self.pos[i], self.rot[i], self.scale[i]
        else:
            self.xyz[i] = self.xyz[p] + self.basis[p] @ (self.size[p]*self.pos[i])
            self.basis[i] = self.basis[p] @ self.rot[i]
            self.size[i] = self.size[p]*self.scale[i]

    def subtree(self, i):
        self.update(i)
        for child in self.asset.nodes[i].get("children", []):
            self.subtree(child)

    def orient(self, i, world):
        parent = self.asset.parent[i]
        self.rot[i] = self.basis[parent].T @ world
        self.subtree(i)

    def move(self, i, offset):
        p = self.asset.parent[i]
        self.pos[i] += (self.basis[p].T @ offset) / self.size[p]
        self.subtree(i)

    def limb(self, chain, goal, pole):
        a, b, end = chain
        pivot = self.xyz[a].copy()
        first, last = np.linalg.norm(self.xyz[b]-pivot), np.linalg.norm(self.xyz[end]-self.xyz[b])
        vec = goal-pivot
        direction = unit(vec)
        length = np.clip(np.linalg.norm(vec), abs(first-last)+.0001, first+last-.0001)
        along = (first*first-last*last+length*length)/(2*length)
        normal = unit(pole-direction*np.dot(direction, pole))
        bend = pivot + direction*along + normal*np.sqrt(max(0., first*first-along*along))
        self.orient(a, align(self.xyz[b]-pivot, bend-pivot) @ self.basis[a])
        self.orient(b, align(self.xyz[end]-self.xyz[b], pivot+direction*length-self.xyz[b]) @ self.basis[b])
