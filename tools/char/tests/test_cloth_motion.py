#!/usr/bin/env python3
"""Is anything inside anything while the clothes move? Reads the frames game/tests/cloth_audit.gd keeps (--dump FILE) and asks, of the cloth
as simulated and of the plain skinned clothes it swings about (the "before"):

  .venv/bin/python -I tools/char/tests/test_cloth_motion.py DUMP.bin [DUMP.bin ...] [--json OUT] [--every N] [--worst K] [--jobs J] [--data CLOTH.bin] [--rows OUT]

  shirt in trousers   covered shirt points inside the trousers                                        at most 1.5 % (as test_layers)
  shirt in legs       share of the shirt's area inside the solid the trousers enclose                 at most 0.5 % (as test_layers)
  shirt in skin       covered shirt points inside neck, shoulders, upper arms                         at most 1.5 % (as test_layers)
  arm out of sleeve   upper-arm skin more than 1 mm outside the sleeve above its hem                  none (as test_layers), counted with a
                      point only when it is 2 mm out, as the moving sleeve is measured between its points
  sock out of leg     sock points above the hem that stand outside the trouser leg                    at most 1.5 %
  leg in shoe         trouser points more than 3 mm inside the outside of the shoe                     at most 1.5 % of those near it
  arm in shirt        points of elbow, forearm and hand more than 2 mm inside the body of the shirt    none

A limit holds when at least 99 % of the frames keep it and no frame is over three times it (a single drawn frame is 1/60 s); the skinned
clothes are measured beside it, so that "no worse than before" can be said of every number as well. With each number goes how deep the
deepest is, and how many frames have anything of the kind deeper than DEEP mm.
"""
import json, os, struct, sys
import numpy as np
from scipy.spatial import cKDTree
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")); sys.path.insert(0, os.path.join(ROOT, "tools/char/hero"))
import numba as nb
import engine_mesh as E
PRESET = "hero"
P = np.load(os.path.join(ROOT, "work/hero", PRESET, "parts.npz"), allow_pickle=True); CD = np.load(os.path.join(ROOT, "work/hero", PRESET, "cloth_data.npz")); G = E.Glb(os.path.join(ROOT, "game/char/hero/hero.glb")); C = E.C
_b = open(sys.argv[sys.argv.index("--data") + 1] if "--data" in sys.argv else os.path.join(ROOT, "game/char/hero/cloth.bin"), "rb"); _n = struct.unpack("<I", _b.read(4))[0]; H = json.loads(_b.read(_n)); _b.close()
NC, NF, NT, NTR = H["cloth"], H["follow"], H["all"], H["trousers"]
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)
TRI = CD["TRI"]; TT, TS = TRI[TRI[:, 0] < NTR], TRI[TRI[:, 0] >= NTR]
LIMITS = {"shirt in trousers": 1.5, "shirt in legs": .5, "shirt in skin": 1.5, "arm out of sleeve": 0.0, "sock out of leg": 1.5, "leg in shoe": 1.5, "arm in shirt": 0.0}
DEEP = 4.0


def top4(W):
    o = np.argsort(-W, axis=1)[:, :4]; w = np.take_along_axis(W, o, 1); return o, w / w.sum(1, keepdims=True)


def used_bone(j):
    """Index among the bones in the frame data of a joint, or of the nearest ancestor that is there."""
    while j is not None and j not in H["bones"]:
        j = G.parent[j]
    return H["bones"].index(j or "Hips")


REMAP = np.array([used_bone(j) for j in G.joints])
ARMS, SHOE = G.parts["ArmsMesh"], G.parts["ShoesMesh"]
KIND = P["skin_kind"]
arm_low = np.isin(np.array([("LowerArm" in j) or ("Hand" in j) or any(f in j for f in ("Thumb", "Index", "Middle", "Ring", "Little")) for j in G.joints])[ARMS["jn"]], True); arm_low = (ARMS["w"] * arm_low).sum(1)
SKIN_V = np.where(np.isin(KIND, (0, 1)) & (arm_low < .5))[0]; m = np.zeros(len(KIND), bool); m[SKIN_V] = True; SKIN_F = ARMS["f"][m[ARMS["f"]].all(1)]
SOCK = np.where(KIND == 3)[0]
side_of = lambda p: np.where(p["v"][:, 0] > 0, 1, -1)
WTS = np.zeros((NC, len(G.joints)))


def skin(part, M, idx=None):
    v, jn, w = part["v"], REMAP[part["jn"]], part["w"]
    if idx is not None:
        v, jn, w = v[idx], jn[idx], w[idx]
    B = np.einsum("vk,vkij->vij", w, M[jn]); return np.einsum("vij,vj->vi", B[:, :, :3], v) + B[:, :, 3]


def vnormals(x, f, n=None):
    out = np.zeros_like(x); c = np.cross(x[f[:, 1]] - x[f[:, 0]], x[f[:, 2]] - x[f[:, 0]])
    for k in range(3):
        for a in range(3):
            out[:, a] += np.bincount(f[:, k], c[:, a], len(x))
    return unit(out)


@nb.njit(cache=True, fastmath=True)
def winding(p, v, f):
    w = np.zeros(len(p))
    for i in range(len(p)):
        s = 0.0
        for t in range(len(f)):
            a0 = v[f[t, 0], 0] - p[i, 0]; a1 = v[f[t, 0], 1] - p[i, 1]; a2 = v[f[t, 0], 2] - p[i, 2]
            b0 = v[f[t, 1], 0] - p[i, 0]; b1 = v[f[t, 1], 1] - p[i, 1]; b2 = v[f[t, 1], 2] - p[i, 2]
            c0 = v[f[t, 2], 0] - p[i, 0]; c1 = v[f[t, 2], 1] - p[i, 1]; c2 = v[f[t, 2], 2] - p[i, 2]
            la = np.sqrt(a0 * a0 + a1 * a1 + a2 * a2); lb = np.sqrt(b0 * b0 + b1 * b1 + b2 * b2); lc = np.sqrt(c0 * c0 + c1 * c1 + c2 * c2)
            num = a0 * (b1 * c2 - b2 * c1) + a1 * (b2 * c0 - b0 * c2) + a2 * (b0 * c1 - b1 * c0)
            den = la * lb * lc + (a0 * b0 + a1 * b1 + a2 * b2) * lc + (b0 * c0 + b1 * c1 + b2 * c2) * la + (c0 * a0 + c1 * a1 + c2 * a2) * lb
            s += np.arctan2(num, den)
        w[i] = 2.0 * s / (4.0 * np.pi)
    return w


@nb.njit(cache=True, fastmath=True)
def outermost(o, d, v, f, far):
    """For every ray: distance of the farthest triangle hit nearer than `far`, or -1."""
    out = np.full(len(o), -1.0)
    for i in range(len(o)):
        for t in range(len(f)):
            e10 = v[f[t, 1], 0] - v[f[t, 0], 0]; e11 = v[f[t, 1], 1] - v[f[t, 0], 1]; e12 = v[f[t, 1], 2] - v[f[t, 0], 2]
            e20 = v[f[t, 2], 0] - v[f[t, 0], 0]; e21 = v[f[t, 2], 1] - v[f[t, 0], 1]; e22 = v[f[t, 2], 2] - v[f[t, 0], 2]
            h0 = d[i, 1] * e22 - d[i, 2] * e21; h1 = d[i, 2] * e20 - d[i, 0] * e22; h2 = d[i, 0] * e21 - d[i, 1] * e20
            det = e10 * h0 + e11 * h1 + e12 * h2
            if abs(det) < 1e-14:
                continue
            s0 = o[i, 0] - v[f[t, 0], 0]; s1 = o[i, 1] - v[f[t, 0], 1]; s2 = o[i, 2] - v[f[t, 0], 2]
            u = (s0 * h0 + s1 * h1 + s2 * h2) / det
            if u < 0.0 or u > 1.0:
                continue
            q0 = s1 * e12 - s2 * e11; q1 = s2 * e10 - s0 * e12; q2 = s0 * e11 - s1 * e10
            w = (d[i, 0] * q0 + d[i, 1] * q1 + d[i, 2] * q2) / det
            if w < 0.0 or u + w > 1.0:
                continue
            k = (e20 * q0 + e21 * q1 + e22 * q2) / det
            if k > 0.0 and k < far and k > out[i]:
                out[i] = k
    return out


TSIDE = np.where(CD["x0"][:NTR, 0] > 0, 1, -1); TLOW = CD["x0"][:NTR, 1] < .50


def legs(x, M):
    """Sock points above the hem outside the cloth: bad, all."""
    bad = tot = 0; worst = 0.0
    sv = skin(ARMS, M, SOCK); so = side_of(ARMS)[SOCK]
    for s, nm in ((1, "Left"), (-1, "Right")):
        k = H["bones"].index(nm + "LowerLeg"); Jk = J0[nm + "LowerLeg"]; Ja = J0[nm + "Foot"]
        a = M[k, :, :3] @ Jk + M[k, :, 3]; b = M[k, :, :3] @ Ja + M[k, :, 3]; ax = unit(b - a); L = np.linalg.norm(b - a)
        p = sv[so == s]; h = (p - a) @ ax; c = a + h[:, None] * ax; r = np.linalg.norm(p - c, axis=1); d = (p - c) / r[:, None]
        keep = (h > .25 * L) & (h < L + .02); p, h, c, r, d = p[keep], h[keep], c[keep], r[keep], d[keep]
        f = TT[(TSIDE[TT] == s).all(1) & TLOW[TT].all(1)]
        hit = outermost(c, d, x, f, .30)
        # where no cloth is hit the point is below the hem, or the cloth has gone through: the hem's height there tells
        hemv = HEM[s]; hh = (x[hemv] - a) @ ax; e1 = unit(np.cross(ax, [.31, .2, .9])); e2 = np.cross(ax, e1)
        ang = np.arctan2((x[hemv] - a) @ e2, (x[hemv] - a) @ e1); pa = np.arctan2(d @ e2, d @ e1)
        dif = np.abs(np.angle(np.exp(1j * (pa[:, None] - ang[None])))); hem = np.where(dif < .5, hh[None], 9.0).min(1); hem = np.where(hem > 8, hh.min(), hem)
        cov = h < hem - .006; out = np.where(hit < 0, True, hit < r - .001) & cov
        bad += int(out.sum()); tot += int(cov.sum())
        if out.any():
            worst = max(worst, float((r - np.maximum(hit, 0))[out].max()))
    return bad, tot, worst


J0 = {n: C @ P["GB_x"][i] for i, n in enumerate([str(b) for b in P["bones"]][:-3])}
_rim = np.where(CD["rim"][:NTR] & (CD["x0"][:NTR, 1] < .3))[0]; HEM = {s: _rim[TSIDE[_rim] == s] for s in (1, -1)}
_sv = SHOE["v"]; _key = np.unique(np.round(_sv * 1e5).astype(np.int64), axis=0, return_inverse=True)[1].ravel(); SHOE_W = np.zeros(_key.max() + 1, int); SHOE_W[_key] = np.arange(len(_sv)); SHOE_F = _key[SHOE["f"]]


def shoes(x, M):
    v = skin(SHOE, M)[SHOE_W]; n = vnormals(v, SHOE_F); up = None
    low = np.where(CD["x0"][:NTR, 1] < .22)[0]; d, i = cKDTree(v[OUTER]).query(x[low]); near = d < .03; o = OUTER[i]; sd = ((x[low] - v[o]) * n[o]).sum(1)
    bad = near & (sd < -.003) & (d < .02)
    return int(bad.sum()), int(near.sum()), float(-sd[bad].min()) if bad.any() else 0.0


def _outer():
    v = SHOE["v"][SHOE_W]; n = vnormals(v, SHOE_F); keep = np.zeros(len(v), bool)
    for s in (1, -1):
        m = v[:, 0] * s > 0; c = v[m].mean(0); o = ((v - c)[:, [0, 2]] * n[:, [0, 2]]).sum(1); keep |= m & (o > .01) & (v[:, 1] < .10)
    return np.where(keep)[0]


OUTER = _outer()


def layers(xt, xs, tn, sn_, M):
    """Shirt against trousers, as test_layers does it (there with the folded hems left out too)."""
    sx, snr = np.r_[xt, xt[TT].mean(1)], unit(np.r_[tn, tn[TT].mean(1)])
    d, i = cKDTree(sx).query(xs, k=4); w = 1 / (d + .002) ** 2; w /= w.sum(1, keepdims=True)
    sd = (((xs[:, None] - sx[i]) * snr[i]).sum(2) * w).sum(1); agree = ((snr[i] * w[:, :, None]).sum(1) * sn_).sum(1)
    above = (d[:, 0] > .03) & (np.abs(((xs - sx[i[:, 0]]) * snr[i[:, 0]]).sum(1)) < .5 * d[:, 0])
    k = H["bones"].index("Hips"); up = unit(M[k, :, :3] @ np.array([0, 1.0, 0])); top = (xt @ up).max()
    cov = ~above & (d[:, 0] < .08) & (xs @ up < top + .015) & (agree > .2); bad = cov & (sd < -.001)
    q = np.where(bad)[0]
    if len(q):
        bad[q[winding(xs[q], xt, TT) < .25]] = False
    tf = TS - NTR; cen = xs[tf].mean(1); ar = np.linalg.norm(np.cross(xs[tf[:, 1]] - xs[tf[:, 0]], xs[tf[:, 2]] - xs[tf[:, 0]]), axis=1)
    ins = cKDTree(sx).query(cen)[0] < .15
    z = np.where(ins)[0]; ins[z] = winding(cen[z], xt, TT) > .5
    return int(bad.sum()), int(cov.sum()), float(-sd[bad].min()) if bad.any() else 0.0, float(ar[ins].sum() / ar.sum())


def arms(xs, sn_, M):
    sv = skin(ARMS, M); n = vnormals(sv, ARMS["f"]); f = SKIN_F
    c, cn = sv[f].mean(1), unit(n[f].mean(1)); hv = skin(G.parts["HeadMesh"], M); hf = G.parts["HeadMesh"]["f"]; hn = vnormals(hv, hf)
    sx, sn = np.r_[c, hv[hf].mean(1)], np.r_[cn, unit(hn[hf].mean(1))]
    d, i = cKDTree(sx).query(xs); sd = ((xs - sx[i]) * sn[i]).sum(1); cov = (d < .03) & ((sn[i] * sn_).sum(1) > .2); bad = cov & (sd < -.0005)
    many, most = 0, 0.0; shirt_w = SW
    for s, g in (("Left", 1), ("Right", -1)):
        k = H["bones"].index(s + "UpperArm"); kl = H["bones"].index(s + "LowerArm"); o = M[k, :, :3] @ J0[s + "UpperArm"] + M[k, :, 3]; e = M[kl, :, :3] @ J0[s + "LowerArm"] + M[kl, :, 3]
        ax = e - o; L = np.linalg.norm(ax); ax = ax / L; e1 = unit(np.cross(ax, [.3, .2, 1.0])); e2 = np.cross(ax, e1); cyl = lambda p: ((p - o) @ ax, np.arctan2((p - o) @ e2, (p - o) @ e1), np.hypot((p - o) @ e1, (p - o) @ e2))
        sl = np.where(shirt_w[:, 0 if g > 0 else 1] > .8)[0]; a, th, _ = cyl(xs[sl]); fm = np.zeros(len(xs), bool); fm[sl] = True; f = (TS - NTR)[fm[TS - NTR].all(1)]
        cn2 = np.cross(xs[f[:, 1]] - xs[f[:, 0]], xs[f[:, 2]] - xs[f[:, 0]]); Pp = np.r_[xs[sl], xs[f].mean(1)]; Nn = np.r_[sn_[sl], unit(cn2)]
        kk = ARMV[g]; h, ths, r = cyl(sv[kk]); m = (h > .5 * L) & (h < 1.25 * L) & (r < .09); kk, h, ths = kk[m], h[m], ths[m]
        if not len(kk):
            continue
        hem = np.array([np.r_[a[np.abs(np.angle(np.exp(1j * (th - t)))) < .35], -9].max() for t in ths]); d2, i2 = cKDTree(Pp).query(sv[kk]); sd2 = ((sv[kk] - Pp[i2]) * Nn[i2]).sum(1)
        b2 = (h < hem - .003) & (sd2 > .002) & (d2 < .025); many += int(b2.sum()); most = max(most, float(sd2[b2].max()) if b2.any() else 0)
    return int(bad.sum()), int(cov.sum()), float(-sd[bad].min()) if bad.any() else 0.0, many, most


_g = G.parts["TshirtMesh"]; _x = CD["x0"][NTR:]; _i = cKDTree(_g["v"]).query(_x)[1]; _w = np.zeros((len(_x), len(G.joints)))
for _k in range(4):
    np.add.at(_w, (np.arange(len(_x)), _g["jn"][_i, _k]), _g["w"][_i, _k])
SW = np.c_[_w[:, [G.joints.index("LeftUpperArm"), G.joints.index("LeftLowerArm")]].sum(1), _w[:, [G.joints.index("RightUpperArm"), G.joints.index("RightLowerArm")]].sum(1)]
Jr = {n: C @ P["J"][i] for i, n in enumerate([str(b) for b in P["bones"]][:-3])}; ARMV = {}
for _s, _gn in (("Left", 1), ("Right", -1)):
    _r = P["skin_rest"] @ C.T; _a = Jr[_s + "LowerArm"] - Jr[_s + "UpperArm"]; _u = (_r - Jr[_s + "UpperArm"]) @ _a / (_a @ _a)
    ARMV[_gn] = np.where((KIND == 0) & (np.sign(_r[:, 0]) == _gn) & (_u > .62) & (_u < 1))[0]


FORE = np.where(np.isin(KIND, (0, 1)) & (arm_low > .5))[0][::3]


def armbody(xs, sn_, M):
    """Points of the arms from the elbow down inside the body of the shirt: how many, how deep the deepest."""
    f = TS - NTR; f = f[(SW[f].max(2) < .4).all(1)]; p = skin(ARMS, M, FORE); c = xs[f].mean(1); d, i = cKDTree(c).query(p, distance_upper_bound=.12); near = np.isfinite(d); many, most = 0, 0.0
    if near.any():
        q, j = p[near], i[near]; n = unit(np.cross(xs[f[j, 1]] - xs[f[j, 0]], xs[f[j, 2]] - xs[f[j, 0]])); sd = ((q - c[j]) * n).sum(1); k = np.where(sd < -.002)[0]
        if len(k):
            w = winding(q[k], xs, f); k = k[w > .5]; many = len(k); most = float(np.minimum(-sd[k], d[near][k]).max()) if many else 0.0
    return many, most


def frame(q):
    """All measures of one kept frame: {"before": {...}, "after": {...}}, each (bad, of, deepest mm)."""
    fr = q[NT * 8:].reshape(-1, 4); nbn = len(H["bones"]); M = fr[24:24 + 3 * nbn].reshape(nbn, 3, 4).astype(float)
    out = {}
    for nm, at in (("after", 0), ("before", NT * 4)):
        x = q[at:at + NT * 4].reshape(NT, 4)[:NC, :3].astype(float); n = np.r_[vnormals(x[:NTR], TT), vnormals(x[NTR:], TS - NTR)]
        xt, xs = x[:NTR], x[NTR:]; b, c, dp, area = layers(xt, xs, n[:NTR], n[NTR:], M); sb, sc, sd, many, most = arms(xs, n[NTR:], M); lb, lc, lw = legs(xt, M); ob, oc, od = shoes(xt, M); ab, ad = armbody(xs, n[NTR:], M)
        out[nm] = {"shirt in trousers": (100 * b / max(c, 1), dp * 1000), "shirt in legs": (100 * area, 0), "shirt in skin": (100 * sb / max(sc, 1), sd * 1000), "arm out of sleeve": (many, most * 1000), "sock out of leg": (100 * lb / max(lc, 1), lw * 1000), "leg in shoe": (100 * ob / max(oc, 1), od * 1000), "arm in shirt": (ab, ad * 1000)}
    return out


def load(path):
    b = open(path, "rb"); n = struct.unpack("<I", b.read(4))[0]; h = json.loads(b.read(n)); size = os.path.getsize(path) - 4 - n
    return h, np.memmap(path, "<f4", "r", 4 + n, (h["frames"], size // 4 // h["frames"]))


def _work(part):
    return [frame(np.array(load(path)[1][i])) for path, i in part]


if __name__ == "__main__":
    import multiprocessing as mp
    opt = lambda k, d: type(d)(sys.argv[sys.argv.index(k) + 1]) if k in sys.argv else d
    paths = [a for a in sys.argv[1:] if a.endswith(".bin") and sys.argv[sys.argv.index(a) - 1] != "--data"]; every, jobs = opt("--every", 1), opt("--jobs", 3); ids, names, plays = [], {}, 0
    for path in paths:
        h, a = load(path); ids += [(path, i) for i in range(0, h["frames"], every)]; plays += len(h["index"])
        for nm, at, cnt, *fs in h["index"]:
            for k in range(cnt):
                names[path, at + k] = f"{nm}:{fs[0][k] if fs else k}"
    frame(np.array(load(paths[0])[1][0]))                             # compile once
    parts = [[q for q in ids[k::jobs * 4]] for k in range(jobs * 4)]
    with mp.Pool(jobs) as pool:
        res = [None] * len(ids); got = pool.map(_work, parts)
    for k, g in enumerate(got):
        for j, r in zip(range(k, len(ids), jobs * 4), g):
            res[j] = r
    if "--rows" in sys.argv:                                          # every frame's own numbers, to put parts of a long measurement together
        json.dump([[names[i], {m: [float(x) for x in r["after"][m]] for m in LIMITS}] for i, r in zip(ids, res)], open(sys.argv[sys.argv.index("--rows") + 1], "w"))
    fails = 0; rep = {"dump": paths, "frames": len(ids), "measures": {}}
    print(f"{len(ids)} frames of {plays} plays")
    for m, lim in LIMITS.items():
        A = np.array([r["after"][m][0] for r in res]); B = np.array([r["before"][m][0] for r in res]); over = (A > lim + 1e-9).mean() * 100; ok = over <= 1.0 and A.max() <= max(3 * lim, 3 if lim == 0 else 0) + 1e-9; fails += not ok
        rep["measures"][m] = {"limit": lim, "over_pc": over, "mean": A.mean(), "p99": np.percentile(A, 99), "max": A.max(), "before_over_pc": (B > lim + 1e-9).mean() * 100, "before_mean": B.mean(), "before_p99": np.percentile(B, 99), "before_max": B.max(), "ok": bool(ok)}
        D = np.array([r["after"][m][1] for r in res]); E_ = np.array([r["before"][m][1] for r in res]); rep["measures"][m].update(any_pc=(A > 0).mean() * 100, deepest_mm=D.max(), deep_pc=(D > DEEP).mean() * 100, depth_p99_mm=np.percentile(D, 99), before_deepest_mm=E_.max(), before_deep_pc=(E_ > DEEP).mean() * 100)
        w = np.argsort(-A)[:opt("--worst", 3)]
        print(("ok   " if ok else "FAIL ") + f"{m:18s} limit {lim:4.1f}: over in {over:5.1f} % of frames, mean {A.mean():5.2f}, p99 {np.percentile(A, 99):6.2f}, most {A.max():6.2f}; any in {(A > 0).mean()*100:5.1f} %, deeper than {DEEP:.0f} mm in {(D > DEEP).mean()*100:5.1f} %, deepest {D.max():5.1f} mm | skinned only: over in {(B > lim + 1e-9).mean()*100:5.1f} %, mean {B.mean():5.2f}, p99 {np.percentile(B, 99):6.2f}, most {B.max():6.2f} | worst: " + ", ".join(f"{names[ids[j]]} ({A[j]:.1f}, {res[j]['after'][m][1]:.0f} mm)" for j in w))
    if "--json" in sys.argv:
        json.dump(rep, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1, default=float)
    print("failed", fails, "of", len(LIMITS)); sys.exit(int(fails > 0))
