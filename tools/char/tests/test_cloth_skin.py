#!/usr/bin/env python3
"""Are the targets of the moving clothes (bones and shapes, worked out on the GPU) where plain skinning on the CPU puts the same vertices?

  .venv/bin/python -I tools/char/tests/test_cloth_skin.py DUMP.bin [--frames N]

DUMP is what game/tests/cloth_audit.gd --dump keeps. Shirt and trousers come from game/char/hero/hero.glb (shapes added, four bones a
vertex), the bones and the weights of the shapes from the frames. Cloth that is simulated has to agree to 0.1 mm; a hem is folded over
the cloth it lies on and is compared with the rest.
"""
import json, os, struct, sys
import numpy as np
from scipy.spatial import cKDTree
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")); sys.path.insert(0, os.path.join(ROOT, "tools/char/hero"))
import engine_mesh as E
G = E.Glb(os.path.join(ROOT, "game/char/hero/hero.glb")); ED = os.path.join(ROOT, "work/hero/hero/engine")
b = open(os.path.join(ROOT, "game/char/hero/cloth.bin"), "rb"); n = struct.unpack("<I", b.read(4))[0]; H = json.loads(b.read(n)); raw = b.read(); b.close()
at = H["sizes"]["stat"]; idx = np.frombuffer(raw, "<u4", H["sizes"]["idx"] // 4, at); NT, NC, NF = H["all"], H["cloth"], H["follow"]
VM = (idx[H["idx_at"]["vm"]:H["idx_at"]["vm"] + H["render"]] & 0x7fffffff).astype(int)


def used(j):
    while j is not None and j not in H["bones"]:
        j = G.parent[j]
    return H["bones"].index(j or "Hips")


REMAP = np.array([used(j) for j in G.joints])
path = sys.argv[1]; f = open(path, "rb"); n = struct.unpack("<I", f.read(4))[0]; h = json.loads(f.read(n)); f.close()
a = np.memmap(path, "<f4", "r", 4 + n, (h["frames"], (os.path.getsize(path) - 4 - n) // 4 // h["frames"]))
many = int(sys.argv[sys.argv.index("--frames") + 1]) if "--frames" in sys.argv else 40
worst, hem, mean, fails = 0.0, 0.0, [], 0
for i in np.linspace(0, h["frames"] - 1, many).astype(int):
    q = np.array(a[i]); T = q[NT * 4:NT * 8].reshape(NT, 4)[:, :3]; fr = q[NT * 8:].reshape(-1, 4); nb = len(H["bones"]); M = fr[24:24 + 3 * nb].reshape(nb, 3, 4).astype(float)
    w = fr[16:24].ravel()
    for part, (first, count) in H["mesh_at"].items():
        p = G.parts[part]; v = p["v"].copy()
        for k, name in enumerate(H["shapes"]):
            if name in p["shapes"] and w[k]:
                v += w[k] * p["shapes"][name][0]
        B = np.einsum("vk,vkij->vij", p["w"], M[REMAP[p["jn"]]]); x = np.einsum("vij,vj->vi", B[:, :, :3], v) + B[:, :, 3]
        ev = np.fromfile(f"{ED}/{part}.v", "<f4").reshape(-1, 3); eu = np.fromfile(f"{ED}/{part}.uv", "<f4").reshape(-1, 2)
        dd, g = cKDTree(np.c_[p["v"], p["uv"] * .1]).query(np.c_[ev, eu * .1]); assert dd.max() < 1e-4, "the dumped meshes are not of this file"
        d = np.linalg.norm(x[g] - T[VM[first:first + count]], axis=1) * 1000; sim = VM[first:first + count] < NC
        worst = max(worst, d[sim].max()); mean.append(d[sim].mean()); hem = max(hem, d[~sim].max() if (~sim).any() else 0)
ok = worst <= 0.1
print(("ok   " if ok else "FAIL ") + f"targets against CPU skinning, {many} frames: mean {np.mean(mean):.5f} mm, most {worst:.4f} mm (limit 0.1); hems most {hem:.3f} mm")
sys.exit(int(not ok))
