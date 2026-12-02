"""What dump.gd wrote, and where every vertex of the skater and his board is in a picture (numpy only: draw.py runs it inside Blender)."""
import json
import os

import numpy as np

# what clothes and skin look like where no texture says: linear light
PLAIN = {"Trousers": (0.10, 0.14, 0.22), "Tshirt": (0.60, 0.54, 0.42), "Head": (0.36, 0.20, 0.13), "Arms": (0.36, 0.20, 0.13), "Beanie": (0.10, 0.11, 0.11),
         "Tab": (0.5, 0.5, 0.5), "Lash": (0.02, 0.015, 0.01), "Shoes": (0.05, 0.05, 0.055), "board_grip": (0.02, 0.02, 0.02), "board_under": (0.45, 0.27, 0.12),
         "board_ply": (0.50, 0.33, 0.17), "board_steel": (0.45, 0.45, 0.45), "board_rubber": (0.02, 0.02, 0.02), "board_truck": (0.30, 0.30, 0.31),
         "board_bush": (0.26, 0.04, 0.02), "board_wheel": (0.70, 0.66, 0.55), "board_tread": (0.62, 0.58, 0.48), "board_bearing": (0.08, 0.08, 0.08)}


class Dump:
    def __init__(self, folder):
        self.folder = folder
        self.meta = json.load(open(os.path.join(folder, "meta.json")))
        self.at = {}
        o = 0
        for name, n in self.meta["fields"]:
            self.at[name] = (o, n)
            o += n
        self.stride = o
        raw = np.fromfile(os.path.join(folder, "frames.bin"), dtype=np.float32)
        self.rows = raw[:raw.size // o * o].reshape(-1, o)
        self.n = len(self.rows)
        self.mesh = np.memmap(os.path.join(folder, "mesh.bin"), dtype=np.uint8, mode="r")

    def get(self, name, i=None):
        o, n = self.at[name]
        a = self.rows[:, o:o + n] if i is None else self.rows[i, o:o + n]
        return a[..., 0] if n == 1 else a

    def xf(self, name, i):
        return self.get(name, i).reshape(-1, 3, 4) if self.at[name][1] > 12 else self.get(name, i).reshape(3, 4)

    def arr(self, where, kind, cols):
        a, n = where
        x = np.frombuffer(self.mesh[a:a + n].tobytes(), dtype=kind)
        return x.reshape(-1, cols) if cols > 1 else x

    def ground(self):
        """Every triangle there is: (n, 3, 3), and which piece each belongs to."""
        raw = np.fromfile(os.path.join(self.folder, "ground.bin"), dtype=np.float32)
        tri = raw.reshape(-1, 3, 3)
        piece = np.empty(len(tri), dtype=np.int32)
        o = 0
        for k, g in enumerate(self.meta["ground"]):
            piece[o:o + g["tris"]] = k
            o += g["tris"]
        return tri, piece

    def words(self, a, b):
        """What was told between two pictures (numbers of pictures since the start)."""
        return [s for s in self.meta["said"] if a < s["f"] <= b]


def mul(a, b):
    """(…,3,4) times (…,3,4) as transforms."""
    r = np.einsum("...ij,...jk->...ik", a[..., :3], b[..., :3])
    t = np.einsum("...ij,...j->...i", a[..., :3], b[..., 3]) + a[..., 3]
    return np.concatenate([r, t[..., None]], axis=-1)


class Part:
    """One surface of one mesh."""
    __slots__ = ("mesh", "name", "mat", "skinned", "row", "v", "n", "uv", "col", "idx", "bones", "w", "shapes", "mode", "bind_bone", "bind_pose", "shape_at", "base")


class Body:
    """Everything of him that is drawn. Vertices are in one long list, part after part."""

    def __init__(self, dump):
        self.d = dump
        self.parts = []
        shape_at = 0
        base = 0
        for m in dump.meta["meshes"]:
            for s in m["surfaces"]:
                p = Part()
                p.mesh = m["name"]
                p.mat = s["mat"]
                p.name = s["mat"].get("name") or m["name"].replace("Mesh", "")
                p.skinned = m["skinned"]
                p.row = m["row"]
                p.v = dump.arr(s["v"], np.float32, 3).astype(np.float64)
                p.n = dump.arr(s["n"], np.float32, 3)
                p.uv = dump.arr(s["uv"], np.float32, 2) if "uv" in s else np.zeros((len(p.v), 2), np.float32)
                p.col = dump.arr(s["col"], np.float32, 4) if "col" in s else None
                # (the engine's front faces go round the other way)
                p.idx = dump.arr(s["idx"], np.int32, 3)[:, [0, 2, 1]] if "idx" in s else np.arange(len(p.v), dtype=np.int32).reshape(-1, 3)[:, [0, 2, 1]]
                p.base = base
                base += len(p.v)
                p.mode = m["shape_mode"]
                p.shapes = [dump.arr(x, np.float32, 3) for x in s.get("shapes", [])]
                p.shape_at = shape_at
                if p.skinned:
                    per = len(dump.arr(s["w"], np.float32, 1)) // len(p.v)
                    p.bones = dump.arr(s["bones"], np.int32, per)
                    w = dump.arr(s["w"], np.float32, per).astype(np.float64)
                    p.w = w / np.maximum(w.sum(axis=1, keepdims=True), 1e-9)
                    p.bind_bone = dump.arr(m["bind_bone"], np.int32, 1)
                    p.bind_pose = dump.arr(m["bind_pose"], np.float32, 12).reshape(-1, 3, 4).astype(np.float64)
                self.parts.append(p)
            shape_at += len(m["shapes"])
        self.count = base
        self._weld()

    def part(self, mesh):
        return [p for p in self.parts if p.mesh == mesh]

    # ---- one mesh for drawing: seams of the textures are closed, so that it is shaded smoothly
    def _weld(self):
        keep = []                                      # which vertex stands for each drawn one
        tri = []
        self.corner = []                               # for each corner of each triangle, the vertex it was (for colours)
        self.tri_part = []
        self.of = np.zeros(self.count, np.int32)       # vertex -> drawn vertex
        n = 0
        groups = {}
        for k, p in enumerate(self.parts):
            groups.setdefault(p.mesh if p.skinned else (p.mesh, k), []).append(k)
        for ks in groups.values():
            vs = np.concatenate([self.parts[k].v for k in ks])
            key = np.round(vs * 1e5).astype(np.int64)
            _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            inv = inv.reshape(-1)
            bases = np.concatenate([np.arange(len(self.parts[k].v)) + self.parts[k].base for k in ks])
            keep.append(bases[first])
            self.of[bases] = inv + n
            for k in ks:
                p = self.parts[k]
                t = self.of[p.idx + p.base]
                ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])
                tri.append(t[ok])
                self.corner.append((p.idx + p.base)[ok])
                self.tri_part.append(np.full(int(ok.sum()), k, np.int32))
            n += len(first)
        self.keep = np.concatenate(keep)
        self.tri = np.concatenate(tri)
        self.corner = np.concatenate(self.corner)
        self.tri_part = np.concatenate(self.tri_part)
        self.vert_part = np.zeros(self.count, np.int32)
        for k, p in enumerate(self.parts):
            self.vert_part[p.base:p.base + len(p.v)] = k

    # ---- where the vertices are
    def shaped(self, p, i):
        if not p.shapes:
            return p.v
        w = self.d.get("shapes", i)[p.shape_at:p.shape_at + len(p.shapes)]
        v = p.v * (1.0 - w.sum()) if p.mode == 0 else p.v.copy()
        for k, s in enumerate(p.shapes):
            if abs(w[k]) > 1e-4:
                v = v + s * float(w[k])
            elif p.mode == 0:
                v = v + p.v * float(w[k])
        return v

    def matrices(self, p, i):
        """Of every bind of this part: from its rest to the world."""
        bones = self.d.xf("bones", i).astype(np.float64)
        inst = self.d.get("skinned", i).reshape(-1, 13)[p.row, :12].reshape(3, 4).astype(np.float64)
        return mul(inst[None], mul(bones[p.bind_bone], p.bind_pose))

    def seen(self, p, i):
        return self.d.get("skinned" if p.skinned else "rigid", i).reshape(-1, 13)[p.row, 12] > 0.5

    def posed(self, i, only=None):
        """All vertices in the world, (count, 3). What is hidden in this picture is drawn together to a point far below."""
        out = np.zeros((self.count, 3))
        mats = {}
        for p in self.parts:
            if only is not None and p.mesh not in only:
                continue
            if not self.seen(p, i):
                out[p.base:p.base + len(p.v)] = (0.0, -1000.0, 0.0)
                continue
            if p.skinned:
                key = p.mesh
                if key not in mats:
                    mats[key] = self.matrices(p, i)
                m = mats[key]
                v = self.shaped(p, i)
                a = np.zeros((len(v), 3))
                for j in range(p.w.shape[1]):
                    w = p.w[:, j]
                    use = w > 0
                    if not use.any():
                        continue
                    mm = m[p.bones[use, j]]
                    a[use] += w[use, None] * (np.einsum("nij,nj->ni", mm[:, :, :3], v[use]) + mm[:, :, 3])
            else:
                m = self.d.get("rigid", i).reshape(-1, 13)[p.row, :12].reshape(3, 4).astype(np.float64)
                a = p.v @ m[:, :3].T + m[:, 3]
            out[p.base:p.base + len(p.v)] = a
        return out

    def normals(self, x):
        """Of the drawn vertices, from the triangles round them."""
        a, b, c = x[self.tri[:, 0]], x[self.tri[:, 1]], x[self.tri[:, 2]]
        f = np.cross(b - a, c - a)
        n = np.zeros_like(x)
        for k in range(3):
            for q in range(3):
                n[:, q] += np.bincount(self.tri[:, k], weights=f[:, q], minlength=len(x))
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

    # ---- the layers: the game draws some things nearer or further than they are (cloth.gdshader, skin.gdshader, figure.gdshader), without
    # moving them on the screen. Moving a vertex along its line of sight does the same.
    def layers(self, x, rest_y, cam_at, more=None):
        """x: drawn vertices in the world. Returned: the same, moved along the lines of sight as the game's shaders do it."""
        n = self.normals(x)
        d = x - cam_at
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)          # away from the camera
        f = -(n * d).sum(axis=1)                                                  # 1: faces the camera
        out = np.zeros(len(x))
        part = self.vert_part[self.keep]
        for k, p in enumerate(self.parts):
            here = part == k
            if not here.any():
                continue
            sh = p.mat.get("shader", "")
            if sh == "cloth.gdshader":
                up = p.mat.get("lift", 0.0) + p.mat.get("lift_low", 0.0) * smooth(0.34, 0.18, rest_y[here])
                far = 0.0
                if more is not None:
                    up = up + np.maximum(more[here], 0.0)
                    far = np.minimum(more[here], 0.0)
                out[here] = -far + p.mat.get("inside", 0.0) * smooth(0.10, 0.45, -f[here]) - up * smooth(0.02, 0.35, f[here])
            elif sh == "skin.gdshader" and p.col is not None and p.mat.get("sink", 0.0) > 0.0:
                c = self._col()[here]
                near = p.mat.get("fore", 0.0) * c[:, 2] * smooth(0.02, 0.35, f[here])
                out[here] = p.mat.get("sink", 0.0) * c[:, 0] - near
            elif sh == "figure.gdshader" and p.col is not None and p.mat.get("lining", 0.0) > 0.0:
                out[here] = p.mat.get("lining", 0.0) * (1.0 - self._col()[here][:, 3])
        return x + d * out[:, None]

    def _col(self):
        if not hasattr(self, "_c"):
            c = np.zeros((self.count, 4))
            c[:, 3] = 1.0
            for p in self.parts:
                if p.col is not None:
                    c[p.base:p.base + len(p.v)] = p.col
            self._c = c[self.keep]
        return self._c


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def project(cam, fov, aspect, p):
    """Where a point is in the picture of the game's camera: x, y in -1..1 (y up), and how far off. As camera_lines.gd `_ndc`."""
    r = cam[:, :3]
    l = (np.atleast_2d(p) - cam[:, 3]) @ r
    z = -l[:, 2]
    t = np.tan(np.radians(fov) * 0.5)
    return np.stack([l[:, 0] / (z * t * aspect), l[:, 1] / (z * t), z], axis=1)
