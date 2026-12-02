"""Read the triangles of a downloaded GLB (data only; run the caller with python -I)."""
import json
import struct

import numpy as np

CT = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8, 5122: np.int16, 5120: np.int8}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, path):
        b = open(path, "rb").read()
        n = struct.unpack("<I", b[12:16])[0]
        self.js = json.loads(b[20:20 + n])
        self.data = b[20 + n + 8:]

    def acc(self, i):
        a = self.js["accessors"][i]
        bv = self.js["bufferViews"][a["bufferView"]]
        ct, nc = CT[a["componentType"]], NC[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        st, sz = bv.get("byteStride", 0), nc * np.dtype(ct).itemsize
        if st and st != sz:
            raw = np.frombuffer(self.data, np.uint8, count=st * (a["count"] - 1) + sz, offset=off)
            idx = (np.arange(a["count"])[:, None] * st + np.arange(sz)[None]).ravel()
            out = np.frombuffer(raw[idx].tobytes(), ct).reshape(a["count"], nc)
        else:
            out = np.frombuffer(self.data, ct, count=a["count"] * nc, offset=off).reshape(a["count"], nc)
        out = out.astype(np.float64) if ct != np.uint32 or nc > 1 else out
        if a.get("normalized"):
            out = out / np.iinfo(ct).max
        return out

    def matrices(self):
        """(mesh index, 4x4) for every node that shows a mesh."""
        nodes = self.js["nodes"]
        out = []

        def local(nd):
            if "matrix" in nd:
                return np.array(nd["matrix"], float).reshape(4, 4).T
            M = np.eye(4)
            if "scale" in nd:
                M[:3, :3] = np.diag(nd["scale"])
            if "rotation" in nd:
                x, y, z, w = nd["rotation"]
                R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                              [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
                M[:3, :3] = R @ M[:3, :3]
            if "translation" in nd:
                M[:3, 3] = nd["translation"]
            return M

        def walk(i, P):
            M = P @ local(nodes[i])
            if "mesh" in nodes[i]:
                out.append((nodes[i]["mesh"], M, nodes[i].get("name", "")))
            for c in nodes[i].get("children", []):
                walk(c, M)
        roots = self.js["scenes"][self.js.get("scene", 0)]["nodes"]
        for r in roots:
            walk(r, np.eye(4))
        return out

    def parts(self):
        """(name, material name, V, N, UV, T) with node transforms applied."""
        for mi, M, name in self.matrices():
            R = M[:3, :3]
            Rn = np.linalg.inv(R).T
            for pr in self.js["meshes"][mi]["primitives"]:
                if pr.get("mode", 4) != 4:
                    continue
                at = pr["attributes"]
                V = self.acc(at["POSITION"]) @ R.T + M[:3, 3]
                N = self.acc(at["NORMAL"]) @ Rn.T if "NORMAL" in at else np.zeros_like(V)
                N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
                UV = self.acc(at["TEXCOORD_0"]) if "TEXCOORD_0" in at else np.zeros((len(V), 2))
                T = self.acc(pr["indices"]).astype(int).reshape(-1, 3) if "indices" in pr else np.arange(len(V)).reshape(-1, 3)
                if np.linalg.det(R) < 0:
                    T = T[:, [0, 2, 1]]
                mat = self.js["materials"][pr["material"]] if "material" in pr else {}
                yield name, mat, V, N, UV, T

    def image(self, index):
        im = self.js["images"][index]
        bv = self.js["bufferViews"][im["bufferView"]]
        return self.data[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]

    def texture(self, tex):
        """Raw bytes of the image behind a material's texture slot ({"index": n})."""
        t = self.js["textures"][tex["index"]]
        src = t.get("source")
        if src is None:
            src = t["extensions"]["EXT_texture_webp"]["source"]
        return self.image(src)
