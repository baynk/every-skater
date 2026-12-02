"""Wet patches that mirror the sky and whatever else stands round them. Where they lie is found by rule: level ground, open sky, not where most wheels go, a number to
each district. What they mirror is photographed in the game from the middle of each (tools/art/gd/mirror.gd) and kept as a square of the upper half of all directions.

  puddles.py place     work/art/geo/skin_wet.npz (slot x_wet: game/art/shaders/wet.gdshader) and wet.json
  puddles.py pack      work/art/wet/<n>_<side>.bin -> work/art/out/wet.bin (floats, SIZE x SIZE x 3 each), wet.json
COL.r which of them (n / 255), COL.g how much water. UV -1..1 across it, UV2 metres from its middle (plan).
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anchors
from anchors import UP
from leaves import vnoise
from world import WORK

SIZE = 256
FACE = 320
GROUND = ["conc_smooth", "conc_worn", "conc_slab", "conc_pale", "brick_paving", "brick_sett", "granite"]
# zone: how many; half length and half width in metres
QUOTA = {"forecourt": 3, "channel": 3, "outfall": 2, "basin": 2, "spillway": 2, "terrace": 1, "haulroad": 1, "plaza": 2, "elbow": 1, "fishladder": 1, "doubleset": 1}


# on a bed so wide water stands in sheets: half as long at most (3 m elsewhere)
WIDE = {"channel": 5.4}
# rooms: how many, and which way they are open
ROOMS = [("Undercroft", 4, (0, 0, 1)), ("Turbine hall", 1, (-1, 0, 0))]
# by name, where a thing calls for it (obstacle, "foot": the level ground it comes down to, off the lane; "in": level ground within its box)
AT = [("The Slip", "foot"), ("Overflow Sill", "in"), ("Landing Stage", "foot")]
# the second of the outfall's (small, where nobody looks down) lies before the gates instead, which let a little through: about where (x, z), within how many metres
LEAK = ("outfall", 1, (55.4, -49.2), 3.2)


def direction(u, v):
    """The direction that a place in the square (0 to 1) stands for."""
    ex, ey = 2 * u - 1, 2 * v - 1
    x, z = (ex + ey) / 2, (ex - ey) / 2
    d = np.array([x, 1 - abs(x) - abs(z), z])
    return d / np.linalg.norm(d)


def square(d):
    x, z = d[0] / np.abs(d).sum(), d[2] / np.abs(d).sum()
    return (x + z) * 0.5 + 0.5, (x - z) * 0.5 + 0.5


class Puddles:
    def __init__(self, P, traffic, seed=5):
        self.P, self.traffic, self.rng = P, traffic, np.random.default_rng(seed)

    def candidates(self, step=0.8):
        """Level, open ground: points, normals, zones, slots, how far round them it stays so."""
        P = self.P
        lo, hi = P.CV.reshape(-1, 3).min(0), P.CV.reshape(-1, 3).max(0)
        X, Z = np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[2], hi[2], step))
        x, z = X.ravel() + self.rng.uniform(-0.3, 0.3, X.size), Z.ravel() + self.rng.uniform(-0.3, 0.3, X.size)
        O = np.column_stack([x, np.full(len(x), 22.0), z])
        t, i = P.R.cast(O, np.tile([0, -1.0, 0], (len(x), 1)), 40.0)            # from above: only what the sky sees
        k = (i >= 0)
        k &= np.isin(P.slot[np.maximum(i, 0)], [P.slots.index(s) for s in GROUND if s in P.slots]) & (P.FN[np.maximum(i, 0), 1] > 0.9997)
        # solid below: only where one can be
        c = P.CC
        O, i = O[k], i[k]
        p = np.column_stack([O[:, 0], 22.0 - t[k], O[:, 2]])
        lo, hi = P.CV[np.isin(P.CG, list(P.names.values()))].reshape(-1, 3).min(0), P.CV[np.isin(P.CG, list(P.names.values()))].reshape(-1, 3).max(0)
        k = (p[:, 0] > lo[0]) & (p[:, 0] < hi[0]) & (p[:, 2] > lo[2]) & (p[:, 2] < hi[2])
        p, i = p[k], i[k]
        # how far it stays level and free all round
        free = np.full(len(p), 5.8)
        for a in np.arange(0, 2 * np.pi, np.pi / 6):
            d = np.array([np.cos(a), 0, np.sin(a)])
            t, _ = P.R.cast(p + UP * 0.04, np.tile(d, (len(p), 1)), 5.8)
            free = np.minimum(free, t)
            for r in (0.5, 1.0, 1.6, 2.2, 2.8, 3.5, 4.3, 5.2):
                t, j = P.R.cast(p + d * r + UP * 0.3, np.tile([0, -1.0, 0], (len(p), 1)), 0.7)
                bad = np.abs(t - 0.3) > 0.004
                free = np.where(bad, np.minimum(free, r), free)
        return p, i, free

    def place(self):
        P = self.P
        p, i, free = self.candidates()
        zone = np.array([P.zones[z] for z in P.zone[i]])
        tr = self.traffic(p[:, 0], p[:, 2])
        wet = 0.6 * vnoise(p[:, [0, 2]], 0.13, 41) + 0.4 * vnoise(p[:, [0, 2]], 0.5, 42)
        # where some ride and some do not, with room round it, where the noise says the ground is low
        score = wet + 0.25 * np.clip(free / 2.5, 0, 1) + np.where(zone == "channel", 0.30 * np.clip((free - 2.5) / 2.5, 0, 1), 0.0) - 0.5 * np.clip(tr - 0.45, 0, 1) - 0.15 * np.clip(0.06 - tr, 0, 1)
        out = []
        for z, n in QUOTA.items():
            k = np.flatnonzero((zone == z) & (free > 1.15))
            for j in k[np.argsort(-score[k])]:
                if n == 0:
                    break
                if any(np.hypot(*(p[j] - q["c"])[[0, 2]]) < 9.0 for q in out):
                    continue
                r = float(min(free[j], WIDE.get(z, 3.0))) * 0.92
                out.append(dict(c=p[j], r=r, zone=z, yaw=float(self.rng.uniform(0, np.pi)), squeeze=float(self.rng.uniform(0.42, 0.75))))
                n -= 1
        for name, what in AT:
            if name not in P.names:
                continue
            lo, hi = P.box(name)
            j = self.by_name(p, i, free, lo, hi, what, out)
            if j is None:
                continue
            yaw, a, b = self.stretch(p[j])
            if b > 0.28:
                out.append(dict(c=p[j], r=float(min(a, 3.2)) * 0.94, zone=zone[j], yaw=yaw, squeeze=float(min(b, 1.6) * 0.94 / (min(a, 3.2) * 0.94)), name=name))
        for room, n, way in ROOMS:
            out += self.under(room, n, out, np.array(way, float))
        zone_, nth, (x, z), far = LEAK
        was = [n for n, q in enumerate(out) if q["zone"] == zone_]
        k = np.flatnonzero((np.hypot(p[:, 0] - x, p[:, 2] - z) < far) & (free > 0.8))
        if len(was) > nth and len(k):                                   # (it keeps that one's number, and nothing else moves)
            j = k[np.argmax(score[k] + 0.2 * free[k])]
            yaw, a, b = self.stretch(p[j])
            out[was[nth]] = dict(c=p[j], r=float(min(a, 3.0)) * 0.94, zone=zone[j], yaw=yaw, squeeze=float(np.clip(min(b, 1.5) / max(min(a, 3.0), 0.5), 0.35, 0.6)), name="gates")
        self.out = out
        return self

    def under(self, room, n, out, way):
        """In a room: where its floor is level, not where most wheels go, towards the side that is open (way): what stands there lies in the water."""
        P = self.P
        v = [q for q in P.meta.get("volumes", []) if q["name"] == room]
        if not v:
            return []
        lo, hi = np.array(v[0]["box"], float)
        X, Z = np.meshgrid(np.arange(lo[0] + 0.5, hi[0] - 0.5, 0.45), np.arange(lo[2] + 0.5, hi[2] - 0.3, 0.45))
        O = np.column_stack([X.ravel(), np.full(X.size, hi[1] - 0.35), Z.ravel()])
        t, i = P.R.cast(O, np.tile([0, -1.0, 0], (len(O), 1)), 5.0)
        ii = np.maximum(i, 0)
        k = (i >= 0) & (P.FN[ii, 1] > 0.9997) & np.isin(P.slot[ii], [P.slots.index(q) for q in GROUND if q in P.slots])
        p = np.column_stack([O[:, 0], O[:, 1] - t, O[:, 2]])[k]
        low = np.percentile(p[:, 1], 5) if len(p) else 0.0
        p = p[p[:, 1] < low + 0.06]
        free = np.full(len(p), 2.6)
        for a in np.arange(0, 2 * np.pi, np.pi / 6):
            d = np.array([np.cos(a), 0, np.sin(a)])
            t, _ = P.R.cast(p + UP * 0.04, np.tile(d, (len(p), 1)), 2.6)
            free = np.minimum(free, t)
            for r in (0.5, 1.0, 1.6, 2.2):
                t, j = P.R.cast(p + d * r + UP * 0.3, np.tile([0, -1.0, 0], (len(p), 1)), 0.7)
                free = np.where(np.abs(t - 0.3) > 0.004, np.minimum(free, r), free)
        c = (p - (lo + hi) / 2) @ way / np.abs((hi - lo) @ np.abs(way))
        wet = 0.6 * vnoise(p[:, [0, 2]], 0.17, 43) + 0.4 * vnoise(p[:, [0, 2]], 0.6, 44)
        score = wet + 0.30 * np.clip(free / 2.0, 0, 1) - 0.45 * np.clip(self.traffic(p[:, 0], p[:, 2]) - 0.35, 0, 1) + 0.30 * np.clip(c + 0.2, 0, 0.5)
        got = []
        for j in np.argsort(-score):
            if len(got) == n:
                break
            if free[j] < 0.95 or any(np.hypot(*(p[j] - q["c"])[[0, 2]]) < 6.0 for q in out + got):
                continue
            yaw, a, b = self.stretch(p[j])
            got.append(dict(c=p[j], r=float(min(max(a, 1.2), 3.4)) * 0.94, zone=room, yaw=yaw, squeeze=float(np.clip(b * 0.94 / (min(max(a, 1.2), 3.4) * 0.94), 0.35, 0.8)), near=5.0))
        return got

    def by_name(self, p, i, free, lo, hi, what, out):
        """The candidate that serves a named obstacle best."""
        d = np.linalg.norm(np.maximum(np.maximum(lo - p, p - hi), 0)[:, [0, 2]], axis=1)
        if what == "foot":
            # beside the lane: level ground at the height of its foot, close to it
            k = (d < 2.6) & (d > 0.2) & (np.abs(p[:, 1] - self.foot(lo, hi)) < 0.05) & (free > 0.75)
            score = -d - 1.5 * self.traffic(p[:, 0], p[:, 2]) + 0.3 * np.minimum(free, 2.0)
        else:
            k = (d < 0.05) & (np.abs(p[:, 1] - lo[1]) < 0.04) & (free > 0.35)          # at its bottom
            score = np.minimum(free, 0.8) - 0.4 * self.traffic(p[:, 0], p[:, 2])
        k &= np.array([all(np.hypot(*(q - o["c"])[[0, 2]]) > 6.5 for o in out) for q in p]) if k.any() else k
        k = np.flatnonzero(k)
        return int(k[np.argmax(score[k])]) if len(k) else None

    def foot(self, lo, hi):
        """The level ground just beyond an obstacle's lowest side."""
        best = 1e9
        m = (lo + hi) / 2
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = np.array([m[0] + d[0] * ((hi - lo)[0] / 2 + 0.8), hi[1] + 1.0, m[2] + d[1] * ((hi - lo)[2] / 2 + 0.8)])
            t, i = self.P.R.cast([q], (0, -1, 0), 9)
            if i[0] >= 0:
                best = min(best, q[1] - t[0])
        return best

    def stretch(self, p):
        """(yaw, how far it stays level along it, and across it) for the direction in which it stays so farthest."""
        def far(d):
            r = np.arange(0.1, 3.4, 0.1)
            o = p + d * r[:, None] + UP * 0.25
            t, _ = self.P.R.cast(o, (0, -1, 0), 0.6)
            t2, _ = self.P.R.cast([p + UP * 0.05], d, 3.4)
            bad = (np.abs(t - 0.25) > 0.004) | (r > t2[0] - 0.02)
            return float(r[np.argmax(bad)] - 0.1) if bad.any() else 3.3
        best = (0.0, 0.0, 0.0)
        for yaw in np.arange(0, np.pi, np.pi / 24):
            h = np.array([np.cos(yaw), 0, np.sin(yaw)])
            u = np.cross(UP, h)
            a, b = min(far(h), far(-h)), min(far(u), far(-u))
            if a >= b and a + 0.5 * b > best[1] + 0.5 * best[2]:
                best = (float(yaw), a, b)
        return best

    def arrays(self):
        P, keep = self.P, self.P.only(GROUND)
        V, N, UV, UV2, C, T, n = [], [], [], [], [], [], 0
        for k, q in enumerate(self.out):
            h = np.array([np.cos(q["yaw"]), 0, np.sin(q["yaw"])])
            f = anchors.Frame(q["c"], UP, h, np.cross(UP, h))
            a, b = q["r"], q["r"] * q["squeeze"]
            for X, nn, xy, _ in P.decal(f, (-a, -b, a, b), keep, off=0.0035, depth=0.03, cos=0.999):
                m = len(X)
                fan = np.array([(0, j, j + 1) for j in range(1, m - 1)])
                fan = fan[P.R.cast(X[fan].mean(1) + UP * 0.3, np.tile([0, -1.0, 0], (len(fan), 1)), 1.0)[0] >= 0.301]          # a bar of iron, a slab that lies there stands out of the water
                if not len(fan):
                    continue
                V.append(X); N.append(nn)
                UV.append(xy / [a, b]); UV2.append((X - q["c"])[:, [0, 2]])
                C.append(np.tile([k / 255.0, q.get("near", 14.0) / 28.0, 0, 1], (m, 1)))
                T.append(fan + n)
                n += m
        return dict(V=np.vstack(V), N=np.vstack(N), UV=np.vstack(UV), UV2=np.vstack(UV2), COL=np.vstack(C), T=np.vstack(T), slot=np.zeros(sum(len(t) for t in T), int), slots=np.array(["x_wet"]))


# a thread of water that still runs along the bed of the channel, at the foot of the levee: from, to (x), how far out (z), how wide
STREAMS = [(-37.5, 58.5, 27.15, 0.62)]


def stream_way(x, z0, half):
    """Where the thread runs at x: its middle (z) and half its width."""
    wander = (vnoise(np.column_stack([x, x * 0 + 3.0]), 0.09, 51) - 0.5) * 1.1 + (vnoise(np.column_stack([x, x * 0 + 9.0]), 0.33, 52) - 0.5) * 0.35
    return z0 + wander, half * (0.65 + 0.8 * vnoise(np.column_stack([x, x * 0]), 0.16, 53))


def streams(P):
    """Ribbons of running water on level ground: UV.x metres along (down the stream), UV.y -1..1 across; COL.r how much of it."""
    V, N, UV, C, T, n = [], [], [], [], [], 0
    for x0, x1, z0, half in STREAMS:
        x = np.arange(x0, x1, 0.3)
        z, w = stream_way(x, z0, half)
        rows = []
        for f in (-1.0, -0.5, 0.0, 0.5, 1.0):
            q = np.column_stack([x, np.full(len(x), 2.2), z + f * w])
            t, i = P.R.cast(q, np.tile([0, -1.0, 0], (len(q), 1)), 5.0)
            q[:, 1] -= t
            rows.append((q, (i >= 0) & (P.FN[np.maximum(i, 0), 1] > 0.9995)))
        y = np.median(rows[2][0][rows[2][1]][:, 1])
        ok = np.all([r[1] & (np.abs(r[0][:, 1] - y) < 0.006) for r in rows], axis=0)
        # it thins out at both ends and before what stands in its way
        run = np.zeros(len(x))
        k = 0
        for i in range(len(x)):
            k = k + 1 if ok[i] else 0
            run[i] = k
        back = np.zeros(len(x))
        k = 0
        for i in range(len(x) - 1, -1, -1):
            k = k + 1 if ok[i] else 0
            back[i] = k
        much = np.clip(np.minimum(run, back) / 5.0, 0, 1)
        for f, (q, _) in zip((-1.0, -0.5, 0.0, 0.5, 1.0), rows):
            p = q.copy()
            p[:, 1] = y + 0.004
            V.append(p); N.append(np.tile(UP, (len(x), 1)))
            UV.append(np.column_stack([x - x0, np.full(len(x), f)]))
            C.append(np.column_stack([much, np.ones(len(x)), np.zeros(len(x)), np.ones(len(x))]))
        m = len(x)
        for r in range(4):
            for i in range(m - 1):
                if ok[i] and ok[i + 1]:
                    a0, a1, b0, b1 = n + r * m + i, n + r * m + i + 1, n + (r + 1) * m + i, n + (r + 1) * m + i + 1
                    T += [(a0, b0, b1), (a0, b1, a1)]
        n += 5 * m
    V, T = np.vstack(V), np.array(T)
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    T[g[:, 1] < 0] = T[g[:, 1] < 0][:, [0, 2, 1]]
    return dict(V=V, N=np.vstack(N), UV=np.vstack(UV), COL=np.vstack(C), T=T, slot=np.zeros(len(T), int), slots=np.array(["x_flow"]))


def place():
    from paintwork import traffic_map
    d = Puddles(anchors.Place(), traffic_map()).place()
    a = d.arrays()
    np.savez(os.path.join(WORK, "geo", "skin_wet.npz"), **a)
    f = streams(d.P)
    np.savez(os.path.join(WORK, "geo", "skin_flow.npz"), **f)
    print("running water", len(f["T"]), "triangles")
    json.dump([dict(c=np.round(q["c"], 4).tolist(), r=round(q["r"], 3), zone=q["zone"], yaw=round(q["yaw"], 3), squeeze=round(q["squeeze"], 3)) for q in d.out],
              open(os.path.join(WORK, "geo", "wet.json"), "w"), indent=1)
    print(len(d.out), "wet patches,", len(a["T"]), "triangles", [(q["zone"], np.round(q["c"], 1).tolist(), round(q["r"], 1)) for q in d.out])


# the sides of the box, as mirror.gd takes them: name -> forward, right, up of the picture
SIDES = {"px": ((1, 0, 0), (0, 0, 1), (0, 1, 0)), "nx": ((-1, 0, 0), (0, 0, -1), (0, 1, 0)), "pz": ((0, 0, 1), (-1, 0, 0), (0, 1, 0)), "nz": ((0, 0, -1), (1, 0, 0), (0, 1, 0)),
         "py": ((0, 1, 0), (1, 0, 0), (0, 0, 1))}


def pack():
    import cv2
    info = json.load(open(os.path.join(WORK, "geo", "wet.json")))
    g = (np.arange(SIZE) + 0.5) / SIZE
    u, v = np.meshgrid(g, g)
    ex, ey = 2 * u - 1, 2 * v - 1
    x, z = (ex + ey) / 2, (ex - ey) / 2
    d = np.stack([x, 1 - np.abs(x) - np.abs(z), z], -1)
    d /= np.linalg.norm(d, axis=-1, keepdims=True)
    out = np.zeros((len(info), SIZE, SIZE, 3), np.float32)
    for k in range(len(info)):
        best = np.full((SIZE, SIZE), -1.0)
        for s, (f, r, up) in SIDES.items():
            f, r, up = np.array(f, float), np.array(r, float), np.array(up, float)
            a = np.fromfile(os.path.join(WORK, "wet", "%d_%s.bin" % (k, s)), np.float16).reshape(FACE, FACE, 4)[..., :3].astype(np.float32)
            c = d @ f
            m = (c > 0.45) & (c > best)
            px = (d @ r) / np.maximum(c, 1e-6) * 0.5 + 0.5
            py = 0.5 - (d @ up) / np.maximum(c, 1e-6) * 0.5
            q = cv2.remap(a, (px * FACE - 0.5).astype(np.float32), (py * FACE - 0.5).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
            out[k][m] = q[m]
            best = np.where(m, c, best)
    out = np.clip(np.nan_to_num(out), 0, 60.0)
    out.tofile(os.path.join(WORK, "out", "wet.bin"))
    json.dump(dict(n=len(info), size=SIZE), open(os.path.join(WORK, "out", "wet.json"), "w"))
    t = (np.clip(out / (out + 0.6), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)
    os.makedirs(os.path.join(WORK, "look"), exist_ok=True)
    cv2.imwrite(os.path.join(WORK, "look", "wet.jpg"), np.hstack(list(t[:8]))[..., ::-1])
    print(len(info), "packed", out.mean())


if __name__ == "__main__":
    {"place": place, "pack": pack}[sys.argv[1]]()
