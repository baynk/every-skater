#!/usr/bin/env python3
"""Every convex edge of the collision mesh that somebody could grind and that is in no list. Has nothing in common with tools/level/edgefind.py (which makes the list): it reads the triangles
(col.bin) and asks, for every edge between a top (normal up by 0.70) and something steeper, how high it is over ground that can be ridden beside it.
  edges_missing.py LEVEL_FOLDER [--reasons FILE.json] [--out FILE.json] [--all]
An edge counts when it is from 9 cm to 1.1 m over ground that can be rolled to from a start (0.2 m or 0.35 m beside it), slopes by no more than 45 degrees, has nothing standing against it there, is in
the areas of the place (meta zones) and is further than 10 cm from every line in edges.json. It is not one when it lies in something solid (a wall's foot over a floor's border), or when there is
no step of 9 cm within 3 cm of it on the side its steeper face looks to (the inner side of a rim that is level with the plate in it).
Pieces are put together where they touch; --reasons: [{"object": "zone/name" (or "zone/*"), "within": [[lo],[hi]] (if not all of it), "why": "..."}]. Ends with 1 when a piece has no reason, or a reason
fits nothing (the mesh has changed under it), with 0 otherwise.   Runs half a minute: through the gate (tools/heavy.py)."""
import array
import bisect
import collections
import json
import math
import os
import sys

TOP = 0.70
LOW, HIGH = 0.09, 1.10
NEAR = 0.10                 # m to a line of the list: the same edge
SLOPE = math.sin(math.radians(45.0))
TURN = math.cos(math.radians(20.0))
STEP = 0.10                 # a sample every so often along an edge
BESIDE = (0.20, 0.35)
CELL = 0.5
WALK_UP = 0.6
SLACK = 2.0                 # m outside the areas that still count
MIN = 0.30                  # m: shorter pieces are only counted


def load(level):
    raw = array.array("f")
    raw.frombytes(open(os.path.join(level, "col.bin"), "rb").read())
    if sys.byteorder != "little":
        raw.byteswap()
    col = json.load(open(os.path.join(level, "col.json")))
    owner = []
    for o in col["objects"]:
        for a, n in o["ranges"]:
            owner.append((a, a + n, "%s/%s" % (o["zone"], o["name"])))
    owner.sort()
    return raw, owner


def owner_of(owner, t):
    k = bisect.bisect_right(owner, (t, 1 << 60, "")) - 1
    return owner[k][2] if k >= 0 and owner[k][0] <= t < owner[k][1] else "?"


class Mesh:
    def __init__(self, level):
        self.raw, self.owner = load(level)
        self.n = len(self.raw) // 9
        r = self.raw
        self.tri = []
        self.normal = []
        ids, pos = {}, []
        for k in range(self.n):
            o = k * 9
            p = [(r[o + 3 * i], r[o + 3 * i + 1], r[o + 3 * i + 2]) for i in range(3)]
            e1 = [p[1][i] - p[0][i] for i in range(3)]
            e2 = [p[2][i] - p[0][i] for i in range(3)]
            nx, ny, nz = e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]
            l = math.sqrt(nx * nx + ny * ny + nz * nz)
            self.tri.append(p)
            if l < 1e-9:
                self.normal.append(None)
                continue
            self.normal.append((nx / l, ny / l, nz / l))
        self.cells = collections.defaultdict(list)
        for k, p in enumerate(self.tri):
            if self.normal[k] is None:
                continue
            x0, x1 = min(q[0] for q in p), max(q[0] for q in p)
            z0, z1 = min(q[2] for q in p), max(q[2] for q in p)
            for ix in range(int(math.floor(x0 / CELL)), int(math.floor(x1 / CELL)) + 1):
                for iz in range(int(math.floor(z0 / CELL)), int(math.floor(z1 / CELL)) + 1):
                    self.cells[(ix, iz)].append(k)

    def column(self, x, z):
        """[(y, normal up)] of everything over and under (x, z), high first."""
        out = []
        for k in self.cells.get((int(math.floor(x / CELL)), int(math.floor(z / CELL))), ()):
            (ax, ay, az), (bx, by, bz), (cx, cy, cz) = self.tri[k]
            d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
            if -1e-12 < d < 1e-12:
                continue
            u = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / d
            v = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / d
            w = 1.0 - u - v
            if u >= -1e-7 and v >= -1e-7 and w >= -1e-7:
                out.append((u * ay + v * by + w * cy, self.normal[k][1]))
        out.sort(reverse=True)
        return out


def in_polygon(x, z, poly):
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > z) != (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi) + xi:
            inside = not inside
        j = i
    return inside


def near_polygon(x, z, poly, d):
    for i in range(len(poly)):
        (x0, z0), (x1, z1) = poly[i], poly[(i + 1) % len(poly)]
        dx, dz = x1 - x0, z1 - z0
        l2 = dx * dx + dz * dz
        t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((x - x0) * dx + (z - z0) * dz) / l2))
        if (x - x0 - t * dx) ** 2 + (z - z0 - t * dz) ** 2 <= d * d:
            return True
    return False


def area_of(meta):
    polys = [z["area"] for z in meta.get("zones", []) if z.get("area")]
    cache = {}

    def inside(x, z):
        k = (int(math.floor(x * 2)), int(math.floor(z * 2)))
        if k not in cache:
            mx, mz = (k[0] + 0.5) / 2, (k[1] + 0.5) / 2
            cache[k] = any(in_polygon(mx, mz, p) or near_polygon(mx, mz, p, SLACK) for p in polys)
        return cache[k]
    return inside


def ridden(mesh, meta, inside):
    """{cell: heights of ground that can be rolled to} from the starts (a step of 0.6 m up, any drop, not into the water), in the areas."""
    water = [(w["min"][0], w["min"][1], w["max"][0], w["max"][1], w["level"]) for w in meta.get("water", [])]
    levels = {}

    def heights(c):
        if c not in levels:
            x, z = (c[0] + 0.5) * CELL + 0.013, (c[1] + 0.5) * CELL + 0.017
            got = []
            if inside(x, z):
                for y, ny in mesh.column(x, z):
                    if ny >= TOP and not any(a < x < cc and b < z < d and y < lv for a, b, cc, d, lv in water):
                        got.append(y)
            levels[c] = got
        return levels[c]
    seen = {}
    todo = collections.deque()
    for s in meta.get("spawns", []):
        x, y, z = s["pos"]
        c = (int(math.floor(x / CELL)), int(math.floor(z / CELL)))
        for h in heights(c):
            if y - 3.0 < h < y + 0.6:
                seen.setdefault(c, set()).add(round(h, 2))
                todo.append((c, h))
                break
    while todo:
        c, y = todo.popleft()
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            m = (c[0] + dx, c[1] + dz)
            for h in heights(m):
                if h <= y + WALK_UP and round(h, 2) not in seen.get(m, ()):
                    seen.setdefault(m, set()).add(round(h, 2))
                    todo.append((m, h))
    return seen


def is_ridden(seen, x, z, y, tol=0.15):
    cx, cz = int(math.floor(x / CELL)), int(math.floor(z / CELL))
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            for h in seen.get((cx + dx, cz + dz), ()):
                if abs(h - y) <= tol:
                    return True
    return False


class Listed:
    def __init__(self, edges):
        self.grid = collections.defaultdict(list)
        for e in edges:
            p = e["pts"]
            for i in range(len(p) - 1):
                a, b = p[i], p[i + 1]
                for ix in range(int(math.floor((min(a[0], b[0]) - NEAR) / CELL)), int(math.floor((max(a[0], b[0]) + NEAR) / CELL)) + 1):
                    for iz in range(int(math.floor((min(a[2], b[2]) - NEAR) / CELL)), int(math.floor((max(a[2], b[2]) + NEAR) / CELL)) + 1):
                        self.grid[(ix, iz)].append((a, b))

    def near(self, p):
        for a, b in self.grid.get((int(math.floor(p[0] / CELL)), int(math.floor(p[2] / CELL))), ()):
            d = [b[i] - a[i] for i in range(3)]
            l2 = sum(x * x for x in d)
            t = 0.0 if l2 == 0 else max(0.0, min(1.0, sum((p[i] - a[i]) * d[i] for i in range(3)) / l2))
            if sum((p[i] - a[i] - t * d[i]) ** 2 for i in range(3)) <= NEAR * NEAR:
                return True
        return False


def candidate_edges(mesh):
    """Yields (a, b, out, tri): convex edges between a top and something steeper, or the end of a top."""
    ids, at = {}, []

    def vid(p):
        k = (round(p[0] * 1000), round(p[1] * 1000), round(p[2] * 1000))
        if k not in ids:
            ids[k] = len(at)
            at.append(p)
        return ids[k]
    side = collections.defaultdict(list)
    for k, p in enumerate(mesh.tri):
        if mesh.normal[k] is None:
            continue
        v = [vid(q) for q in p]
        if len(set(v)) < 3:
            continue
        for i in range(3):
            side[(min(v[i], v[(i + 1) % 3]), max(v[i], v[(i + 1) % 3]))].append((k, v[(i + 2) % 3]))
    for (i, j), t in side.items():
        a, b = at[i], at[j]
        for x in range(len(t)):
            k, ok = t[x]
            if mesh.normal[k][1] < TOP:
                continue
            if len(t) == 1:
                # (nothing on the other side of it: the end of a top)
                o = outward(a, b, at[ok])
                if o:
                    yield a, b, o, k
                continue
            for y in range(len(t)):
                m, om = t[y]
                if x == y or mesh.normal[m][1] >= TOP:
                    continue
                na, nb = mesh.normal[k], mesh.normal[m]
                if sum(na[q] * nb[q] for q in range(3)) > TURN:
                    continue
                c = at[om]
                l = math.sqrt(sum((c[q] - a[q]) ** 2 for q in range(3))) or 1.0
                # (convex: the other face lies below the plane of the top)
                if sum(na[q] * (c[q] - a[q]) for q in range(3)) / l > -0.02:
                    continue
                o = math.hypot(nb[0], nb[2])
                if o > 0.2:
                    yield a, b, (nb[0] / o, nb[2] / o), k


def outward(a, b, c):
    dx, dz = b[0] - a[0], b[2] - a[2]
    l = math.hypot(dx, dz)
    if l < 1e-4:
        return None
    o = (dz / l, -dx / l)
    if (c[0] - a[0]) * o[0] + (c[2] - a[2]) * o[1] > 0:
        o = (-o[0], -o[1])
    return o


def look(level, counted=None):
    mesh = Mesh(level)
    meta = json.load(open(os.path.join(level, "meta.json")))
    inside = area_of(meta)
    seen = ridden(mesh, meta, inside)
    listed = Listed(json.load(open(os.path.join(level, "edges.json"))))
    counted = counted if counted is not None else collections.Counter()
    got = []                                       # [point, length, high, object]
    done, taken = set(), set()
    for a, b, o, k in candidate_edges(mesh):
        dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        l = math.sqrt(dx * dx + dy * dy + dz * dz)
        if l < 0.01 or abs(dy) > SLOPE * l:
            counted["steeper than 45 degrees or a point"] += 1
            continue
        key = (round(min(a[0], b[0]), 2), round(min(a[2], b[2]), 2), round(max(a[0], b[0]), 2), round(max(a[2], b[2]), 2), round((a[1] + b[1]) / 2, 2))
        if key in done:
            continue
        done.add(key)
        n = max(1, int(round(l / STEP)))
        for i in range(n):
            t = (i + 0.5) / n
            p = (a[0] + dx * t, a[1] + dy * t, a[2] + dz * t)
            if not inside(p[0], p[2]):
                counted["outside the areas"] += 1
                continue
            if listed.near(p):
                counted["in the list"] += 1
                continue
            # (in something solid: the border of a floor that lies in a wall, a ring's inner face behind a plate: nobody sees it)
            if any(sum(1 if ny > 0 else -1 for y, ny in mesh.column(p[0] + o[0] * e, p[2] + o[1] * e) if y > p[1] + 0.015 and abs(ny) > 0.02) > 0 for e in (-0.02, 0.02)):
                counted["inside something solid"] += 1
                continue
            # (a hand's breadth of drop: 3 cm beside it, where the steeper face looks to, the ground is at least 9 cm lower: a rim's inner side has the plate level with it)
            close = [y for y, ny in mesh.column(p[0] + o[0] * 0.03, p[2] + o[1] * 0.03) if y < p[1] + 0.02]
            if close and close[0] > p[1] - LOW:
                counted["level with it at 3 cm: no step there"] += 1
                continue
            good = None
            stood = False
            for s in BESIDE:
                x, z = p[0] + o[0] * s, p[2] + o[1] * s
                col = mesh.column(x, z)
                over = sum(1 if ny > 0 else -1 for y, ny in col if y > p[1] + 0.10 and abs(ny) > 0.02)
                if over > 0:
                    stood = True
                    continue
                below = [(y, ny) for y, ny in col if y < p[1] - 0.005]
                if not below:
                    continue
                y, ny = below[0]
                h = p[1] - y
                if ny >= TOP and LOW <= h <= HIGH and is_ridden(seen, x, z, y):
                    good = h
                    break
            if good is None:
                counted["something stands against it" if stood else "nothing to be ridden beside it, or too low or too high"] += 1
                continue
            # (two things that share a line, or a thing that overlaps another: the line once)
            cell = (owner_of(mesh.owner, k), round(p[0] / 0.08), round(p[1] / 0.08), round(p[2] / 0.08), round(o[0]), round(o[1]))
            if cell in taken:
                counted["the same place twice"] += 1
                continue
            taken.add(cell)
            got.append((p, l / n, good, owner_of(mesh.owner, k)))
    return pieces(got, counted)


def pieces(got, counted):
    """Samples that lie within 25 cm of each other, of one object, are one piece."""
    grid = collections.defaultdict(list)
    for i, q in enumerate(got):
        grid[tuple(int(math.floor(x / 0.25)) for x in q[0])].append(i)
    left = set(range(len(got)))
    rows = []
    while left:
        i = left.pop()
        piece, todo = [i], [i]
        while todo:
            j = todo.pop()
            c = tuple(int(math.floor(x / 0.25)) for x in got[j][0])
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    for dz in (-1, 0, 1):
                        for m in grid.get((c[0] + dx, c[1] + dy, c[2] + dz), ()):
                            if m in left and got[m][3] == got[j][3] and sum((got[m][0][q] - got[j][0][q]) ** 2 for q in range(3)) <= 0.0625:
                                left.discard(m)
                                piece.append(m)
                                todo.append(m)
        pts = [got[m][0] for m in piece]
        length = sum(got[m][1] for m in piece)
        if length < MIN:
            counted["shorter than %.1f m" % MIN] += 1
            continue
        lo = [min(p[q] for p in pts) for q in range(3)]
        hi = [max(p[q] for p in pts) for q in range(3)]
        hs = sorted(got[m][2] for m in piece)
        # (the two ends: the pair of its points that lie furthest along its longest side)
        ax = max(range(3), key=lambda q: hi[q] - lo[q])
        a, b = min(pts, key=lambda p: p[ax]), max(pts, key=lambda p: p[ax])
        rows.append({"object": got[piece[0]][3], "length": round(length, 2), "from": [round(x, 2) for x in a], "to": [round(x, 2) for x in b], "lo": [round(x, 2) for x in lo], "hi": [round(x, 2) for x in hi],
                     "high": round(hs[len(hs) // 2], 3), "low": round(hs[0], 3), "top": round(hs[-1], 3), "samples": len(piece)})
    rows.sort(key=lambda r: (-r["length"], r["object"]))
    return rows


def reason_for(row, reasons):
    for i, r in enumerate(reasons):
        o = r["object"]
        if o != row["object"] and not (o.endswith("/*") and row["object"].startswith(o[:-1])):
            continue
        if "within" in r:
            lo, hi = r["within"]
            if not all(lo[q] <= row["lo"][q] and row["hi"][q] <= hi[q] for q in range(3)):
                continue
        return i
    return None


def main(a):
    level, reasons_f, out, every = a[0], "", "", False
    it = iter(a[1:])
    for x in it:
        if x == "--reasons":
            reasons_f = next(it)
        elif x == "--out":
            out = next(it)
        elif x == "--all":
            every = True
    counted = collections.Counter()
    rows = look(level, counted)
    reasons = json.load(open(reasons_f)) if reasons_f else []
    used, without = set(), []
    for r in rows:
        i = reason_for(r, reasons)
        r["why"] = reasons[i]["why"] if i is not None else ""
        if i is None:
            without.append(r)
        else:
            used.add(i)
    stale = [r for i, r in enumerate(reasons) if i not in used]
    if out:
        json.dump({"level": level, "pieces": rows, "counted": dict(counted)}, open(out, "w"), indent=1)
    print("%d pieces of %.0f m of convex edge, 9 cm to 1.1 m over ground that can be ridden, that are in no list of edges (and %s)" % (len(rows), sum(r["length"] for r in rows), "; ".join("%d samples: %s" % (n, k) for k, n in counted.most_common())))
    by = collections.defaultdict(lambda: [0, 0.0])
    for r in rows:
        by[r["why"] or "WITHOUT A REASON"][0] += 1
        by[r["why"] or "WITHOUT A REASON"][1] += r["length"]
    for k, (n, l) in sorted(by.items(), key=lambda q: -q[1][1]):
        print("  %4d pieces, %7.1f m: %s" % (n, l, k))
    for r in (rows if every else without):
        print("%s%-34s %6.1f m, %.2f m over the ground (%.2f to %.2f), from %s to %s" % ("" if r["why"] else "without a reason: ", r["object"], r["length"], r["high"], r["low"], r["top"], r["from"], r["to"]))
    for r in stale:
        print("a reason that fits nothing: %s %s" % (r["object"], r["why"]))
    return 1 if without or stale else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
