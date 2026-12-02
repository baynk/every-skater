"""Which surfaces carry a coat of paint: material slots of the level changed for their painted twins, by zone, room and height. Nothing else changes: the geometry,
its charts and its light are those of the slot the level gave it (tools/art/export.py and bl_bake.py ask here; everything else sees the level's own slots).

A rule: to, the new slot; slots, from which; zones; room: only inside that volume of meta.json; below / above: only triangles wholly under / over that height;
near: only within the boxes of these obstacles (grow: so much wider in plan); away: only what looks away from the sun;
upright: only walls and steep banks, no floor and no ceiling; big: (area, height): only upright faces that are part of a wall of at least that area and height."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import LEVEL

RULES = [
    dict(to="conc_pool", slots=["conc_smooth"], zones=["basin"]),
    dict(to="conc_bowl", slots=["conc_smooth"], zones=["hall"], below=2.65),
    # (the Undercroft had floor paint, conc_deck, and paint on its ceiling: one mask with the same islands on every surface read as camouflage; now only its walls and pillars are limewashed)
    dict(to="conc_lime", slots=["conc_board"], zones=["terrace", "hall"], room="Undercroft", grow=0.6, upright=True),
    dict(to="stone_lime", slots=["stone_wall"], zones=["bounds"], away=True),          # the long walls that stand in their own shade: limewashed once, for the light
    dict(to="granite_slip", slots=["granite"], near=["The Slip"], plain=True),          # laid in slabs, and worn where boats and boards come down
    dict(to="iron_strip", slots=["iron"], near=["The Slip"], plain=True, grow=1.2),     # its flat bars, bright on top
    dict(to="conc_pour", slots=["granite"], zones=["spillway", "haulroad", "terrace", "fishladder", "outfall"], big=(6.0, 1.1), plain=True),      # what holds back earth or water is cast, in lifts; only its copings are stone
    dict(to="pour_teal", slots=["granite"], zones=["spillway"], big=(6.0, 1.1), plain=True),      # the spillway's walls are lined like the basin, up to where the water stood
    dict(to="conc_chute", slots=["conc_smooth"], zones=["spillway"], below=3.2),                  # and the chute below the gates
    dict(to="steel_works", slots=["steel_brown"], zones=["bounds", "channel"], plain=True),
    dict(to="steel_gate", slots=["steel_brown"], zones=["spillway"], plain=True),                 # the sluice gates
    dict(to="steel_red", slots=["steel_rivet"], near=["Pipe Bridge"], plain=True),
    dict(to="steel_yellow", slots=["steel_brown"], near=["Bus Rail"], plain=True),
]


# what colour is where on them, for who paints over it: height of the change, colour below, colour above (as in materials.gd)
COLORS = {"conc_pool": (4.42, "5c807d", "9da095"), "conc_bowl": (2.30, "8d9c93", "6b2f27"), "conc_deck": (-0.28, "3f5a64", "3f5a64"), "conc_lime": (0.92, "24506f", "aea791"), "conc_chute": (100, "4f7c74", "4f7c74"), "stone_lime": (4.75, "4a6354", "bab4a5"), "steel_works": (1e9, "557476", "557476")}


def sun():
    """Towards it (meta.json: azimuth clockwise from north, elevation)."""
    q = json.load(open(os.path.join(LEVEL, "meta.json")))["sun"]
    a, e = np.radians(q["azimuth"]), np.radians(q["elevation"])
    return np.array([np.sin(a) * np.cos(e), np.sin(e), -np.cos(a) * np.cos(e)])


def boxes():
    """Obstacle: the corners of the box round what is solid of it."""
    V = np.fromfile(os.path.join(LEVEL, "col.bin"), "<f4").reshape(-1, 3, 3)
    names = {int(k): q["name"] for k, q in json.load(open(os.path.join(LEVEL, "meta.json")))["groups"].items()}
    out = {}
    for o in json.load(open(os.path.join(LEVEL, "col.json")))["objects"]:
        n = names.get(o["group"])
        for a, m in o["ranges"]:
            if n and m:
                lo, hi = V[a:a + m].reshape(-1, 3).min(0), V[a:a + m].reshape(-1, 3).max(0)
                out[n] = (lo, hi) if n not in out else (np.minimum(lo, out[n][0]), np.maximum(hi, out[n][1]))
    return out


def label(g):
    """Patches of a grid (cells that touch, corners too): a number for each cell, 0 where there is none, and how many. (Blender's Python has numpy only.)"""
    g = np.asarray(g, bool)
    runs, parent = [], []

    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    last = []
    for r in range(g.shape[0]):
        e = np.flatnonzero(np.diff(np.concatenate([[0], g[r].astype(np.int8), [0]])))
        now = []
        for a, b in zip(e[::2], e[1::2]):                                # cells a .. b - 1
            i = len(parent)
            parent.append(i)
            for c, d, j in last:
                if c <= b and d >= a:
                    x, y = root(i), root(j)
                    if x != y:
                        parent[max(x, y)] = min(x, y)
            now.append((a, b, i))
            runs.append((r, a, b, i))
        last = now
    out, number = np.zeros(g.shape, np.int64), {}
    for r, a, b, i in runs:
        out[r, a:b] = number.setdefault(root(i), len(number) + 1)
    return out, len(number)


def big(v, k, area, high, cell=0.1):
    """Which triangles (n, 3, 3), of those in k, are upright and part of one wall (faces in one plane that touch) of at least so much area and height."""
    n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    A = np.linalg.norm(n, axis=1) / 2
    n = n / np.maximum(2 * A, 1e-12)[:, None]
    out = np.zeros(len(v), bool)
    idx = np.flatnonzero(k & (np.abs(n[:, 1]) < 0.2) & (A > 1e-6))
    if not len(idx):
        return out
    h = n[idx] * [1, 0, 1]
    h /= np.linalg.norm(h, axis=1, keepdims=True)
    ang = np.round(np.degrees(np.arctan2(h[:, 2], h[:, 0])) / 3.0).astype(int) % 120
    d = (v[idx].mean(1) * h).sum(1)
    key = np.column_stack([ang, np.round(d / 0.06).astype(int)])
    u, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    for j in range(len(u)):
        t = idx[inv == j]
        if A[t].sum() < area:
            continue
        a = np.radians(u[j][0] * 3.0)
        ax = np.array([np.sin(a), 0, -np.cos(a)])
        q = np.stack([v[t] @ ax, v[t][..., 1]], -1) / cell
        o = np.floor(q.reshape(-1, 2).min(0)).astype(int)
        w = np.ceil(q.reshape(-1, 2).max(0)).astype(int) - o + 1
        g = np.zeros(w, bool)
        for r in q:
            m = max(2, int(np.ceil(np.ptp(r, axis=0).max() * 1.6)))
            i, l = np.meshgrid(np.arange(m + 1) / m, np.arange(m + 1) / m, indexing="ij")
            ok = i + l <= 1.0001
            p = r[0] + i[ok][:, None] * (r[1] - r[0]) + l[ok][:, None] * (r[2] - r[0])
            c = np.floor(p - 1e-6).astype(int) - o
            g[np.clip(c[:, 0], 0, w[0] - 1), np.clip(c[:, 1], 0, w[1] - 1)] = True
        lab, m = label(g)
        c = np.clip(np.floor(q.mean(1) - 1e-6).astype(int) - o, 0, w - 1)
        of = lab[c[:, 0], c[:, 1]]
        for b in range(1, m + 1):
            mine = t[of == b]
            col = (lab == b).sum(1)
            col = col[col > 0] * cell
            if A[mine].sum() >= area and len(col) and np.percentile(col, 90) >= high and col.mean() >= 0.7 * high:
                out[mine] = True
    return out


def apply(g, info, rules=None):
    """(slot per triangle, names): the world's slots with the rules on them; new names come after the old ones."""
    slot, names = np.array(g["slot"]).astype(np.int64), list(info["slots"])
    was = slot.copy()
    v = np.asarray(g["V"], float)[g["T"]]
    lo, hi, c = v.min(1), v.max(1), v.mean(1)
    rooms = {q["name"]: np.array(q["box"], float) for q in json.load(open(os.path.join(LEVEL, "meta.json"))).get("volumes", [])}
    obst = boxes() if any("near" in r for r in rules or RULES) else {}
    for r in rules or RULES:
        k = np.isin(was, [info["slots"].index(s) for s in r["slots"] if s in info["slots"]])
        if r.get("zones"):
            k &= np.isin(g["zone"], [info["zones"].index(z) for z in r["zones"] if z in info["zones"]])
        if r.get("away"):
            n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
            k &= n @ sun() < -0.2 * np.maximum(np.linalg.norm(n, axis=1), 1e-12)
        if "below" in r:
            k &= hi[:, 1] <= r["below"]
        if "above" in r:
            k &= lo[:, 1] >= r["above"]
        if r.get("upright"):
            n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
            k &= np.abs(n[:, 1]) < 0.6 * np.maximum(np.linalg.norm(n, axis=1), 1e-12)
        if "room" in r:
            if r["room"] not in rooms:
                continue
            b, m = rooms[r["room"]], r.get("grow", 0.3)
            k &= (c >= b[0] - m).all(1) & (c <= b[1] + m).all(1)
        if "big" in r:
            k = big(v, k, *r["big"])
        if "near" in r:
            m = np.zeros(len(k), bool)
            for n in r["near"]:
                if n in obst:
                    e = 0.06 + np.array([r.get("grow", 0.0), 0.0, r.get("grow", 0.0)])
                    m |= ((lo >= obst[n][0] - e) & (hi <= obst[n][1] + e)).all(1)
            k &= m
        if not k.any():
            continue
        if r["to"] not in names:
            names.append(r["to"])
        slot[k] = names.index(r["to"])
    return slot, names


if __name__ == "__main__":
    from world import WORK
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    s, names = apply(g, info)
    p = g["V"].astype(float)[g["T"]]
    A = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    for n in names[len(info["slots"]):]:
        k = s == names.index(n)
        print("%-12s %6d triangles %8.1f m2 in %d meshes" % (n, k.sum(), A[k].sum(), len(np.unique(g["mesh"][k]))))
