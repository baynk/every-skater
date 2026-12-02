#!/usr/bin/env python3
"""Stage 6: write the game file.

  .venv/bin/python -I tools/char/hero/glb.py PRESET OUT.glb

Skeleton: Godot SkeletonProfileHumanoid names and the profile's own rest rotations, so clips made for the profile drop
straight on. Node rest is a T pose; the meshes were draped in a slight crouch with the arms in an A (a better place to
simulate cloth and a fairer middle of the range for skinning), and the inverse bind matrices account for the difference.
Corrective shapes, one left and one right of each: trousers Crouch (knee bent) and Straight (knee straight); T-shirt ArmsUp and Down (arm raised,
hanging), Bend and Lap (hip bent), Hang (hip straight), Back (chest facing the sky). rigmath._drivers says when each is on.
The head has the face shapes of head.py; game/src/anim/face_life.gd moves them.
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from PIL import Image
import meshutil as M, presets, rigmath as R
preset, dst = sys.argv[1:3]; P = presets.PRESETS[preset]
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "work/hero", preset); TEX = OUT + "/tex"
D = np.load(OUT + "/parts.npz"); X = np.load(OUT + "/extra.npz")
BONES = [str(b) for b in D["bones"]]; names = BONES[:-3]; ix = BONES.index
J = {n: D["J"][i].astype(float) for i, n in enumerate(names)}
ENDS = {str(n): D["J_ends"][i] for i, n in enumerate(D["J_endn"])}
RB = {n: D["GB_R"][i] for i, n in enumerate(names)}; XB = {n: D["GB_x"][i] for i, n in enumerate(names)}
C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0.0]])                     # Blender axes -> glTF axes
REF = json.load(open(HERE + "/humanoid.json"))


def gref(b):
    L = np.array([REF[b]["x"], REF[b]["y"], REF[b]["z"]]).T
    return gref(REF[b]["parent"]) @ L if REF[b]["parent"] else L


def between(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    v = np.cross(a, b); s = np.linalg.norm(v)
    return np.eye(3) if s < 1e-9 else R.rot(v, np.degrees(np.arctan2(s, a @ b)))


def two(a1, a2, b1, b2):
    """Rotation taking direction a1 exactly to b1, and a2 as near as possible to b2."""
    def fr(u, v):
        u = u / np.linalg.norm(u); v = v - u * (u @ v); v /= np.linalg.norm(v); return np.stack([u, v, np.cross(u, v)], 1)
    return fr(b1, b2) @ fr(a1, a2).T


# ---------------------------------------------------------------- T pose, as world rotations away from the A-pose body
RT = {n: np.eye(3) for n in names}
fwd = np.array([0, -1.0, 0]); dn = np.array([0, 0, -1.0])
info = {}
for s, sg in (("Left", 1), ("Right", -1)):
    out = np.array([sg, 0, 0.0])
    a = J[s + "LowerArm"] - J[s + "UpperArm"]; RT[s + "UpperArm"] = between(a, out)
    a = J[s + "Hand"] - J[s + "LowerArm"]; RT[s + "LowerArm"] = between(a, out)
    palm = two(J[s + "MiddleProximal"] - J[s + "Hand"], J[s + "IndexProximal"] - J[s + "LittleProximal"], out, fwd)
    rel = palm @ RT[s + "LowerArm"].T; info[s + " hand turn"] = np.degrees(np.arccos(np.clip((np.trace(rel) - 1) / 2, -1, 1)))
    RT[s + "Hand"] = palm
    for f in ("Index", "Middle", "Ring", "Little"):
        ch = [s + f + k for k in ("Proximal", "Intermediate", "Distal")]
        pts = [J[c] for c in ch] + [ENDS.get(s + f + "End", J[ch[2]] + (J[ch[2]] - J[ch[1]]))]
        for c, p0, p1 in zip(ch, pts[:-1], pts[1:]):
            RT[c] = between(palm @ (p1 - p0), out) @ palm
    ch = [s + "Thumb" + k for k in ("Metacarpal", "Proximal", "Distal")]
    pts = [J[c] for c in ch] + [ENDS.get(s + "ThumbEnd", J[ch[2]] + (J[ch[2]] - J[ch[1]]))]
    for c, p0, p1 in zip(ch, pts[:-1], pts[1:]):
        RT[c] = between(palm @ (p1 - p0), C.T @ gref(c)[:, 1]) @ palm
    RT[s + "UpperLeg"] = between(J[s + "LowerLeg"] - J[s + "UpperLeg"], dn); RT[s + "LowerLeg"] = between(J[s + "Foot"] - J[s + "LowerLeg"], dn)
    f = J[s + "Toes"] - J[s + "Foot"]; f = np.array([f[0], f[1], 0]); RT[s + "Foot"] = between(f, fwd); RT[s + "Toes"] = RT[s + "Foot"]
XT = {}
for b in R.ORDER:
    p = R.PARENT[b]
    XT[b] = J[b].copy() if p is None else XT[p] + RT[p] @ (J[b] - J[p])
dz = min(J["LeftFoot"][2] - XT["LeftFoot"][2], J["RightFoot"][2] - XT["RightFoot"][2])
XT = {b: x + [0, 0, dz] for b, x in XT.items()}
for i, e in enumerate(("LeftEye", "RightEye")):
    XT[e] = XT["Head"] + D["eyes"][i] - J["Head"]
XT["Jaw"] = XT["Head"] + D["jaw"] - J["Head"]
np.savez(OUT + "/rig_T.npz", names=np.array(names), RT=np.array([RT[n] for n in names]), XT=np.array([XT[n] for n in names]), J=D["J"])
PAR = dict(R.PARENT); PAR.update({"Jaw": "Head", "LeftEye": "Head", "RightEye": "Head"})
MT, IB = {}, {}
for b in BONES:
    src = b if b in names else "Head"
    Pb = gref(b)
    m = np.eye(4); m[:3, :3] = Pb; m[:3, 3] = C @ XT[b]; MT[b] = m
    Rr = RT[src] @ RB[src].T; g = np.eye(4); g[:3, :3] = C @ Rr @ C.T; g[:3, 3] = C @ (XT[src] - Rr @ XB[src])
    IB[b] = np.linalg.inv(m) @ g
print("hand turned from forearm in T:", {k: round(float(v), 1) for k, v in info.items()})
# ---------------------------------------------------------------- file
g = M.GLB(); j = g.j
j["asset"]["copyright"] = "Head: Microsoft Rocketbox (MIT). Body, hands: MakeHuman/MPFB output (CC0). Skin maps: MakeHuman community, MindFront (CC0). Shoes: scan by inciprocal (CC BY 4.0), recoloured, marks removed. Beanie: scan by arkify (CC BY 4.0), label removed. Clothes: made in this project."
nid = {"Root": 0}; j["nodes"].append({"name": "Root", "children": []})
for b in BONES:
    nid[b] = len(j["nodes"]); j["nodes"].append({"name": b})
for b in BONES:
    p = PAR[b]; pm = np.eye(4) if p is None else MT[p]
    L = np.linalg.inv(pm) @ MT[b]
    n = j["nodes"][nid[b]]; n["translation"] = [float(x) for x in L[:3, 3]]; n["rotation"] = [float(x) for x in M.quat(L[:3, :3])]
    j["nodes"][nid[p] if p else 0].setdefault("children", []).append(nid[b])
j["scenes"][0]["nodes"].append(0)
ibm = np.array([np.eye(4)] + [IB[b] for b in BONES]).transpose(0, 2, 1).reshape(-1, 16)
j["skins"].append({"name": "Skeleton", "skeleton": 0, "joints": [0] + [nid[b] for b in BONES], "inverseBindMatrices": g.acc(ibm, 5126, "MAT4")})


def im(p):
    return np.asarray(Image.open(p).convert("RGB"))


def material(name, key, double=False, albedo=None, q=93, bump=1.0):
    a = g.image(name + "_albedo", M.jpg(im(f"{TEX}/{albedo or key + '_albedo.png'}"), q), "image/jpeg")
    n = g.image(name + "_normal", M.png(im(f"{TEX}/{key}_normal.png")), "image/png")
    o = g.image(name + "_orm", M.jpg(im(f"{TEX}/{key}_orm.png"), 92), "image/jpeg")
    j["materials"].append({"name": name, "doubleSided": bool(double), "normalTexture": {"index": n, "scale": bump}, "occlusionTexture": {"index": o},
                           "pbrMetallicRoughness": {"baseColorTexture": {"index": a}, "metallicRoughnessTexture": {"index": o}, "metallicFactor": 0.0, "roughnessFactor": 1.0}})
    return len(j["materials"]) - 1


def hair(name, key):
    a = g.image(name + "_albedo", open(f"{TEX}/{key}_albedo.png", "rb").read(), "image/png")
    j["materials"].append({"name": name, "doubleSided": True, "alphaMode": "BLEND", "pbrMetallicRoughness": {"baseColorTexture": {"index": a}, "metallicFactor": 0.0, "roughnessFactor": 0.9}})
    return len(j["materials"]) - 1


def part(name, v, n, f, uv, W, mat, morphs=()):
    name = name + "Mesh"                                              # "Head" is already a bone
    """morphs: list of (name, dv, dn)."""
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    # drop vertices no triangle uses
    used = np.zeros(len(v), bool); used[f] = True; mp = np.cumsum(used) - 1
    v, n, uv, W, f = v[used], n[used], uv[used], W[used], mp[f]
    T = M.tangents(v, n, uv, f)
    o, w = M.limit4(W)
    prim = {"attributes": {"POSITION": g.acc(v @ C.T, 5126, "VEC3", 34962, True), "NORMAL": g.acc(n @ C.T, 5126, "VEC3", 34962), "TANGENT": g.acc(np.c_[T[:, :3] @ C.T, T[:, 3]], 5126, "VEC4", 34962),
                           "TEXCOORD_0": g.acc(np.c_[uv[:, 0], 1 - uv[:, 1]], 5126, "VEC2", 34962), "JOINTS_0": g.acc(o + 1, 5121, "VEC4", 34962), "WEIGHTS_0": g.acc(w, 5126, "VEC4", 34962)},
            "indices": g.acc(f.ravel(), 5123 if len(v) < 65535 else 5125, "SCALAR", 34963), "material": mat, "mode": 4}
    mesh = {"name": name, "primitives": [prim]}
    if morphs:
        prim["targets"] = [{"POSITION": g.acc(dv[used] @ C.T, 5126, "VEC3", 34962, True), "NORMAL": g.acc(dn_[used] @ C.T, 5126, "VEC3", 34962)} for _, dv, dn_ in morphs]
        mesh["weights"] = [0.0] * len(morphs); mesh["extras"] = {"targetNames": [m[0] for m in morphs]}
    j["meshes"].append(mesh); j["nodes"].append({"name": name, "mesh": len(j["meshes"]) - 1, "skin": 0}); j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    print(f"{name:9s} {len(v):6d} verts {len(f):6d} tris  shapes {[m[0] for m in morphs]}")
    return len(f)


tot = 0
for key, nm in (("trousers", "Trousers"), ("tshirt", "Tshirt")):
    ms = [(k[len(key) + 3:], D[k], D[key + "_mn_" + k[len(key) + 3:]]) for k in D.files if k.startswith(key + "_m_") and k[len(key) + 3:] not in P.get("drop_shapes", ())]
    tot += part(nm, D[key + "_v"], D[key + "_n"], D[key + "_f"], D[key + "_uv"], D[key + "_W"], material(nm, key, True), ms)
tot += part("Head", X["head_v"], X["head_n"], X["head_f"], X["head_uv"], X["head_W"], material("Head", "head", False, q=95), [(k[7:], X[k], X["head_mn_" + k[7:]]) for k in X.files if k.startswith("head_m_")])
tot += part("Arms", D["skin_v"], D["skin_n"], D["skin_f"], X["skin_uv"], D["skin_W"], material("Skin", "skin", False, bump=.5))
tot += part("Beanie", X["hat_v"], X["hat_n"], X["hat_f"], X["hat_uv"], X["hat_W"], material("Beanie", "hat", True, albedo="hat_albedo_tinted.png", bump=.75))
if "tab_v" in X.files:
    tot += part("Tab", X["tab_v"], X["tab_n"], X["tab_f"], X["tab_uv"], X["tab_W"], material("Tab", "tab", True))
tot += part("Lash", X["lash_v"], X["lash_n"], X["lash_f"], X["lash_uv"], X["lash_W"], hair("Lash", "lash"), [(k[7:], X[k], X["lash_mn_" + k[7:]]) for k in X.files if k.startswith("lash_m_")])
tot += part("Shoes", X["shoes_v"], X["shoes_n"], X["shoes_f"], X["shoes_uv"], X["shoes_W"], material("Shoes", "shoes", False))
os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
g.save(dst)
print("total", tot, "tris;", round(os.path.getsize(dst) / 1e6, 1), "MB", dst)
