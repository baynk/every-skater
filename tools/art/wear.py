"""Where boards have been: ribbons along every edge that can be ground (level/edges.json), laid on the surfaces that really are there.
They are drawn by multiplying what is below them, so they need no light of their own.
Writes work/art/geo/skin_wear.npz. UV: metres along, 0..1 from the edge inwards. COL: r strength, g 0 top 1 face, b 1 on painted steel (ground bright, not black), a random."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import Mesh
from world import LEVEL, WORK

TOP, FACE, EPS = 0.15, 0.10, 0.0025


def hits(P, D, tri, reach):
    """Distance from each point along D to the first triangle within reach (inf if none), and which it is (-1)."""
    a, e1, e2 = tri[:, 0], tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    out, which = np.full(len(P), np.inf), np.full(len(P), -1)
    for i in range(len(P)):
        h = np.cross(D[i], e2)
        det = (e1 * h).sum(1)
        ok = np.abs(det) > 1e-12
        inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
        s = P[i] - a
        u = (s * h).sum(1) * inv
        q = np.cross(s, e1)
        v = (q * D[i]).sum(1) * inv
        t = (e2 * q).sum(1) * inv
        k = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > -1e-6) & (t < reach)
        if k.any():
            which[i] = np.flatnonzero(k)[np.argmin(t[k])]
            out[i] = t[which[i]]
    return out, which


def resample(p, step=0.4):
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    keep = [0.0]
    for a, b in zip(L[:-1], L[1:]):
        n = max(1, int(np.ceil((b - a) / step)))
        keep += list(a + (b - a) * (np.arange(1, n + 1) / n))
    s = np.array(keep)
    return s, np.column_stack([np.interp(s, L, p[:, k]) for k in range(3)]), L


def rails(edges, tri, M, rng):
    """Round bars are bright along their top, where trucks and decks have been, black with wax beside that and at both ends; all the way round below they keep their paint.
    Found on the drawn bar: from 3 cm out towards its middle."""
    lo, hi = tri.min(1), tri.max(1)
    A = np.radians([-78.0, -46.0, -15.0, 15.0, 46.0, 78.0])
    n = 0
    for e in edges:
        if e["kind"] != "rail" or len(e["pts"]) < 2:
            continue
        s, p, _ = resample(np.array(e["pts"], float), 0.25)
        total = s[-1]
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        up = np.array(e["up"], float)
        nn = up - t * (t @ up)[:, None]
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        side = np.cross(t, nn)
        r = float(e.get("width", 0.06)) / 2
        a, b = p.min(0) - 0.3, p.max(0) + 0.3
        k = np.all(hi > a, axis=1) & np.all(lo < b, axis=1)
        near = tri[k]
        if not len(near):
            continue
        c = p - nn * r
        Q, N, ok = [], [], []
        for an in A:
            d = nn * np.cos(an) + side * np.sin(an)
            h, w = hits(c + d * (r + 0.03), -d, near, 0.05)
            good = h < 0.05
            Q.append(c + d * np.where(good, r + 0.03 - h + EPS, 0)[:, None])
            N.append(d)
            ok.append(good)
        Q, N, ok = np.array(Q), np.array(N), np.array(ok)
        f = np.clip(np.minimum(s, total - s) / min(0.9, total * 0.2), 0.45, 1.0)
        fav = np.zeros(len(s))
        for _ in range(max(2, int(total / 1.6))):
            fav += rng.uniform(0.2, 0.9) * np.exp(-((s - rng.uniform(0, total)) / rng.uniform(0.3, 1.1)) ** 2)
        power = np.clip((0.50 + 0.45 * np.clip(fav, 0, 1.2)) * f, 0, 1.15)
        rnd, uo = rng.random(), rng.uniform(0, 8)
        v = np.abs(A) / A[-1]
        for j in range(len(A) - 1):
            for i in range(len(s) - 1):
                if not (ok[j, i] and ok[j, i + 1] and ok[j + 1, i] and ok[j + 1, i + 1]):
                    continue
                quad = [Q[j, i], Q[j, i + 1], Q[j + 1, i + 1], Q[j + 1, i]]
                nor = N[j, i] + N[j + 1, i]
                uv = [(uo + s[i], v[j]), (uo + s[i + 1], v[j]), (uo + s[i + 1], v[j + 1]), (uo + s[i], v[j + 1])]
                col = [(power[q], 0, 1, rnd) for q in (i, i + 1, i + 1, i)]
                if np.cross(quad[1] - quad[0], quad[3] - quad[0]) @ nor < 0:
                    quad, uv, col = quad[::-1], uv[::-1], col[::-1]
                M.add(quad, nor / np.linalg.norm(nor), uv, [(0, 1, 2), (0, 2, 3)], "wear", col[0])
                M.C[-1] = np.array(col, float)
        n += 1
    return n


def build():
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    V, T = g["V"].astype(float), g["T"]
    tri = V[T]
    slots = json.load(open(os.path.join(WORK, "geo", "world.json")))["slots"]
    steel = np.asarray(g["slot"]) == (slots.index("steel_nosing") if "steel_nosing" in slots else -1)
    f = os.path.join(WORK, "geo", "extra_things.npz")
    if os.path.exists(f):                                         # edges of what stands about are ground too
        z = np.load(f)
        tri = np.concatenate([tri, z["V"][z["T"]].astype(float)])
        steel = np.concatenate([steel, np.zeros(len(z["T"]), bool)])
    lo, hi = tri.min(1), tri.max(1)
    edges = json.load(open(os.path.join(LEVEL, "edges.json")))
    rng = np.random.default_rng(5)
    M = Mesh()
    used = 0
    strips = 0
    for e in edges:
        if e["kind"] == "rail" or len(e["pts"]) < 2:
            continue
        p0 = np.array(e["pts"], float)
        if e.get("closed"):
            p0 = np.vstack([p0, p0[:1]])
        s, p, L0 = resample(p0)
        total = s[-1]
        if total < 0.25:
            continue
        o = np.array(e["outs"], float) if "outs" in e else np.repeat(np.array(e["out"], float)[None], len(e["pts"]), 0)
        if e.get("closed"):
            o = np.vstack([o, o[:1]])
        if np.abs(o).max() < 0.1:
            continue
        o = np.column_stack([np.interp(s, L0, o[:, k]) for k in range(3)])
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        up = np.array(e["up"], float)
        n = up - t * (t @ up)[:, None]
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        o = o - t * (o * t).sum(1, keepdims=True) - n * (o * n).sum(1, keepdims=True)
        o /= np.maximum(np.linalg.norm(o, axis=1, keepdims=True), 1e-9)
        a, b = p.min(0) - 0.3, p.max(0) + 0.3
        k = np.all(hi > a, axis=1) & np.all(lo < b, axis=1)
        near, near_steel = tri[k], steel[k]
        if not len(near):
            continue
        used += 1
        busy = {"ledge": 1.0, "kerb": 0.7, "coping": 0.75}.get(e["kind"], 0.6) * rng.uniform(0.6, 1.15)
        # heaviest away from the ends, in a few favourite spots
        f = np.clip(np.minimum(s, total - s) / min(0.6, total * 0.3), 0.15, 1) if not e.get("closed") else np.ones(len(s))
        fav = np.zeros(len(s))
        for _ in range(max(1, int(total / 2.5))):
            fav += rng.uniform(0.3, 1.0) * np.exp(-((s - rng.uniform(0, total)) / rng.uniform(0.5, 1.6)) ** 2)
        power = np.clip(busy * f * (0.45 + 0.6 * np.clip(fav, 0, 1.2)), 0, 1.25)
        rnd = rng.random()
        for kind, inward, normal, width in ((0, -o, n, TOP), (1, -n, o, FACE)):
            if kind == 1 and e["kind"] == "coping":
                continue
            rows, on = [], []
            for d in (0.004, width * 0.33, width):
                q = p + inward * d + normal * 0.06
                h, w = hits(q, -normal, near, 0.12)
                rows.append(h)
                on.append(w)
            h = np.array(rows)
            metal = [int(w >= 0 and near_steel[w]) for w in on[0]]
            ok = np.abs(h - 0.06) < 0.028                      # a surface where the edge says there is one
            good = ok[0] & ok[1]
            if not good.any():
                continue
            wide = np.where(ok[2], width, width * 0.33)
            q0 = p + inward * 0.0 + normal * (0.06 - np.where(ok[0], h[0], 0.06) + EPS)[:, None] * 1.0
            q1 = p + inward * wide[:, None] + normal * (0.06 - np.where(ok[2], h[2], np.where(ok[1], h[1], 0.06)) + EPS)[:, None]
            # the rounded arris: start just inside it
            q0 = q0 * 1.0 + inward * 0.006
            vv = np.where(ok[2], 1.0, 0.33)
            uo = rng.uniform(0, 8)
            for i in range(len(s) - 1):
                if not (good[i] and good[i + 1]):
                    continue
                pw = (power[i], power[i + 1])
                quad = [q0[i], q0[i + 1], q1[i + 1], q1[i]]
                uv = [(uo + s[i], 0.03), (uo + s[i + 1], 0.03), (uo + s[i + 1], vv[i + 1]), (uo + s[i], vv[i])]
                nn = np.cross(quad[1] - quad[0], quad[3] - quad[0])
                col = [(pw[j], kind, int(metal[i] and metal[i + 1]), rnd) for j in (0, 1, 1, 0)]
                if nn @ normal[i] < 0:
                    quad, uv, col = quad[::-1], uv[::-1], col[::-1]
                M.add(quad, normal[i], uv, [(0, 1, 2), (0, 2, 3)], "wear", col[0])
                M.C[-1] = np.array(col, float)
            strips += 1
    n = rails(edges, tri, M, rng)
    print(n, "rails ground bright")
    M.save(os.path.join(WORK, "geo", "skin_wear.npz"))
    print(used, "edges,", strips, "strips,", sum(len(x) for x in M.T), "triangles")


if __name__ == "__main__":
    build()
