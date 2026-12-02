"""Read the level's visual meshes (game/level/vis/*.glb) into flat numpy arrays. Nothing here knows a coordinate."""
import glob
import hashlib
import json
import os
import struct

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WORK = os.environ.get("ART_WORK") or os.path.join(ROOT, "work", "art")          # another folder (its full path): for a rehearsal on another level
# the level is rebuilt by others while we work: every stage reads one frozen copy (tools/art/build.sh makes it)
LEVEL = os.environ.get("ART_LEVEL") or (os.path.join(WORK, "level") if os.path.exists(os.path.join(WORK, "level", "meta.json")) else os.path.join(ROOT, "game", "level"))
OUT = os.path.join(ROOT, "game", "art")
CT = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read_glb(path):
    """[(mesh name, material name, pos, nor, uv, tri)] for every primitive."""
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    js = json.loads(b[20:20 + n])
    data = b[20 + n + 8:]

    def acc(i):
        a = js["accessors"][i]
        bv = js["bufferViews"][a["bufferView"]]
        dt = np.dtype(CT[a["componentType"]])
        k = NC[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        st = bv.get("byteStride", 0) or dt.itemsize * k
        if st == dt.itemsize * k:
            return np.frombuffer(data, dt, a["count"] * k, off).reshape(a["count"], k)
        raw = np.frombuffer(data, np.uint8, st * a["count"], off).reshape(a["count"], st)
        return raw[:, :dt.itemsize * k].copy().view(dt).reshape(a["count"], k)
    out = []
    for m in js["meshes"]:
        for p in m["primitives"]:
            at = p["attributes"]
            out.append((m["name"], js["materials"][p["material"]]["name"], acc(at["POSITION"]).astype(np.float64), acc(at["NORMAL"]).astype(np.float64),
                        acc(at["TEXCOORD_0"]).astype(np.float64), acc(p["indices"]).reshape(-1, 3).astype(np.int64)))
    return out


class World:
    """V, N, UV per vertex; T per triangle with slot, zone and mesh (chunk) numbers."""

    def __init__(self):
        self.V = self.N = self.UV = self.T = self.slot = self.zone = self.mesh = None
        self.slots, self.zones, self.meshes = [], [], []

    @staticmethod
    def load(folder=None, zones=None):
        folder = folder or os.path.join(LEVEL, "vis")
        w = World()
        V, N, UV, T, S, Z, M = [], [], [], [], [], [], []
        base = 0
        si, mi = {}, {}
        for f in sorted(glob.glob(os.path.join(folder, "*.glb"))):
            z = os.path.basename(f)[:-4]
            if zones and z not in zones:
                continue
            zi = len(w.zones)
            w.zones.append(z)
            for name, mat, v, n, uv, t in read_glb(f):
                if mat not in si:
                    si[mat] = len(w.slots)
                    w.slots.append(mat)
                if name not in mi:
                    mi[name] = len(w.meshes)
                    w.meshes.append(name)
                V.append(v); N.append(n); UV.append(uv); T.append(t + base)
                S.append(np.full(len(t), si[mat])); Z.append(np.full(len(t), zi)); M.append(np.full(len(t), mi[name]))
                base += len(v)
        w.V, w.N, w.UV, w.T = np.vstack(V), np.vstack(N), np.vstack(UV), np.vstack(T)
        w.slot, w.zone, w.mesh = np.concatenate(S), np.concatenate(Z), np.concatenate(M)
        return w

    def tri_area(self):
        v = self.V[self.T]
        return 0.5 * np.linalg.norm(np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]), axis=1)


def source_hash(folder=None):
    folder = folder or os.path.join(LEVEL, "vis")
    h = hashlib.sha1()
    for f in sorted(glob.glob(os.path.join(folder, "*.glb"))):
        h.update(os.path.basename(f).encode())
        h.update(open(f, "rb").read())
    return h.hexdigest()[:16]


if __name__ == "__main__":
    w = World.load()
    print(len(w.V), "vertices", len(w.T), "triangles", len(w.slots), "slots", w.zones)
