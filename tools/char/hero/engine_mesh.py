"""Read hero.glb with numpy and skin it the way a game engine does: shapes added to positions and normals, then four-bone
skinning with the file's own inverse bind matrices. Test renders use this, so they show what the engine will show
(Blender's importer throws away the shapes' normals). All results are in Blender axes: left +X, facing -Y, up +Z, metres."""
import json, struct
import numpy as np
C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0.0]])                     # Blender axes -> glTF axes
_CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; _NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def quat_m(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


class Glb:
    def __init__(self, path):
        b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = self.j = json.loads(b[20:20 + n]); self.bin = b[20 + n + 8:]
        N = j["nodes"]; par = {c: i for i, q in enumerate(N) for c in q.get("children", [])}
        loc = []
        for q in N:
            m = np.eye(4); m[:3, :3] = quat_m(q.get("rotation", [0, 0, 0, 1])); m[:3, 3] = q.get("translation", [0, 0, 0]); loc.append(m)

        def world(i):
            return (world(par[i]) @ loc[i]) if i in par else loc[i]
        sk = j["skins"][0]; self.joints = [N[i]["name"] for i in sk["joints"]]
        self.rest = {N[i]["name"]: world(i) for i in sk["joints"]}; self.parent = {N[i]["name"]: N[par[i]]["name"] if i in par else None for i in sk["joints"]}
        self.ib = self.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
        self.parts = {}
        for q in N:
            if "mesh" in q:
                m = j["meshes"][q["mesh"]]; p = m["primitives"][0]; a = p["attributes"]
                tn = m.get("extras", {}).get("targetNames", [])
                self.parts[m["name"]] = dict(v=self.acc(a["POSITION"]).astype(float), n=self.acc(a["NORMAL"]).astype(float), uv=self.acc(a["TEXCOORD_0"]).astype(float), jn=self.acc(a["JOINTS_0"]).astype(int), w=self.acc(a["WEIGHTS_0"]).astype(float),
                                             f=self.acc(p["indices"]).reshape(-1, 3).astype(int), mat=j["materials"][p["material"]]["name"],
                                             shapes={k: (self.acc(t["POSITION"]).astype(float), self.acc(t["NORMAL"]).astype(float)) for k, t in zip(tn, p.get("targets", []))})

    def acc(self, i):
        a = self.j["accessors"][i]; v = self.j["bufferViews"][a["bufferView"]]; dt = np.dtype(_CT[a["componentType"]]); nc = _NC[a["type"]]
        return np.frombuffer(self.bin, dt, a["count"] * nc, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], nc)

    def matrices(self, pose):
        """pose: bone -> (Q, x): world rotation away from the T pose and joint position, Blender axes. Missing bones follow their parent."""
        G = {}
        for b in self.joints:                                        # parents come first in the file
            r, p = self.rest[b], self.parent[b]
            if b in pose:
                m = np.eye(4); m[:3, :3] = C @ pose[b][0] @ C.T @ r[:3, :3]; m[:3, 3] = C @ np.asarray(pose[b][1], float)
            else:
                m = G[p] @ np.linalg.inv(self.rest[p]) @ r if p in G else r.copy()
            G[b] = m
        return np.array([G[b] @ ib for b, ib in zip(self.joints, self.ib)])

    def skin(self, part, M, weights):
        p = self.parts[part]; v, n = p["v"].copy(), p["n"].copy()
        for k, (dv, dn) in p["shapes"].items():
            w = weights.get(k, 0.0)
            if w:
                v += w * dv; n += w * dn
        B = np.einsum("vk,vkij->vij", p["w"], M[p["jn"]])
        x = np.einsum("vij,vj->vi", B[:, :3, :3], v) + B[:, :3, 3]; nn = np.einsum("vij,vj->vi", B[:, :3, :3], n)
        return x @ C, nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9) @ C
