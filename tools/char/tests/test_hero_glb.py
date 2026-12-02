#!/usr/bin/env python3
"""Checks on the hero skater file. Written before the builder.

  .venv/bin/python -I tools/char/tests/test_hero_glb.py [assets_src/characters/hero/hero.glb]

Reads the GLB directly (no importer), so it tests what the engine will be given.
"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
PATH = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets_src/characters/hero/hero.glb")
MAX_TRIS = 45000
SIDE = ["Shoulder", "UpperArm", "LowerArm", "Hand", "ThumbMetacarpal", "ThumbProximal", "ThumbDistal"] + \
    [f + p for f in ("Index", "Middle", "Ring", "Little") for p in ("Proximal", "Intermediate", "Distal")] + \
    ["UpperLeg", "LowerLeg", "Foot", "Toes"]
BONES = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"] + [s + b for s in ("Left", "Right") for b in SIDE]
PARENT = {"Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
for s in ("Left", "Right"):
    PARENT.update({s + "Shoulder": "UpperChest", s + "UpperArm": s + "Shoulder", s + "LowerArm": s + "UpperArm", s + "Hand": s + "LowerArm",
                   s + "UpperLeg": "Hips", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg", s + "Toes": s + "Foot",
                   s + "ThumbMetacarpal": s + "Hand", s + "ThumbProximal": s + "ThumbMetacarpal", s + "ThumbDistal": s + "ThumbProximal"})
    for f in ("Index", "Middle", "Ring", "Little"):
        PARENT.update({s + f + "Proximal": s + "Hand", s + f + "Intermediate": s + f + "Proximal", s + f + "Distal": s + f + "Intermediate"})

fails, notes = [], []


def check(ok, msg):
    (notes if ok else fails).append(("ok   " if ok else "FAIL ") + msg)


def load(p):
    b = open(p, "rb").read()
    assert b[:4] == b"glTF"
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    return j, b[20 + n + 8:]


CT = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def acc(j, bin_, i):
    a = j["accessors"][i]; bv = j["bufferViews"][a["bufferView"]]
    dt = np.dtype(CT[a["componentType"]]); nc = NC[a["type"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0); st = bv.get("byteStride", 0)
    if st and st != dt.itemsize * nc:
        o = np.stack([np.frombuffer(bin_, dt, nc, off + k * st) for k in range(a["count"])])
    else:
        o = np.frombuffer(bin_, dt, a["count"] * nc, off).reshape(a["count"], nc)
    if a.get("normalized"):
        o = o.astype(float) / np.iinfo(dt).max
    return o


def mat(n):
    if "matrix" in n:
        return np.array(n["matrix"]).reshape(4, 4).T
    m = np.eye(4)
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m[:3, :3] = R * np.array(n.get("scale", [1, 1, 1])); m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


if not os.path.exists(PATH):
    print("FAIL no file", PATH); sys.exit(1)
j, bn = load(PATH)
nodes = j["nodes"]
par = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
name = {n.get("name"): i for i, n in enumerate(nodes)}


def world(i):
    m = mat(nodes[i])
    while i in par:
        i = par[i]; m = mat(nodes[i]) @ m
    return m


# triangles
tris = 0; parts = {}
for m in j["meshes"]:
    t = sum(j["accessors"][p["indices"]]["count"] // 3 for p in m["primitives"])
    parts[m["name"]] = t; tris += t
check(tris <= MAX_TRIS, f"triangles {tris} <= {MAX_TRIS}  {parts}")
check(tris >= 20000, f"not under-built: {tris} triangles")
# bones
check(all(b in name for b in BONES), f"all {len(BONES)} humanoid bones present; missing {[b for b in BONES if b not in name]}")
bad = [b for b, p in PARENT.items() if b in name and nodes[par.get(name[b], -1)].get("name") != p]
check(not bad, f"bone parents match SkeletonProfileHumanoid; wrong {bad}")
skinjoints = {nodes[i]["name"] for s in j.get("skins", []) for i in s["joints"]}
check(all(b in skinjoints for b in BONES), "all humanoid bones are skin joints")
# rest pose is a T pose, facing +Z, left is +X
if all(b in name for b in BONES):
    P = {b: world(name[b])[:3, 3] for b in BONES}
    for s, sg in (("Left", 1), ("Right", -1)):
        a = P[s + "LowerArm"] - P[s + "UpperArm"]; a /= np.linalg.norm(a)
        f = P[s + "Hand"] - P[s + "LowerArm"]; f /= np.linalg.norm(f)
        l = P[s + "LowerLeg"] - P[s + "UpperLeg"]; l /= np.linalg.norm(l)
        t = P[s + "Toes"] - P[s + "Foot"]
        check(a[0] * sg > .99 and f[0] * sg > .99, f"{s} arm straight out in rest (T pose): {np.round(a,2)} {np.round(f,2)}")
        check(l[1] < -.99, f"{s} leg vertical in rest: {np.round(l,2)}")
        check(t[2] > 0.05, f"{s} toes point to +Z: {np.round(t,3)}")
    hgt = P["Head"][1]
    check(1.4 < hgt < 1.75, f"head joint height {hgt:.3f} m (adult)")
    check(min(P["LeftFoot"][1], P["RightFoot"][1]) < .16, "feet near the ground")
# weights
for mi, m in enumerate(j["meshes"]):
    for p in m["primitives"]:
        at = p["attributes"]
        if "WEIGHTS_0" not in at:
            fails.append(f"FAIL {m['name']} is not skinned"); continue
        w = acc(j, bn, at["WEIGHTS_0"]).astype(float)
        check(abs(w.sum(1) - 1).max() < .02, f"{m['name']} weights sum to 1 (worst {abs(w.sum(1)-1).max():.3f})")
        check("WEIGHTS_1" not in at, f"{m['name']} at most 4 influences")
        pos = acc(j, bn, at["POSITION"])
        check(np.isfinite(pos).all(), f"{m['name']} positions finite")
        check("TANGENT" in at or "TEXCOORD_0" in at, f"{m['name']} has UVs")
# the face: shapes by name; closed lids cover the eyeball; the jaw opens; nothing below the face and no eyeball is moved by a shape
FACE = ["BlinkLeft", "BlinkRight", "LookDown", "LookUp", "Squint", "Wide", "BrowUp", "BrowDown", "JawOpen", "Stretch", "Sneer", "Press", "Smile"]
by = {m["name"]: m for m in j["meshes"]}


def first_hits(o, d, v, f):
    """For rays from points o in direction d: index of the nearest triangle hit, or -1."""
    a, e1, e2 = v[f[:, 0]], v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]; out = np.full(len(o), -1)
    h = np.cross(d, e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-14; inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
    for i, p in enumerate(o):
        s = p - a; u = (s * h).sum(1) * inv; q = np.cross(s, e1); w = (q @ d) * inv; k = (e2 * q).sum(1) * inv
        hit = ok & (u >= 0) & (w >= 0) & (u + w <= 1) & (k > 0); out[i] = np.where(hit, k, 9.0).argmin() if hit.any() else -1
    return out


hm = by.get("HeadMesh", {}); tn = hm.get("extras", {}).get("targetNames", [])
check(all(k in tn for k in FACE), f"head has the face shapes; missing {[k for k in FACE if k not in tn]}")
if all(k in tn for k in FACE):
    p = hm["primitives"][0]; hv = acc(j, bn, p["attributes"]["POSITION"]).astype(float); hf = acc(j, bn, p["indices"]).reshape(-1, 3).astype(int)
    jn = acc(j, bn, p["attributes"]["JOINTS_0"]).astype(int); hw = acc(j, bn, p["attributes"]["WEIGHTS_0"]).astype(float); jnames = [nodes[i]["name"] for i in j["skins"][0]["joints"]]
    wof = lambda b: (hw * (jn == jnames.index(b))).sum(1)
    D_ = {k: acc(j, bn, p["targets"][tn.index(k)]["POSITION"]).astype(float) for k in FACE}; eyes = wof("LeftEye") + wof("RightEye") > .5
    check(all(np.isfinite(d).all() for d in D_.values()), "face shapes finite")
    check(max(np.abs(d[eyes]).max() for d in D_.values()) < 1e-6, "no shape moves an eyeball")
    neck = hv[:, 1] < hv[eyes][:, 1].mean() - .16
    check(max(np.linalg.norm(d[neck], axis=1).max() for d in D_.values()) < .0005, f"no shape moves the neck ({neck.sum()} points)")
    jaw = np.linalg.norm(D_["JawOpen"], axis=1).max(); check(.010 < jaw < .030, f"jaw opens by {jaw*1000:.1f} mm")
    for s, sg in (("Left", 1), ("Right", -1)):
        e = eyes & (np.sign(hv[:, 0]) == sg); c = hv[e].mean(0); front = hv[e][:, 2].max()
        gx, gy = np.meshgrid(np.linspace(-.013, .013, 27), np.linspace(-.011, .011, 23)); o = np.c_[c[0] + gx.ravel(), c[1] + gy.ravel(), np.full(gx.size, front + .05)]
        isball = e[hf].all(1); seen = {}
        for k in (0, 1):
            hit = first_hits(o, np.array([0, 0, -1.0]), hv + k * D_["Blink" + s], hf); seen[k] = float(isball[hit][hit >= 0].mean())
        check(seen[0] > .15 and seen[1] < .02, f"{s} eye: {seen[0]*100:.0f} % of the middle is eyeball open, {seen[1]*100:.1f} % shut (under 2)")
        other = np.abs(D_["Blink" + s][np.sign(hv[:, 0]) == -sg]).max(); check(other < 1e-6, f"{s} blink leaves the other eye alone")
lm = by.get("LashMesh", {}); ln = lm.get("extras", {}).get("targetNames", [])
check(all(k in ln for k in ("BlinkLeft", "BlinkRight", "LookDown", "LookUp", "Squint", "Wide")), f"lashes go with the lids; have {ln}")
if lm and "targets" in lm["primitives"][0] and all(k in tn for k in FACE):
    lp = lm["primitives"][0]; lv = acc(j, bn, lp["attributes"]["POSITION"]).astype(float); lu = acc(j, bn, lp["attributes"]["TEXCOORD_0"]).astype(float); rootv = lu[:, 1] > lu[:, 1].max() - 1e-4
    for k in ("rest", "BlinkLeft", "BlinkRight"):
        a = lv + (0 if k == "rest" else acc(j, bn, lp["targets"][ln.index(k)]["POSITION"])); b = hv + (0 if k == "rest" else D_[k])
        g = np.unique(np.sort(np.concatenate([hf[:, [0, 1]], hf[:, [1, 2]], hf[:, [2, 0]]]), 1), axis=0); ga, gd = b[g[:, 0]], b[g[:, 1]] - b[g[:, 0]]
        far = max(float(np.linalg.norm(q - (ga + gd * np.clip(((q - ga) * gd).sum(1) / np.maximum((gd * gd).sum(1), 1e-12), 0, 1)[:, None]), axis=1).min()) for q in a[rootv])
        check(far < .0006, f"lash roots on an edge of the lid ({k}): furthest {far*1000:.2f} mm")
# textures
for mt in j.get("materials", []):
    pb = mt.get("pbrMetallicRoughness", {})
    if mt.get("alphaMode") == "BLEND":                      # hair: a colour with alpha, nothing else
        check("baseColorTexture" in pb, f"material {mt['name']} has baseColorTexture"); continue
    for k, where in (("baseColorTexture", pb), ("metallicRoughnessTexture", pb), ("normalTexture", mt)):
        check(k in where, f"material {mt['name']} has {k}")
for im in j.get("images", []):
    bv = j["bufferViews"][im["bufferView"]]
    I = Image.open(io.BytesIO(bn[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]))
    check(max(I.size) <= 4096 and max(I.size) >= 512, f"image {im.get('name')} {I.size}")
sz = os.path.getsize(PATH)
check(sz < 80e6, f"file {sz/1e6:.1f} MB")
print("\n".join(notes + fails)); print(f"{len(notes)} ok, {len(fails)} failed")
sys.exit(1 if fails else 0)
