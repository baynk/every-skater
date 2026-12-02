"""Stage 2: level meshes -> what the art pipeline works on.

Drops stand-ins (by slot and by the names the level gives its collision), charts everything else for the
lightmap, finds convex edges, computes tangents. Writes work/art/geo/world.npz and world.json.
Nothing here knows a coordinate: only slot names, zone names, object names and rules.
"""
import argparse
import json
import os
import sys
import time

import numpy as np
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import charts
import doubled
import zfight
import raster
import refit
import things
from world import LEVEL, WORK, World, source_hash

PAGE = 2048
PAD = 3
GROW = 1.0                                  # texels round a chart that also get light, for bilinear reads
ALWAYS_DROP = {"bark", "glass", "lamp_glass", "river_bed", "water"}
DROP_OBJECTS = {"Lamp post": (0.25, 1.6)}      # name: (grow sideways, grow up)
FAR_ZONES = {"bounds"}
COARSE_SLOTS = {"slate": 0.3, "timber": 0.45}


def collision():
    col = json.load(open(os.path.join(LEVEL, "col.json")))
    tri = np.fromfile(os.path.join(LEVEL, "col.bin"), "<f4").reshape(-1, 3, 3).astype(np.float64)
    return col, tri


def objects(col, tri, name):
    """Separate pieces of a named collision object: [(min, max, centre)]."""
    out = []
    for o in col["objects"]:
        if o["name"] != name:
            continue
        idx = np.concatenate([np.arange(a, a + n) for a, n in o["ranges"]])
        p = tri[idx]
        k = np.round(p.reshape(-1, 3) * 1000).astype(np.int64)
        _, inv = np.unique(k, axis=0, return_inverse=True)
        T = inv.reshape(-1, 3)
        lab = charts.components(T, T.max() + 1)
        cen = {}
        for l in np.unique(lab):
            q = p[lab == l].reshape(-1, 3)
            cen[l] = (q.min(0), q.max(0))
        # pieces that touch in plan are one thing (a lamp's foot and its post)
        boxes = list(cen.values())
        while boxes:
            lo, hi = boxes.pop()
            again = True
            while again:
                again = False
                for i, (a, b) in enumerate(boxes):
                    if np.all(a <= hi + 0.02) and np.all(b >= lo - 0.02):
                        lo, hi = np.minimum(lo, a), np.maximum(hi, b)
                        boxes.pop(i)
                        again = True
                        break
            out.append((lo, hi))
    return out


def walkable(col, tri, skip=()):
    """Points about a metre apart on everything that can be stood on (skip: words in the names of objects that nobody reaches)."""
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    A = np.linalg.norm(n, axis=1) * 0.5
    up = n[:, 1] / np.maximum(2 * A, 1e-12)
    zone_bad = set()
    for o in col["objects"]:
        if o["zone"] in FAR_ZONES or any(k in o["name"] for k in skip):
            for a, k in o["ranges"]:
                zone_bad.update(range(a, a + k))
    ok = up > 0.6
    if zone_bad:
        ok[np.array(sorted(zone_bad))] = False
    rng = np.random.default_rng(5)
    t = tri[ok]
    a = A[ok]
    reps = np.maximum(1, np.ceil(a * 1.5)).astype(int)
    i = np.repeat(np.arange(len(t)), reps)
    r1, r2 = np.sqrt(rng.random(len(i))), rng.random(len(i))
    return t[i, 0] * (1 - r1)[:, None] + t[i, 1] * (r1 * (1 - r2))[:, None] + t[i, 2] * (r1 * r2)[:, None]


def standins(w, chart_of_tri, s, col, tri):
    """Boolean per triangle: part of a stand-in that the art desk replaces, and what it stood for."""
    drop = np.zeros(len(w.T), bool)
    info = {"trees": json.load(open(os.path.join(LEVEL, "meta.json")))["trees"], "woods": [], "lamps": [], "panes": [], "water": []}
    name = np.array(w.slots)[w.slot]
    zone = np.array(w.zones)[w.zone]
    for sl in ALWAYS_DROP:
        drop |= name == sl
    # crowns: lumps of "leaves" that are neither flat nor lying
    n = int(chart_of_tri.max()) + 1
    up = np.abs(np.bincount(chart_of_tri, _fn(w)[:, 1] * w.tri_area(), n) / np.maximum(s["area"], 1e-9))
    lump = (s["vhi"][:, 1] - s["vlo"][:, 1] > 0.5) & (up < 0.8)
    drop |= (name == "leaves") & lump[chart_of_tri]
    for nm, (gx, gy) in DROP_OBJECTS.items():
        cen = w.V[w.T].mean(1)
        for lo, hi in objects(col, tri, nm):
            base = [float((lo[0] + hi[0]) / 2), float(lo[1]), float((lo[2] + hi[2]) / 2)]
            info["lamps"].append({"pos": base, "h": float(hi[1] - lo[1]), "r": float((hi[0] - lo[0]) / 2)})
            inside = np.all(cen[:, [0, 2]] > lo[[0, 2]] - gx, axis=1) & np.all(cen[:, [0, 2]] < hi[[0, 2]] + gx, axis=1) & (cen[:, 1] > lo[1] - 0.05) & (cen[:, 1] < hi[1] + gy)
            small = (s["vhi"] - s["vlo"])[chart_of_tri][:, [0, 2]].max(1) < 1.2
            drop |= inside & small
    # odd leaves of a stand-in's crown, up in the air beside its trunk
    cen = w.V[w.T].mean(1)
    for t in info["trees"]:
        drop |= (name == "leaves") & (np.hypot(cen[:, 0] - t["pos"][0], cen[:, 2] - t["pos"][2]) < 8.0) & (cen[:, 1] > t["pos"][1] + 2.5)
    for k in np.unique(chart_of_tri[(name == "bark") & (zone == "bounds")]):
        lo, hi = s["vlo"][k], s["vhi"][k]
        info["woods"].append([float((lo[0] + hi[0]) / 2), float(lo[1]), float((lo[2] + hi[2]) / 2)])
    for k in np.unique(chart_of_tri[name == "glass"]):
        t = np.flatnonzero(chart_of_tri == k)
        info["panes"].append({"tris": w.V[w.T[t]].reshape(-1, 9).round(5).tolist(), "n": _fn(w)[t[0]].round(5).tolist(), "zone": str(zone[t[0]])})
    for k in np.unique(chart_of_tri[name == "water"]):
        t = np.flatnonzero(chart_of_tri == k)
        info["water"].append({"tris": w.V[w.T[t]].reshape(-1, 9).round(4).tolist()})
    # in the far zone every leaf is a stand-in's, and the walls that box the river in stand for its banks
    drop |= (name == "leaves") & (zone == "bounds")
    if info["water"]:
        sheets = [np.array(q["tris"]).reshape(-1, 3) for q in info["water"]]
        big = max(sheets, key=lambda q: np.ptp(q[:, 0]) * np.ptp(q[:, 2]))
        lo, hi = big.min(0), big.max(0)
        site = w.V[w.T[zone != "bounds"]].reshape(-1, 3)
        c = w.V[w.T].mean(1)
        out = (zone == "bounds") & (name == "stone_wall")
        beyond = (c[:, 2] > site[:, 2].max() + 1.0) | (site[:, 2].min() - 1.0 > c[:, 2])
        rim = (c[:, 0] < lo[0] + 0.5) | (c[:, 0] > hi[0] - 0.5) | (c[:, 2] > hi[2] - 0.5) | (c[:, 2] < lo[2] - 0.5)
        drop |= out & beyond & rim & (c[:, 1] < 12)
    drop |= roof_bars(w, name, info)
    # what stands about is built anew in the same size (things.py); a kind it does not know stays what the level made of it
    meta = json.load(open(os.path.join(LEVEL, "meta.json")))
    drop |= things.replaced(w.V, w.T, name == "prop", meta.get("props", []))
    return drop, info


def roof_bars(w, name, info):
    """Plain twelve-triangle bars of dark steel high up in a tall room stand for roof steel: the art builds real members in their place."""
    m = json.load(open(os.path.join(LEVEL, "meta.json")))
    info["bars"] = []
    out = np.zeros(len(w.T), bool)
    k = np.flatnonzero(name == "steel_dark")
    if not len(k):
        return out
    T = charts.weld(w, uv=False)[w.T[k]]
    # bars that only touch are told apart by their own vertices: use the plain index first
    lab = charts.components(T, int(T.max()) + 1)
    for l in np.unique(lab):
        t = k[lab == l]
        if len(t) != 12:
            continue
        p = w.V[w.T[t]].reshape(-1, 3)
        u = np.unique(np.round(p, 4), axis=0)
        if not 8 <= len(u) <= 14:
            continue
        lo, hi = p.min(0), p.max(0)
        room = [v for v in m.get("volumes", []) if v["box"][1][1] - v["box"][0][1] > 9 and np.all(lo > np.array(v["box"][0]) - 0.6) and np.all(hi < np.array(v["box"][1]) + 0.6)]
        if not room or lo[1] < room[0]["box"][0][1] + 9:
            continue
        c = u.mean(0)
        d = u - c
        ax = np.linalg.svd(d)[2][0]
        e = d @ ax
        L = float(np.ptp(e))
        r = d - np.outer(e, ax)
        # width across (horizontal) and height (the other way)
        s = np.cross(ax, [0, 1.0, 0])
        s = s / np.linalg.norm(s) if np.linalg.norm(s) > 1e-3 else np.array([1.0, 0, 0])
        v = np.cross(s, ax)
        out[t] = True
        info["bars"].append({"p": (c - ax * L / 2).round(4).tolist(), "q": (c + ax * L / 2).round(4).tolist(), "size": [float(np.ptp(r @ s)), float(np.ptp(r @ v))]})
    return out


def _fn(w):
    v = w.V[w.T]
    f = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    return f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)


def bevels(w, keep, maxw=0.024):
    """Triangles of the narrow strips that round off convex edges."""
    v = w.V[w.T]
    e = np.stack([np.linalg.norm(v[:, (k + 1) % 3] - v[:, k], axis=1) for k in range(3)], 1)
    A = w.tri_area()
    alt = 2 * A / np.maximum(e.max(1), 1e-9)
    cand = keep & (alt < maxw) & (e.max(1) > 3.0 * alt) & (np.median(e, axis=1) > 0.03)
    # convex: the corner of the neighbour's face lies below this face's plane on both sides. Only edges along the strip count, not its ends
    T = charts.weld(w, uv=False)[w.T]
    fn = _fn(w)
    ed = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1)
    f = np.tile(np.arange(len(T)), 3)
    far = (2 * A[:, None] / np.maximum(e, 1e-9)).T.ravel() > maxw          # the third corner lies further from this edge than a strip is wide
    _, inv = np.unique(ed, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    o = np.argsort(inv, kind="stable")
    same = inv[o][1:] == inv[o][:-1]
    a, b = f[o][:-1][same], f[o][1:][same]
    fa, fb = far[o][:-1][same], far[o][1:][same]
    cen = v.mean(1)
    cvx = np.zeros(len(T))
    turn = np.zeros(len(T))
    for x, y, no in ((a, b, fa), (b, a, fb)):
        ang = 1 - (fn[x] * fn[y]).sum(1)
        side = ((cen[y] - cen[x]) * fn[x]).sum(1)
        big = (ang > 0.015) & ~no
        np.add.at(cvx, x[big], -np.sign(side[big]))
        np.maximum.at(turn, x[~no], ang[~no])
    return cand & (cvx > 0) & (turn > 0.015)


def near_edges(p, edges, d=0.035):
    """Which points lie on an edge that can be ground."""
    pts = []
    for e in edges:
        q = np.array(e["pts"], float)
        if e.get("closed"):
            q = np.vstack([q, q[:1]])
        for a, b in zip(q[:-1], q[1:]):
            L = np.linalg.norm(b - a)
            n = max(2, int(L / 0.025))
            pts.append(a + (b - a) * np.linspace(0, 1, n)[:, None])
    k = cKDTree(np.vstack(pts))
    dist, _ = k.query(p, distance_upper_bound=d)
    return np.isfinite(dist)


BLOCKS = {"granite", "granite_nosing", "conc_pale", "marble", "steel_nosing"}


def block_axis(w, chart, keep):
    """Per triangle: code of the long horizontal axis of the solid it belongs to (0 none, else 1 + angle / pi * 254).
    Masonry joints are planes across that axis, so they run from a ledge's top down its face."""
    T = charts.weld(w, uv=False)[w.T]
    name = np.array(w.slots)[w.slot]
    out = np.zeros(len(w.T), np.int64)
    fn = _fn(w)
    A = w.tri_area()
    for sl in BLOCKS:
        m = np.flatnonzero(keep & (name == sl))
        if not len(m):
            continue
        lab = charts.components(T[m], int(T.max()) + 1)
        order = np.argsort(lab, kind="stable")
        ls = lab[order]
        for l in np.unique(lab):
            t = m[order[np.searchsorted(ls, l):np.searchsorted(ls, l, side="right")]]
            up = np.abs(fn[t, 1])
            if A[t][up < 0.5].sum() < 0.12 * A[t].sum():
                continue                                 # a sheet lying on the ground, not a block
            p = w.V[w.T[t]].reshape(-1, 3)[:, [0, 2]]
            q = p - p.mean(0)
            best, ang = None, 0.0
            for a in np.linspace(0, np.pi, 37)[:-1]:
                e = np.ptp(q @ np.array([np.cos(a), np.sin(a)])), np.ptp(q @ np.array([-np.sin(a), np.cos(a)]))
                if best is None or e[0] - e[1] > best + 1e-4:
                    best, ang = e[0] - e[1], a
            e = np.ptp(q @ np.array([np.cos(ang), np.sin(ang)])), np.ptp(q @ np.array([-np.sin(ang), np.cos(ang)]))
            # is it straight? the vertices of a ring or an arc fill their box badly: then leave it to UV0
            side = t[up < 0.5]
            d = np.array([np.cos(ang), np.sin(ang)])
            al = np.abs(fn[side][:, [0, 2]] @ d)
            straight = (A[side] * ((al < 0.12) | (al > 0.9))).sum() / max(A[side].sum(), 1e-9)
            if straight > 0.85 and e[0] > 1.3 * e[1]:
                out[t] = 1 + int(round(ang / np.pi * 254)) % 254
            elif straight > 0.85:
                out[t] = 1
    return out


def density(w, chart, s, walk, keep):
    """Texel density factor per chart."""
    n = int(chart.max()) + 1
    name = np.array(w.slots)[w.slot]
    zone = np.array(w.zones)[w.zone]
    A = w.tri_area()
    v = w.V[w.T]
    k = cKDTree(walk)
    samp = np.stack([v.mean(1)] + [v[:, i] * 0.8 + v.mean(1) * 0.2 for i in range(3)], 1)
    d = np.stack([k.query(samp[:, i], distance_upper_bound=12.0)[0] for i in range(4)], 1).min(1)
    ok = chart >= 0
    near = np.bincount(chart[ok], (A * (d < 3.2))[ok], n) / np.maximum(s["area"], 1e-9)
    mind = np.full(n, 99.0)
    np.minimum.at(mind, chart[ok], np.where(np.isfinite(d), d, 99.0)[ok])
    f = np.where(near > 0.12, 1.0, np.where(mind < 4.0, 0.75, np.where(mind < 9.0, 0.5, 0.3)))
    for c in np.unique(chart[ok & np.isin(zone, list(FAR_ZONES))]):
        f[c] = min(f[c], 0.28)
    for sl, g in COARSE_SLOTS.items():
        for c in np.unique(chart[ok & (name == sl)]):
            f[c] = min(f[c], g)
    return f


def build(pages=4, zones=None, verbose=True):
    t0 = time.time()
    say = lambda *a: verbose and print("%6.1fs" % (time.time() - t0), *a, flush=True)
    w = World.load(zones=zones)
    refit.fit(w, say=say)
    refit.courses(w, say=say)
    refit.tubes(w, say=say)
    refit.unroll(w, say=say)
    refit.heal(w, say=say)
    col, tri = collision()
    edges = json.load(open(os.path.join(LEVEL, "edges.json")))
    ch0 = charts.find(w)
    s0 = charts.summary(w, ch0)
    drop, info = standins(w, ch0, s0, col, tri)
    say(len(w.T), "triangles,", int(drop.sum()), "dropped;", len(info["trees"]), "trees", len(info["lamps"]), "lamps", len(info["panes"]), "panes", len(info["woods"]), "woods")
    keep = ~drop & (w.tri_area() > 1e-9)
    twice, low = doubled.find(w.V, w.T, keep)
    say(int(twice.sum()), "triangles lie wholly in others, %.1f m2;" % w.tri_area()[twice].sum(), int(low.sum()), "partly, %.1f m2" % w.tri_area()[low].sum())
    keep &= ~twice
    doubled.sink(w, np.flatnonzero(low))
    for _ in range(4):                                                        # what goes down may land on something that went down before
        rest = zfight.leftover(w.V, w.T, keep)
        if not len(rest):
            break
        say(len(rest), "more that share less of their plane, %.2f m2" % w.tri_area()[rest].sum())
        doubled.sink(w, rest)
    ch = charts.find(w, keep)
    s = charts.summary(w, ch)
    th = charts.thin(w, ch)
    say(int(ch.max()) + 1, "charts,", int(th.sum()), "thin")
    f = density(w, ch, s, walkable(col, tri), keep)
    bev = bevels(w, keep & ~np.where(ch >= 0, th[ch], False))
    say(int(bev.sum()), "bevel triangles, %.1f m2" % w.tri_area()[bev].sum())
    tan = charts.tangents(w)
    axis = block_axis(w, ch, keep)

    # vertices are split where a chart or the bevel flag changes
    tri_ids = np.flatnonzero(keep)
    key = np.stack([w.T[tri_ids].ravel(), np.repeat(ch[tri_ids], 3), np.repeat(bev[tri_ids].astype(np.int64), 3), np.repeat(axis[tri_ids], 3), np.repeat(w.band[tri_ids], 3)], 1)
    u, inv = np.unique(key, axis=0, return_inverse=True)
    T = inv.reshape(-1, 3)
    vi, vc, vb = u[:, 0], u[:, 1], u[:, 2].astype(bool)
    V, N, UV, TAN = w.V[vi], w.N[vi], w.UV[vi], tan[vi]
    TUV = np.column_stack([refit.texture_u(w, u[:, 4], UV[:, 0]), UV[:, 1]])
    tc = ch[tri_ids]

    # scale every chart to texels, rasterise, pack
    scale0 = np.sqrt(s["area"] / np.maximum(s["uva"], 1e-6)).clip(0.5, 2.0)
    order = np.argsort(tc, kind="stable")
    st = np.searchsorted(tc[order], np.arange(int(ch.max()) + 2))
    lit = [k for k in range(int(ch.max()) + 1) if not th[k] and st[k + 1] > st[k]]
    want = (s["area"] * f ** 2)[lit].sum()
    D = np.sqrt(pages * PAGE * PAGE * 0.70 / want)
    while True:
        masks, off, size = [], [], []
        for k in lit:
            t = order[st[k]:st[k + 1]]
            ext = (s["hi"][k] - s["lo"][k]).max()
            sc = min(D * f[k] * scale0[k], (PAGE - 8) / max(ext, 1e-6))
            q = (UV[T[t]] - s["lo"][k]) * sc + GROW + 0.5
            hh, ww = int(np.ceil(q[..., 1].max() + GROW)) + 1, int(np.ceil(q[..., 0].max() + GROW)) + 1
            idx, _, _, _ = raster.paint(q, hh, ww, GROW)
            masks.append(idx >= 0); off.append((s["lo"][k], sc)); size.append(sc)
        try:
            pos = charts.pack(masks, PAGE, PAD - 2, max_pages=pages)
            break
        except ValueError as e:
            D *= 0.96
            say("does not fit (%s), trying %.1f texels/m" % (e, D))
    used = sum(m.sum() for m in masks) / (pages * PAGE * PAGE)
    say("%.1f texels/m, %d pages, %.0f%% used" % (D, pages, used * 100))
    UV2 = np.full((len(V), 2), -1.0)
    page = np.full(len(V), -1)
    for k, (p, y, x), (lo, sc) in zip(lit, pos, off):
        m = vc == k
        q = (UV[m] - lo) * sc + GROW + 0.5
        UV2[m] = (q + [x, y]) / PAGE
        page[m] = p
    assert UV2[page >= 0].min() > 0 and UV2[page >= 0].max() < 1
    tpage = page[T[:, 0]]
    tb = bev[tri_ids]
    grind = np.zeros(len(V), bool)
    grind[vb] = near_edges(V[vb], edges)
    # what was cast or laid in one go has one tone, however many charts it takes; a stone has its own
    cast = np.array([s.startswith(("conc", "plaster", "asphalt", "paint", "plinth")) for s in w.slots])[w.slot[tri_ids]]
    rnd = np.random.default_rng(11).random(int(ch.max()) + 1)[charts.families(V[T], tc, cast)]
    COL = np.stack([vb.astype(np.float32), grind.astype(np.float32), (u[:, 3] / 255.0).astype(np.float32), rnd[vc].astype(np.float32)], 1)
    os.makedirs(os.path.join(WORK, "geo"), exist_ok=True)
    np.savez(os.path.join(WORK, "geo", "world.npz"), V=V.astype(np.float32), N=N.astype(np.float32), TAN=TAN.astype(np.float32), UV=TUV.astype(np.float32), UV2=UV2.astype(np.float32),
             PAGE=page.astype(np.int8), COL=COL, T=T.astype(np.int32), slot=w.slot[tri_ids].astype(np.int16), zone=w.zone[tri_ids].astype(np.int16),
             mesh=w.mesh[tri_ids].astype(np.int16), tpage=tpage.astype(np.int8), chart=tc.astype(np.int32), bevel=tb)
    json.dump(dict(slots=w.slots, zones=w.zones, meshes=w.meshes, pages=pages, page=PAGE, texels_per_m=float(D), hash=source_hash(), info=info),
              open(os.path.join(WORK, "geo", "world.json"), "w"))
    say("wrote", len(V), "vertices", len(T), "triangles")
    return D


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--pages", type=int, default=4)
    ap.add_argument("--zones", nargs="*")
    a = ap.parse_args()
    build(a.pages, a.zones)
