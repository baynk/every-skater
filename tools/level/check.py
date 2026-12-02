"""Validate the built level and write work/level/check.txt and check.json.

  blender -b --factory-startup -P tools/level/check.py [-- --only edges,holes,...] [--work DIR] [--level DIR]

Reads work/level/build.npz (plan space) written by build.py. Thresholds are the ones in the brief for the
level: edges within 5 mm of collision, steps over 3 mm reported, ridden facets turn less than 2.5 degrees,
visual and collision within 2 cm near the ground, every zone reachable.
"""
import collections
import heapq
import json
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import numpy as np                                  # noqa: E402
from mathutils import Vector                         # noqa: E402
from mathutils.bvhtree import BVHTree                # noqa: E402

import export                                        # noqa: E402
import geo                                           # noqa: E402
import mesh                                          # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
WORK = ARGS[ARGS.index("--work") + 1] if "--work" in ARGS else os.path.join(ROOT, "work", "level")
LEVEL = ARGS[ARGS.index("--level") + 1] if "--level" in ARGS else os.path.join(ROOT, "game", "level")
CELL = 0.25
lines = []
result = collections.OrderedDict()


def say(s=""):
    lines.append(s)
    print(s)


class World:
    def __init__(self):
        d = np.load(os.path.join(WORK, "build.npz"), allow_pickle=True)
        self.d = d
        self.v, self.t, self.part = d["v"], d["t"], d["part"]
        self.n = mesh.tri_normals(self.v, self.t)
        self.area = mesh.tri_area(self.v, self.t)
        self.names, self.zones, self.groups, self.ride = d["part_name"], d["part_zone"], d["part_group"], d["part_ride"]
        self.surf = d["surfs"][d["surf"]]
        self.bvh = BVHTree.FromPolygons([tuple(p) for p in self.v.tolist()], [tuple(q) for q in self.t.tolist()], all_triangles=True)
        self.meta = json.load(open(os.path.join(LEVEL, "meta.json")))
        off = np.r_[0, np.cumsum(d["edge_n"])]
        self.edges = []
        for i in range(len(d["edge_n"])):
            self.edges.append({"pts": d["edge_pts"][off[i]:off[i + 1]], "kind": str(d["edge_kind"][i]), "name": str(d["edge_name"][i]), "group": int(d["edge_group"][i]),
                               "out": d["edge_out"][i], "surf": str(d["edge_surf"][i]), "zone": str(d["edge_zone"][i]), "closed": bool(d["edge_closed"][i])})

    def ray(self, o, dr, dist):
        return self.bvh.ray_cast(Vector(o), Vector(dr), dist)

    def down(self, x, y, z, dist=60.0):
        h = self.bvh.ray_cast(Vector((x, y, z)), Vector((0, 0, -1)), dist)
        return (None, None, None) if h[0] is None else (h[0][2], h[2], h[1])

    def who(self, tri):
        p = self.part[tri]
        return "%s/%s" % (self.zones[p], self.names[p])


def samples(pts, step):
    pts = np.asarray(pts, float)
    out = []
    for a, b in zip(pts[:-1], pts[1:]):
        L = np.linalg.norm(b - a)
        k = max(1, int(math.ceil(L / step)))
        for i in range(k):
            out.append(a + (b - a) * (i / k))
    out.append(pts[-1])
    return np.array(out)


# ---- 1. edges lie on collision ------------------------------------------------------------------

def check_edges(w):
    say("1. EDGES ON COLLISION")
    worst, seen = [], []
    V = w.d["vis"].astype(float)
    drawn = BVHTree.FromPolygons([tuple(p) for p in V.reshape(-1, 3).tolist()], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(V))], all_triangles=True)
    far = lambda b, p: (lambda h: 9.9 if h[0] is None else h[3])(b.find_nearest(Vector(p), 0.5))
    for e in w.edges:
        S = samples(e["pts"], 0.2)
        worst.append((max(far(w.bvh, p) for p in S), e["name"], e["zone"], e["kind"]))
        seen.append((max(far(drawn, p) for p in S), e["name"], e["zone"], e["kind"]))
    worst.sort(reverse=True)
    seen.sort(reverse=True)
    bad = [q for q in worst if q[0] > 0.005]
    say("   %d edges, %.0f m in all; worst distance to collision %.2f mm; over 5 mm: %d" % (len(w.edges), sum(geo.polylen(e["pts"]) for e in w.edges), worst[0][0] * 1000, len(bad)))
    for q in bad[:20]:
        say("     %.1f mm  %s (%s, %s)" % (q[0] * 1000, q[1], q[2], q[3]))
    bads = [q for q in seen if q[0] > 0.02]
    say("   worst distance to the picture %.2f mm (%s); over 2 cm: %d" % (seen[0][0] * 1000, seen[0][1], len(bads)))
    for q in bads[:20]:
        say("     %.1f mm  %s (%s, %s)" % (q[0] * 1000, q[1], q[2], q[3]))
    result["edges"] = {"count": len(w.edges), "worst_mm": worst[0][0] * 1000, "over_5mm": len(bad), "worst_drawn_mm": seen[0][0] * 1000, "drawn_over_20mm": len(bads)}


def check_clearance(w):
    say("2. CLEARANCE OVER EDGES (2.4 m wanted)")
    low = []
    for e in w.edges:
        mn, at = 9.0, None
        for p in samples(e["pts"], 0.25):
            # the line the board rides and the body a little to each side of it
            for o in (np.zeros(3), e["out"] * 0.2, e["out"] * -0.2):
                h = w.ray(p + o + np.array([0, 0, 0.12]), (0, 0, 1), 2.6)
                if h[0] is None:
                    continue
                if h[3] + 0.12 < mn:
                    mn, at = h[3] + 0.12, (p, h[2])
        if mn < 2.4:
            low.append((mn, e["name"], e["zone"], w.who(at[1]), at[0].round(2).tolist()))
    low.sort()
    say("   edges with less than 2.4 m above them: %d" % len(low))
    for q in low[:30]:
        say("     %.2f m  %s (%s) under %s at %s" % q)
    result["clearance"] = {"under_2.4m": len(low)}


# ---- 3. ground everywhere ------------------------------------------------------------------------

def play_area():
    """Plan polygons that must have ground, with the height rays start from."""
    return [("open", [(-51.45, -36.95), (66.95, -36.95), (66.95, 52.65), (46.9, 52.65), (46.9, 54.9), (0.5, 54.9), (0.5, 49.9), (-51.45, 49.9)], 12.0),
            ("under terrace", [(-7.4, -9.4), (43.4, -9.4), (43.4, -0.6), (-7.4, -0.6)], 2.1),
            ("passage", [(43.5, -9.2), (46.9, -9.2), (46.9, -4.8), (43.5, -4.8)], 1.6),
            ("trench", [(28.3, -0.5), (29.7, -0.5), (29.7, 5.0), (28.3, 5.0)], 1.5),
            ("west pipe", [(16.2, 19.5), (17.8, 19.5), (17.8, 27.0), (16.2, 27.0)], 4.0),
            ("east pipe", [(28.2, 19.5), (29.8, 19.5), (29.8, 27.0), (28.2, 27.0)], 4.0)]


def check_ground(w):
    say("3. GROUND EVERYWHERE (rays down on a %.2f m grid, shifted off round numbers)" % CELL)
    tot, holes, under, flipped, inside = 0, [], [], [], 0
    for nm, poly, z0 in play_area():
        P = np.array(poly)
        xs = np.arange(P[:, 0].min() + 0.0137, P[:, 0].max(), CELL)
        ys = np.arange(P[:, 1].min() + 0.0171, P[:, 1].max(), CELL)
        for x in xs:
            for y in ys:
                if not geo.inside(poly, (x, y)):
                    continue
                tot += 1
                z, tri, n = w.down(x, y, z0)
                if z is None:
                    holes.append((nm, round(x, 2), round(y, 2)))
                elif z < -3.0:
                    under.append((nm, round(x, 2), round(y, 2), round(z, 2)))
                elif n[2] < -0.01:
                    up = w.ray((x, y, z0), (0, 0, 1), 40.0)
                    sides = [(w.ray((x, y, z0), d, 5.0), d) for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0))]
                    if up[0] is not None and up[1][2] > 0.01 or any(h[0] is not None and h[1].dot(Vector(d)) > 0.01 for h, d in sides):
                        inside += 1                  # the ray began inside a wall: there is a back face beside or above it too
                        continue
                    flipped.append((nm, round(x, 2), round(y, 2), w.who(tri)))
    say("   %d rays: %d found nothing, %d fell to the river bed, %d hit the back of a face (%d began inside a wall)" % (tot, len(holes), len(under), len(flipped), inside))
    for q in (holes + under)[:25]:
        say("     hole %s" % (q,))
    c = collections.Counter(q[3] for q in flipped)
    for k, v in c.most_common(12):
        ex = [q for q in flipped if q[3] == k][0]
        say("     back face %d x %s e.g. %s" % (v, k, ex[1:3]))
    result["ground"] = {"rays": tot, "holes": len(holes), "river_bed": len(under), "back_faces": len(flipped)}


# ---- 4. cracks and little steps -------------------------------------------------------------------

def open_edges(w, sel):
    t = w.t[sel]
    idx = np.flatnonzero(sel)
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    own = np.concatenate([idx, idx, idx])
    third = np.concatenate([t[:, 2], t[:, 0], t[:, 1]])
    s = np.sort(e, axis=1)
    u, inv, cnt = np.unique(s, axis=0, return_inverse=True, return_counts=True)
    k = np.flatnonzero(cnt[inv] == 1)
    return e[k], own[k], third[k]


def check_cracks(w):
    say("4. CRACKS AND STEPS ALONG THE BORDERS OF RIDDEN SURFACES (after joining: borders nothing shares)")
    ride = w.ride[w.part] & (w.n[:, 2] > 0.35)
    E, own, third = open_edges(w, ride)
    allc = {}
    for i, q in enumerate(w.t.tolist()):
        for x, y in ((q[0], q[1]), (q[1], q[2]), (q[2], q[0])):
            k = (x, y) if x < y else (y, x)
            allc[k] = allc.get(k, 0) + 1
    cracks, steps, n, shared = [], [], 0, 0
    for (a, b), tri, c in zip(E, own, third):
        if allc[(a, b) if a < b else (b, a)] > 1:
            shared += 1
            continue                                # joined to a wall or another piece with the same points
        pa, pb, pc = w.v[a], w.v[b], w.v[c]
        d = pb - pa
        L = np.linalg.norm(d)
        if L < 0.01:
            continue
        out = np.cross(d, w.n[tri])
        if np.dot(out, pc - pa) > 0:
            out = -out
        out = out / np.linalg.norm(out)
        for f in ([0.5] if L < 0.6 else np.linspace(0.1, 0.9, int(min(12, max(2, L / 0.5))))):
            p = pa + d * f
            n += 1
            # does anything else pass through this point of the border?
            near = [h for h in w.bvh.find_nearest_range(Vector(p), 0.06) if h[2] != tri and not (a in w.t[h[2]] and b in w.t[h[2]])]
            gap = min((h[3] for h in near), default=9.0)
            if gap < 0.0004:
                continue
            q = p + out * 0.03
            r = w.ray(q + np.array([0, 0, 0.15]), (0, 0, -1), 3.0)
            dz = None if r[0] is None else r[0][2] - q[2]
            if gap < 0.003:
                continue
            up = w.ray(p + np.array([0, 0, 0.005]), (0, 0, 1), 6.0)
            if up[0] is not None and up[1][2] > 0.01:
                continue                            # the border runs inside a wall or kerb that stands on it
            if dz is not None and abs(dz) < 0.06:
                (steps if abs(dz) > 0.003 else cracks).append((gap, p.round(3).tolist(), w.who(tri), w.who(r[2])))
            elif gap > 0.05 and (dz is None or dz < -0.15):
                # an edge over a drop with no wall under it: hollow
                cracks.append((gap, p.round(3).tolist(), w.who(tri), "nothing"))
    say("   %d borders shared with a neighbour, %d samples on borders that are not: %d cracks or hollow edges, %d steps 3-60 mm" % (shared, n, len(cracks), len(steps)))
    for nm, lst in (("crack", cracks), ("step", steps)):
        agg = collections.defaultdict(list)
        for q in lst:
            agg[(q[2], q[3])].append(q)
        for k, v in sorted(agg.items(), key=lambda q: -len(q[1]))[:25]:
            m = max(v)
            say("     %s %4d x up to %.1f mm between %s and %s, e.g. %s" % (nm, len(v), m[0] * 1000, k[0], k[1], m[1]))
    result["cracks"] = {"shared": shared, "samples": n, "cracks": len(cracks), "steps_3mm_6cm": len(steps)}


def check_steps(w):
    say("4b. LITTLE STEPS (walking 1 cm at a time along a grid of lines 0.5 m apart: 3-60 mm jumps in height)")
    X0, X1, Y0, Y1 = -51.4, 66.9, -36.9, 54.9
    found = []
    cnt = 0
    h = 0.05

    def z_at(x, y, z0):
        r = w.bvh.ray_cast(Vector((x, y, z0)), Vector((0, 0, -1)), 30.0)
        return (None, None) if r[0] is None else (r[0][2], r[2])
    for axis in (0, 1):
        lo, hi, l2, h2 = (X0, X1, Y0, Y1) if axis == 0 else (Y0, Y1, X0, X1)
        for o in np.arange(l2 + 0.2371, h2, 0.5):
            prev = None
            for s in np.arange(lo + 0.0113, hi, h):
                p = (s, o) if axis == 0 else (o, s)
                z, tri = z_at(p[0], p[1], 12.0)
                cnt += 1
                if prev is not None and z is not None and prev[0] is not None and abs(z - prev[0]) < 0.12:
                    n0, n1 = w.n[prev[1]], w.n[tri]
                    if n0[2] > 0.3 and n1[2] > 0.3:
                        # heights the two surfaces would have half way
                        k = axis
                        m0 = prev[0] - n0[k] / n0[2] * h / 2
                        m1 = z + n1[k] / n1[2] * h / 2
                        lim = 0.004 + 0.02 * max(1 - n0[2], 1 - n1[2])
                        if abs(m1 - m0) > lim:
                            # look closer: is there a jump within a millimetre?
                            a, b = s - h, s
                            za, zb = prev[0], z
                            for _ in range(6):
                                mid = (a + b) / 2
                                q = (mid, o) if axis == 0 else (o, mid)
                                zm, tm = z_at(q[0], q[1], 12.0)
                                if zm is None:
                                    break
                                if abs(zm - za) > abs(zb - zm):
                                    b, zb = mid, zm
                                else:
                                    a, za = mid, zm
                            j = abs(zb - za)
                            if 0.003 < j < 0.06 and w.ride[w.part[tri]] and w.ride[w.part[prev[1]]]:
                                found.append((j, p, w.who(prev[1]), w.who(tri)))
                prev = (z, tri)
    agg = collections.defaultdict(list)
    for q in found:
        agg[tuple(sorted((q[2], q[3])))].append(q)
    say("   %d samples, %d jumps" % (cnt, len(found)))
    for k, v in sorted(agg.items(), key=lambda q: -len(q[1]))[:25]:
        m = max(v)
        say("     %4d x up to %.1f mm between %s and %s, e.g. (%.2f, %.2f)" % (len(v), m[0] * 1000, k[0], k[1], m[1][0], m[1][1]))
    result["steps"] = {"samples": cnt, "jumps": len(found)}


# ---- 5. smoothness ---------------------------------------------------------------------------------

def check_smooth(w):
    say("5. FACETS OF RIDDEN SURFACES (angle between neighbours; lips and corners over 12 degrees are meant)")
    ride = w.ride[w.part] & (w.n[:, 2] > -0.2)
    idx = np.flatnonzero(ride)
    t = w.t[idx]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    own = np.concatenate([idx, idx, idx])
    third = np.concatenate([t[:, 2], t[:, 0], t[:, 1]])
    s = np.sort(e, axis=1)
    order = np.lexsort((s[:, 1], s[:, 0]))
    s, own, third = s[order], own[order], third[order]
    same = np.flatnonzero((s[1:] == s[:-1]).all(1))
    i, j = own[same], own[same + 1]
    L = np.linalg.norm(w.v[s[same][:, 0]] - w.v[s[same][:, 1]], axis=1)
    ok = (w.area[i] > 2e-5) & (w.area[j] > 2e-5) & (L > 0.004)
    i, j, L = i[ok], j[ok], L[ok]
    tc = third[same + 1][ok]
    pa = w.v[s[same][ok][:, 0]]
    ang = np.degrees(np.arccos(np.clip((w.n[i] * w.n[j]).sum(1), -1, 1)))
    conc = ((w.v[tc] - pa) * w.n[i]).sum(1) > 0
    over = (ang > 2.5) & (ang <= 12.0)
    say("   %d shared edges; %d between 2.5 and 12 degrees (%.1f m of %.0f m)" % (len(ang), over.sum(), L[over].sum(), L.sum()))
    agg = collections.defaultdict(lambda: [0, 0.0, 0.0, None])
    for k in np.flatnonzero(over):
        key = tuple(sorted((w.who(i[k]), w.who(j[k]))))
        q = agg[key]
        q[0] += 1
        q[1] += L[k]
        if ang[k] > q[2]:
            q[2], q[3] = ang[k], pa[k].round(2).tolist()
    for k, q in sorted(agg.items(), key=lambda x: -x[1][2])[:30]:
        say("     %5d edges %7.1f m up to %.2f deg  %s at %s" % (q[0], q[1], q[2], k[0] if k[0] == k[1] else " | ".join(k), q[3]))
    # concave creases: the foot of anything that meets the floor without a radius
    cr = conc & (ang > 5.0)
    agg = collections.defaultdict(lambda: [0.0, 0.0, None])
    for k in np.flatnonzero(cr):
        key = tuple(sorted((w.who(i[k]), w.who(j[k]))))
        q = agg[key]
        q[0] += L[k]
        if ang[k] > q[1]:
            q[1], q[2] = ang[k], pa[k].round(2).tolist()
    say("   concave creases over 5 degrees between ridden faces: %.1f m" % L[cr].sum())
    for k, q in sorted(agg.items(), key=lambda x: -x[1][0])[:25]:
        say("     %6.2f m up to %.1f deg  %s at %s" % (q[0], q[1], k[0] if k[0] == k[1] else " | ".join(k), q[2]))
    result["smooth"] = {"shared_edges": int(len(ang)), "over_2.5": int(over.sum()), "max_under_12": float(ang[ang <= 12].max()), "concave_over_5_m": float(L[cr].sum())}


# ---- 6. picture against collision --------------------------------------------------------------------

class Soup:
    """Distance from a point to a triangle soup. The tree answers in single precision and is off by centimetres on triangles
    twenty metres long, so whatever it calls far away is measured again in double precision."""

    def __init__(self, T, tree):
        self.T, self.tree = T, tree
        self.lo, self.hi = T.min(1), T.max(1)

    def dist(self, p, limit=0.02, reach=1.0):
        h = self.tree.find_nearest(Vector(p), reach)
        d = reach if h[0] is None else h[3]
        if d <= limit:
            return d
        near = np.where(((self.lo <= p + d) & (self.hi >= p - d)).all(1))[0]
        return min([d] + [_point_tri(p, self.T[i]) for i in near])


def _point_tri(p, t):
    a, b, c = t
    n = np.cross(b - a, c - a)
    m = n.dot(n)
    if m > 1e-18:
        q = p - n * ((p - a).dot(n) / m)
        if all(np.cross(y - x, q - x).dot(n) >= 0 for x, y in ((a, b), (b, c), (c, a))):
            return float(np.linalg.norm(p - q))
    best = 1e9
    for x, y in ((a, b), (b, c), (c, a)):
        e = y - x
        s = np.clip((p - x).dot(e) / max(e.dot(e), 1e-18), 0, 1)
        best = min(best, float(np.linalg.norm(x + e * s - p)))
    return best


def check_visual(w, n=60000, seed=3):
    say("6. PICTURE AGAINST COLLISION (2 cm within 4 m of ground)")
    rng = np.random.default_rng(seed)
    V = w.d["vis"].astype(float)
    mats = w.d["mats"][w.d["vis_mat"]]
    c = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0])
    a = 0.5 * np.linalg.norm(c, axis=1)
    b = BVHTree.FromPolygons([tuple(p) for p in V.reshape(-1, 3).tolist()], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(V))], all_triangles=True)
    pick = rng.choice(len(V), n, p=a / a.sum())
    r1, r2 = np.sqrt(rng.random(n)), rng.random(n)
    P = V[pick, 0] * (1 - r1)[:, None] + V[pick, 1] * (r1 * (1 - r2))[:, None] + V[pick, 2] * (r1 * r2)[:, None]
    solid, drawn = Soup(w.v[w.t], w.bvh), Soup(V, b)
    bad = []
    cnt = [0, 0]
    zname = w.d["zones"][w.d["vis_zone"]]
    ridden = lambda q: bool(w.ride[w.part[q]])
    for k, p in enumerate(P):
        if not (-51.5 < p[0] < 67 and -37 < p[1] < 55):
            continue
        g = w.down(p[0], p[1], p[2] + 0.03, 4.1)
        if g[0] is None:
            continue
        # over ground that is ridden, or beside it: what is a wall's foot or top is told apart by what lies 0.3 m around
        near = ridden(g[1]) or any(q[0] is not None and ridden(q[1]) for q in (w.down(p[0] + dx, p[1] + dy, p[2] + 0.03, 4.1) for dx, dy in ((0.3, 0), (-0.3, 0), (0, 0.3), (0, -0.3))))
        cnt[0] += 1
        cnt[1] += near
        dist = solid.dist(p)
        if dist > 0.02:
            bad.append((dist, zname[pick[k]], mats[pick[k]], p.round(2).tolist(), near))
    say("   picture -> collision: %d samples with something solid less than 4 m below, %d more than 2 cm away" % (cnt[0], len(bad)))
    say("   of these over or beside ridden ground: %d, %d more than 2 cm away" % (cnt[1], sum(q[4] for q in bad)))
    for q in sorted((q for q in bad if q[4]), reverse=True)[:12]:
        say("     %.3f m  %s %s at %s" % q[:4])
    agg = collections.defaultdict(list)
    for q in bad:
        agg[(q[1], q[2])].append(q)
    for k, v in sorted(agg.items(), key=lambda q: -len(q[1]))[:15]:
        m = max(v)
        say("     %4d x %s %s up to %.2f m, e.g. %s" % (len(v), k[0], k[1], m[0], m[3]))
    # the other way: no invisible collision
    hid = w.d["part_hidden"][w.part]
    ar = w.area * (~hid)
    pick = rng.choice(len(w.t), n, p=ar / ar.sum())
    P = w.v[w.t[pick, 0]] * (1 - r1)[:, None] + w.v[w.t[pick, 1]] * (r1 * (1 - r2))[:, None] + w.v[w.t[pick, 2]] * (r1 * r2)[:, None]
    bad2 = []
    for k, p in enumerate(P):
        if not (-51.6 < p[0] < 67.1 and -37.1 < p[1] < 55.1):
            continue
        dist = drawn.dist(p)
        if dist > 0.02:
            bad2.append((dist, w.who(pick[k]), p.round(2).tolist()))
    say("   collision -> picture: %d samples, %d more than 2 cm away" % (n, len(bad2)))
    agg = collections.defaultdict(list)
    for q in bad2:
        agg[q[1]].append(q)
    for k, v in sorted(agg.items(), key=lambda q: -len(q[1]))[:15]:
        m = max(v)
        say("     %4d x %s up to %.2f m, e.g. %s" % (len(v), k, m[0], m[2]))
    result["visual"] = {"vis_samples": cnt[0], "vis_over_2cm": len(bad), "vis_ridden": cnt[1], "vis_ridden_over_2cm": sum(q[4] for q in bad), "col_samples": n, "col_over_2cm": len(bad2)}


AROUND = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0.7, 0.7, 0.1), (-0.7, 0.7, 0.1), (0.7, -0.7, 0.1), (-0.7, -0.7, 0.1)]


def drawn_tree(V):
    return BVHTree.FromPolygons([tuple(p) for p in V.reshape(-1, 3).tolist()], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(V))], all_triangles=True)


def eyes_over_ground(w, rng, n=9000):
    """Points 0.25 to 4 m over the ground of the whole play area, none of them inside a column."""
    eyes = []
    for nm, poly, z0 in play_area():
        A = np.array(poly)
        size = float(np.prod(A.max(0) - A.min(0)))
        for _ in range(max(60, int(n * size / 12000.0))):
            x, y = A.min(0) + rng.random(2) * (A.max(0) - A.min(0))
            if not geo.inside(poly, (x, y)):
                continue
            z, tri, nn = w.down(x, y, z0)
            if z is None or nn[2] < 0.3 or w.who(tri).endswith("/Tree"):                     # (the boughs of the trees are solid: nobody stands up there, in a crown)
                continue
            if any(s[0] is not None and float(np.array(s[1]) @ d) > 0.0 for d in AROUND for s in (w.ray((x, y, z + 0.1), d, 12.0),)):
                continue
            top = w.ray((x, y, z + 0.02), (0, 0, 1), 4.2)
            for h in (0.25, 0.9, 1.7, 4.0):
                if top[0] is None or (top[3] > h + 0.15 and top[1][2] < 0):
                    eyes.append((x, y, z + h))
    return np.array(eyes)


def check_fights(w, n=900000, seed=5, near=0.0032):
    """Two faces of the picture in one plane, looking the same way, over one another: they flicker."""
    say("6b. PICTURE ON PICTURE (faces that lie on one another, looking the same way)")
    rng = np.random.default_rng(seed)
    V = w.d["vis"].astype(float)
    mats, zname = w.d["mats"][w.d["vis_mat"]], w.d["zones"][w.d["vis_zone"]]
    c = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0])
    ln = np.linalg.norm(c, axis=1)
    N = c / np.maximum(ln, 1e-12)[:, None]
    a = 0.5 * ln
    mid = V.mean(1)
    a = np.where((mid[:, 0] > -60) & (mid[:, 0] < 75) & (mid[:, 1] > -45) & (mid[:, 1] < 63) & (mid[:, 2] < 16), a, 0.0)
    b = drawn_tree(V)
    eyes = eyes_over_ground(w, rng, 4000)
    pick = rng.choice(len(V), n, p=a / a.sum())
    r1, r2 = np.sqrt(rng.random(n)), rng.random(n)
    Q = V[pick, 0] * (1 - r1)[:, None] + V[pick, 1] * (r1 * (1 - r2))[:, None] + V[pick, 2] * (r1 * r2)[:, None]

    def inside(t, p, margin=0.004):
        nn = N[t]
        for i in range(3):
            e = V[t, (i + 1) % 3] - V[t, i]
            L = math.sqrt(float(e @ e))
            if L < 1e-9 or float(np.cross(nn, e) @ (p - V[t, i])) / L < margin:
                return False
        return True

    def seen(p, nn):
        q = p + nn * 0.006
        D = eyes - q
        L = np.linalg.norm(D, axis=1)
        ahead = np.where((D @ nn > 0.02 * L) & (L < 60.0))[0]
        if not len(ahead):
            return False
        best = ahead[np.argsort(L[ahead])[:60]]
        for i in np.concatenate([best, rng.choice(ahead, min(120, len(ahead)), replace=False)]):
            if b.ray_cast(Vector(q), Vector(D[i] / L[i]), float(L[i]))[0] is None:
                return True
        return False

    found = collections.defaultdict(list)
    for k in range(n):
        t, p = int(pick[k]), Q[k]
        hits = [h for h in b.find_nearest_range(Vector(p), near) if h[2] != t]
        for h in hits:
            o = h[2]
            if float(N[o] @ N[t]) < 0.999 or not inside(t, p) or not inside(o, p):
                continue
            if not seen(p, N[t]):
                continue                          # covered, or inside something solid, or under the ground
            key = tuple(sorted([(zname[t], mats[t]), (zname[o], mats[o])]))
            found[key].append(p.round(2).tolist())
            break
    per = a.sum() / n
    two = {k: v for k, v in found.items() if k[0][1] != k[1][1]}
    one = {k: v for k, v in found.items() if k[0][1] == k[1][1]}
    say("   %d samples; about %.1f m2 of two materials in %d places, %.1f m2 of one material in %d" % (n, per * sum(map(len, two.values())) / 2, len(two), per * sum(map(len, one.values())) / 2, len(one)))
    for title, q in (("two materials", two), ("one material", one)):
        for k, v in sorted(q.items(), key=lambda g: -len(g[1]))[:40]:
            say("     %-13s %7.2f m2  %s %s / %s %s  e.g. %s" % (title, per * len(v) / 2, k[0][0], k[0][1], k[1][0], k[1][1], v[:3]))
    result["fights"] = {"two_materials_m2": float(per * sum(map(len, two.values())) / 2), "one_material_m2": float(per * sum(map(len, one.values())) / 2)}


def check_backs(w, rays=90, seed=11):
    """What is drawn is drawn from its front only: looking about from anywhere on the ground, no face may be seen from behind."""
    say("6c. NOTHING IS SEEN FROM BEHIND (eyes 0.25, 0.9 and 1.7 m over the ground, and 4 m, looking in all directions)")
    rng = np.random.default_rng(seed)
    V = w.d["vis"].astype(float)
    mats, zname = w.d["mats"][w.d["vis_mat"]], w.d["zones"][w.d["vis_zone"]]
    b = drawn_tree(V)
    eyes = eyes_over_ground(w, rng)
    tot, bad = 0, collections.defaultdict(list)
    for e in eyes:
        D = rng.normal(size=(rays, 3))
        D /= np.linalg.norm(D, axis=1)[:, None]
        for d in D:
            h = b.ray_cast(Vector(e), Vector(d), 90.0)
            tot += 1
            if h[0] is not None and float(np.array(h[1]) @ d) > 0.02 and not any(float(np.array(q[1]) @ d) < -0.02 for q in b.find_nearest_range(h[0], 0.002)):
                bad[(zname[h[2]], mats[h[2]])].append((np.round(np.array(h[0]), 2).tolist(), np.round(e, 2).tolist()))
    k = sum(map(len, bad.values()))
    say("   %d eyes, %d looks: %d meet the back of a face, of %d kinds" % (len(eyes), tot, k, len(bad)))
    for q, v in sorted(bad.items(), key=lambda g: -len(g[1]))[:30]:
        say("     %5d x %s %s, e.g. %s" % (len(v), q[0], q[1], "; ".join("%s from %s" % g for g in v[:: max(1, len(v) // 3)][:3])))
    result["backs"] = {"looks": tot, "back_faces": k}


def check_holes(w, rays=200, seed=17):
    """Pieces meet everywhere: a look that goes down by more than 12 degrees meets something, in the picture and in the collision, and the
    collision from its front (one cannot look, or put a board, between two pieces into a solid)."""
    say("6d. NO HOLES (looks down by more than 12 degrees from everywhere on the ground that meet nothing, or the inside of something solid)")
    rng = np.random.default_rng(seed)
    b = drawn_tree(w.d["vis"].astype(float))
    eyes = eyes_over_ground(w, rng)
    eyes = eyes[eyes[:, 2] < 8.8]                            # from the tops of the outer walls (9.6) one looks out over the country
    tot, bad = 0, collections.defaultdict(list)
    for e in eyes:
        az, el = rng.random(rays) * 2 * math.pi, -np.radians(12.0 + 50.0 * rng.random(rays) ** 1.6)
        for a, t in zip(az, el):
            d = Vector((math.cos(a) * math.cos(t), math.sin(a) * math.cos(t), math.sin(t)))
            tot += 1
            h, c = b.ray_cast(Vector(e), d, 120.0), w.bvh.ray_cast(Vector(e), d, 120.0)
            if h[0] is None:
                bad["picture, nothing"].append((np.round(e, 2).tolist(), np.round(np.array(e) + np.array(d) * ((e[2] + 1.0) / -d[2]), 2).tolist()))
            if c[0] is None:
                bad["collision, nothing"].append((np.round(e, 2).tolist(), np.round(np.array(e) + np.array(d) * ((e[2] + 1.0) / -d[2]), 2).tolist()))
            elif c[1].dot(d) > 0.02 and not any(q[1].dot(d) < -0.02 for q in w.bvh.find_nearest_range(c[0], 0.002)):
                bad["collision, inside of %s" % w.who(c[2])].append((np.round(e, 2).tolist(), np.round(np.array(c[0]), 2).tolist()))
    k = sum(map(len, bad.values()))
    say("   %d eyes, %d looks: %d go through a hole" % (len(eyes), tot, k))
    for q, v in sorted(bad.items(), key=lambda g: -len(g[1]))[:30]:
        say("     %5d x %s, e.g. from %s" % (len(v), q, "; ".join("%s to %s" % g for g in v[:: max(1, len(v) // 4)][:4])))
    result["holes"] = {"looks": tot, "holes": k}


LEAK_SLICES = [(-0.40, [(10, -3)]), (0.02, [(10, -3)]), (0.20, [(10, -3)]), (0.55, [(10, -18)]), (1.00, [(10, -18)]), (2.75, [(-20, 0), (10, 5), (45.5, 5)]),
               (3.10, [(-20, 0)]), (3.35, [(0, -35)]), (4.30, [(0, -35)]), (5.12, [(-20, 40), (20, 53.5)]), (5.50, [(-20, 40), (20, 53.5)]), (6.20, [(-20, 40)]),
               (7.20, [(-20, 40)])]


def beyond(x, y):
    """Plan points past the walls round the world (the river lies south of the box that is flooded)."""
    return (x < -52.3 or x > 67.8 or y > 58.6 or (-35 < x < -1 and y > 51.0) or (-50 < x < -37 and y > 50.9) or (1 < x < 46 and y > 55.9)
            or (48 < x < 66 and y > 53.2))


def check_leaks(w, cell=0.07):
    """Flat slices of the collision, flooded from inside in steps of 7 cm: nothing of that width may get past the walls, or into a solid from which it does."""
    say("6e. NO WAY OUT (flat slices of the collision flooded from inside, %.0f cm steps)" % (cell * 100))
    x0, x1, y0, y1 = -55.0, 71.0, -36.6, 61.0
    nx, ny = int((x1 - x0) / cell), int((y1 - y0) / cell)
    tot = 0
    for z, starts in LEAK_SLICES:
        seen = np.zeros((nx, ny), bool)
        todo, frm, out = collections.deque(), {}, []
        for s in starts:
            c = (int((s[0] - x0) / cell), int((s[1] - y0) / cell))
            seen[c] = True
            todo.append(c)
        while todo:
            i, j = todo.popleft()
            x, y = x0 + i * cell + 0.0031, y0 + j * cell + 0.0017
            if beyond(x, y):
                out.append((i, j))
                continue
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                a, b = i + di, j + dj
                if 0 <= a < nx and 0 <= b < ny and not seen[a, b] and w.bvh.ray_cast(Vector((x, y, z)), Vector((di, dj, 0)), cell)[0] is None:
                    seen[a, b] = True
                    frm[(a, b)] = (i, j)
                    todo.append((a, b))
        tot += len(out)
        say("   z %5.2f: %6.0f m2 reached, %d cells of it beyond the walls" % (z, seen.sum() * cell * cell, len(out)))
        if out:
            trail = [out[0]]
            while trail[-1] in frm:
                trail.append(frm[trail[-1]])
            say("     the way there: %s" % " ".join("(%.1f %.1f)" % (x0 + i * cell, y0 + j * cell) for i, j in trail[::-1][:: max(1, len(trail) // 24)]))
    result["leaks"] = tot


# ---- 7. getting about --------------------------------------------------------------------------------

class Nav:
    """Layered height field: up to 4 walkable heights per cell, joined where a skater could go."""

    def __init__(self, w, cell=0.25):
        self.w, self.cell = w, cell
        self.x0, self.y0 = -51.45 + 0.0137, -36.95 + 0.0171
        self.nx, self.ny = int((66.95 - self.x0) / cell), int((54.9 - self.y0) / cell)
        self.z, self.grp = {}, {}
        for i in range(self.nx):
            x = self.x0 + i * cell
            for j in range(self.ny):
                y = self.y0 + j * cell
                z0, lay = 12.0, []
                for _ in range(8):
                    h = w.bvh.ray_cast(Vector((x, y, z0)), Vector((0, 0, -1)), 20.0)
                    if h[0] is None:
                        break
                    z0 = h[0][2] - 0.02
                    if h[1][2] > 0.05 and h[0][2] > -3.0:
                        up = w.bvh.ray_cast(Vector((x, y, h[0][2] + 0.03)), Vector((0, 0, 1)), 40.0)
                        if up[0] is None or (up[1][2] < 0.01 and up[3] > 1.65):       # headroom, and not inside a wall
                            lay.append((h[0][2], h[2]))
                if lay:
                    self.z[(i, j)] = lay

    def xy(self, c):
        return self.x0 + c[0] * self.cell, self.y0 + c[1] * self.cell

    def find(self, p):
        c = (int(round((p[0] - self.x0) / self.cell)), int(round((p[1] - self.y0) / self.cell)))
        best = None
        for k, (z, tri) in enumerate(self.z.get(c, [])):
            if best is None or abs(z - p[2]) < abs(self.z[c][best][0] - p[2]):
                best = k
        return None if best is None else (c, best)

    def links(self, node):
        c, k = node
        z, tri = self.z[c][k]
        x, y = self.xy(c)
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            d = (c[0] + di, c[1] + dj)
            lay = self.z.get(d)
            if not lay:
                continue
            L = self.cell * math.hypot(di, dj)
            for m, (z2, t2) in enumerate(lay):
                up = z2 - z
                steep = self.w.n[tri][2] < 0.8 or self.w.n[t2][2] < 0.8
                if up > (1.3 if steep and self.w.ride[self.w.part[t2]] else 0.75):
                    continue
                if up < -6.0:
                    continue
                zz = max(z, z2)
                h = self.w.bvh.ray_cast(Vector((x, y, zz + 0.35)), Vector((di, dj, 0)), L)
                if h[0] is not None:
                    continue
                if abs(up) > 0.5:                    # and nothing between the two heights
                    q = self.xy(d) if up < 0 else (x, y)
                    h = self.w.bvh.ray_cast(Vector((q[0], q[1], zz + 0.35)), Vector((0, 0, -1)), abs(up) + 0.25)
                    if h[0] is not None:
                        continue
                yield (d, m), L, up

    def flood(self, start):
        seen = {start}
        q = collections.deque([start])
        while q:
            n = q.popleft()
            for m, L, up in self.links(n):
                if m not in seen:
                    seen.add(m)
                    q.append(m)
        return seen


def check_reach(w):
    say("7. REACHABILITY (0.25 m layered grid; up at most an ollie of 0.75 m, down at most 6 m)")
    t = time.time()
    nav = Nav(w)
    g = lambda p: (p[0], -p[2], p[1])
    sp = {s["name"]: nav.find(g(s["pos"])) for s in w.meta["spawns"]}
    adj, rev = {}, collections.defaultdict(list)
    for c, lay in nav.z.items():
        for k in range(len(lay)):
            adj[(c, k)] = [m for m, L, up in nav.links((c, k))]
            for m in adj[(c, k)]:
                rev[m].append((c, k))

    def flood(start, graph):
        seen, q = {start}, collections.deque([start])
        while q:
            n = q.popleft()
            for m in graph.get(n, ()):
                if m not in seen:
                    seen.add(m)
                    q.append(m)
        return seen
    home = sp["Headworks"]
    fwd, back = flood(home, adj), flood(home, rev)
    miss = []
    for nm, n in sp.items():
        if n is None or n not in fwd or n not in back:
            miss.append((nm, n is not None and n in fwd, n is not None and n in back))
    say("   %d cells, %d nodes; spawns not reachable both ways: %d" % (len(nav.z), len(adj), len(miss)))
    for q in miss:
        say("     %s (from Headworks %s, back %s)" % q)
    tab = {}
    for z in w.meta["zones"]:
        if not z["area"]:
            continue
        poly = [(a[0], -a[1]) for a in z["area"]]
        P = np.array(poly)
        tot = ok = 0
        for (c, k) in adj:
            x, y = nav.xy(c)
            if P[:, 0].min() < x < P[:, 0].max() and P[:, 1].min() < y < P[:, 1].max() and geo.inside(poly, (x, y)):
                tot += 1
                ok += (c, k) in fwd and (c, k) in back
        tab[z["name"]] = (ok, tot)
        say("   %-11s %5.1f %% of %d walkable cells reachable and left again" % (z["name"], 100.0 * ok / max(tot, 1), tot))
    lost = collections.defaultdict(list)
    for (c, k) in adj:
        if (c, k) not in fwd or (c, k) not in back:
            z, tri = nav.z[c][k]
            lost[w.who(tri)].append((z, nav.xy(c), (c, k) in fwd, (c, k) in back))
    for nm, v in sorted(lost.items(), key=lambda q: -len(q[1]))[:14]:
        e = v[len(v) // 2]
        say("     not both ways: %5d cells on %s, z %.2f..%.2f, e.g. (%.1f, %.1f) reached %s, left %s" % (len(v), nm, min(q[0] for q in v), max(q[0] for q in v), e[1][0], e[1][1], e[2], e[3]))
    result["reach"] = {"spawns_missing": len(miss), "zones": {k: round(100.0 * a / max(b, 1), 1) for k, (a, b) in tab.items()}}
    live = fwd & back
    # one place in every square metre where a skater can come to stand, for getout.gd
    spots = []
    for (c, k) in sorted(live):
        z, tri = nav.z[c][k]
        if c[0] % 4 == 2 and c[1] % 4 == 2 and w.n[tri][2] > 0.8:
            x, y = nav.xy(c)
            spots.append([round(float(x), 3), round(float(y), 3), round(float(z), 3)])
    json.dump(spots, open(os.path.join(WORK, "floor.json"), "w"))
    # distance to the next obstacle along a clear path
    obst = set()
    for (c, k) in live:
        z, tri = nav.z[c][k]
        if w.groups[w.part[tri]] > 0:
            obst.add((c, k))
    ecell = collections.defaultdict(list)
    for e in w.edges:
        for p in samples(e["pts"], 0.25):
            n = nav.find(p)
            if n:
                for dk in range(len(nav.z[n[0]])):
                    ecell[n[0]].append(p[2])
    for c, zs in ecell.items():
        for k, (z, tri) in enumerate(nav.z[c]):
            if any(-0.2 <= zz - z <= 1.0 for zz in zs) and (c, k) in live:
                obst.add((c, k))
    dist = {n: 0.0 for n in obst}
    pq = [(0.0, n) for n in obst]
    heapq.heapify(pq)
    while pq:
        d, n = heapq.heappop(pq)
        if d > dist.get(n, 1e9):
            continue
        for m in rev.get(n, ()):
            if m not in live:
                continue
            L = nav.cell * math.hypot(m[0][0] - n[0][0], m[0][1] - n[0][1])
            if d + L < dist.get(m, 1e9):
                dist[m] = d + L
                heapq.heappush(pq, (d + L, m))
    far = max(dist.items(), key=lambda q: q[1]) if dist else (None, 0)
    say("   farthest walkable point from an obstacle along a clear path: %.1f m at %s (18 m allowed)" % (far[1], tuple(round(v, 1) for v in nav.xy(far[0][0]))))
    result["reach"]["farthest_obstacle_m"] = round(far[1], 2)
    say("   (%.0f s)" % (time.time() - t))
    check_pinch(w, nav, live)
    check_areas(w, nav, live)
    check_water(w, nav, live)
    return nav, live


def check_pinch(w, nav, live):
    say("7b. PINCHES (floor between two upright things less than 0.5 m apart)")
    bad = collections.defaultdict(list)
    for (c, k) in live:
        z, tri = nav.z[c][k]
        if w.n[tri][2] < 0.9 or not w.ride[w.part[tri]]:
            continue
        x, y = nav.xy(c)
        for dx, dy in ((1, 0), (0, 1), (0.7071, 0.7071), (0.7071, -0.7071)):
            tot, who, nn = 0.0, [], []
            for s in (1, -1):
                h = w.bvh.ray_cast(Vector((x, y, z + 0.3)), Vector((dx * s, dy * s, 0)), 0.5)
                if h[0] is None or abs(h[1][2]) > 0.5:
                    tot = 9.0
                    break
                tot += h[3]
                who.append(w.who(h[2]))
                nn.append(h[1])
            if tot < 0.5 and nn[0].dot(nn[1]) < -0.5:          # faces that look at each other, not the two sides of a corner
                bad[tuple(sorted(who))].append((tot, x, y, z))
    say("   %d kinds of place" % len(bad))
    for k, v in sorted(bad.items(), key=lambda q: -len(q[1]))[:20]:
        m = min(v)
        say("     %3d x down to %.2f m between %s and %s at (%.1f, %.1f, %.1f)" % (len(v), m[0], k[0], k[1], m[1], m[2], m[3]))
    result["pinch"] = {"places": len(bad)}


def check_areas(w, nav, live):
    say("7c. AREAS: every bit of ground that can be rolled to lies in a named area")
    areas = {z["name"]: [(a[0], -a[1]) for a in z["area"]] for z in w.meta["zones"] if len(z["area"]) > 2}
    rooms = [(v["name"], (v["box"][0][0], -v["box"][1][2], v["box"][0][1], v["box"][1][0], -v["box"][0][2], v["box"][1][1])) for v in w.meta.get("volumes", [])]
    nodes = sorted(live)
    pts = [nav.xy(c) + (nav.z[c][k][0],) for c, k in nodes]
    out = export.outside(areas, rooms, pts)
    say("   %d of %d places outside: %.1f m2" % (len(out), len(pts), len(out) * CELL * CELL))
    lump = collections.defaultdict(list)
    for i in out:
        lump[(math.floor(pts[i][0] / 5.0), math.floor(pts[i][1] / 5.0))].append(pts[i])
    for k, v in sorted(lump.items(), key=lambda q: -len(q[1]))[:20]:
        v = np.array(v)
        say("     %6.2f m2 at x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f" % (len(v) * CELL * CELL, v[:, 0].min(), v[:, 0].max(), v[:, 1].min(), v[:, 1].max(), v[:, 2].min(), v[:, 2].max()))
    result["areas"] = {"outside_m2": round(len(out) * CELL * CELL, 2)}


def check_water(w, nav, live, want=0.40):
    say("7d. WATER: what stands between the ground and it, and whether anybody can stand in it")
    res = {}
    for wt in w.meta["water"]:
        poly = [(a[0], -a[1]) for a in wt["area"]]
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        wet, least, n = 0, 9.0, 0
        at = None
        for c, k in live:
            x, y = nav.xy(c)
            if not (min(xs) - 1.3 < x < max(xs) + 1.3 and min(ys) - 1.3 < y < max(ys) + 1.3):
                continue
            z, tri = nav.z[c][k]
            if geo.inside(poly, (x, y)):
                wet += 1
                continue
            # straight to the nearest bank
            best = None
            for a, b in zip(poly, poly[1:] + poly[:1]):
                a, b, p = np.array(a), np.array(b), np.array((x, y))
                f = min(1.0, max(0.0, float((p - a) @ (b - a) / ((b - a) @ (b - a)))))
                q = a + (b - a) * f
                d = float(np.linalg.norm(q - p))
                if best is None or d < best[0]:
                    best = (d, q)
            d, q = best
            if d > 1.25 or d < 0.65 or w.n[tri][2] < 0.95:     # from the floor in front of it, not from the top of what stands there
                continue
            n += 1
            top = max((g[0] for g in (w.down(x + (q[0] - x) * f, y + (q[1] - y) * f, z + 2.5, 6.0) for f in np.linspace(0.0, 1.0, 31)) if g[0] is not None), default=-9.0)
            if top - z < least:
                least, at = top - z, (round(x, 1), round(y, 1), round(z, 2))
        say("   %s (level %.2f): %d places to stand along it, at least %.2f m of wall between (%.2f wanted), least at %s; %d places in it" % (wt["name"], wt["level"], n, least, want, at, wet))
        res[wt["name"]] = {"wall_m": round(float(least), 3), "in_it": wet}
    result["water"] = res


def check_slopes(w, steep=(6.0, 60.0), least=0.5):
    say("7e. SLOPES: ridden ground that lies between %.0f and %.0f degrees belongs to an obstacle with a number and a name (pitched caps excepted: nobody rides those)" % steep)
    lo, hi = math.cos(math.radians(steep[1])), math.cos(math.radians(steep[0]))
    caps = ("coping", "cap", "splay", "pier")                      # what is pitched so that it is not ridden
    sel = w.ride[w.part] & (w.groups[w.part] == 0) & (w.n[:, 2] > lo) & (w.n[:, 2] < hi)
    c = w.v[w.t].mean(1)
    sel &= (c[:, 0] > -51.5) & (c[:, 0] < 67.0) & (c[:, 1] > -37.0) & (c[:, 1] < 55.0) & (c[:, 2] > -2.0)
    tot, rows = 0.0, {}
    for i in np.flatnonzero(sel):
        nm = "%s/%s" % (w.zones[w.part[i]], w.names[w.part[i]])
        if any(nm.endswith(k) for k in caps):
            continue
        rows.setdefault(nm, []).append(i)
        tot += w.area[i]
    bad = {}
    for nm, v in sorted(rows.items(), key=lambda q: -w.area[q[1]].sum()):
        m2 = float(w.area[v].sum())
        p = w.v[w.t[v]].reshape(-1, 3)
        say("     %-34s %7.2f m2 at x %.1f..%.1f y %.1f..%.1f z %.2f..%.2f" % (nm, m2, p[:, 0].min(), p[:, 0].max(), p[:, 1].min(), p[:, 1].max(), p[:, 2].min(), p[:, 2].max()))
        if m2 > least:
            bad[nm] = round(m2, 2)
    say("   %.1f m2 of slopes without a name; pieces of more than %.1f m2: %d" % (tot, least, len(bad)))
    result["slopes"] = {"nameless_m2": round(tot, 2), "pieces": bad}


# ---- 8. run-outs --------------------------------------------------------------------------------------

def check_runout(w):
    say("8. RUN-OUT: clear rolling distance past both ends of every ledge, hubba and rail over 2 m (7 m wanted; not copings, nosings of steps)")
    short = []
    kind = {int(k): g["kind"] for k, g in w.meta["groups"].items()}
    for e in w.edges:
        if e["closed"] or geo.polylen(e["pts"]) < 2.0 or e["kind"] in ("coping",) or kind.get(e["group"]) == "stairs":
            continue
        for end in (0, 1):
            p = e["pts"][-1 if end else 0].copy()
            q = e["pts"][-2 if end else 1]
            d = p - q
            d[2] = 0
            if np.linalg.norm(d) < 1e-6:
                continue
            d /= np.linalg.norm(d)
            o = e["out"]
            best = 0.0
            why = ""
            for side in (0.12, -0.12, 0.35):          # rolling off either side or straight on
                z = p[2]
                s = 0.0
                w1 = "end"
                while s < 7.0:
                    s2 = s + 0.2
                    r = p + d * s2 + o * side
                    g = w.down(r[0], r[1], z + 0.7, 8.0)
                    if g[0] is None:
                        w1 = "no ground"
                        break
                    if g[0] > z + 0.30 and w.n[g[1]][2] < 0.95 and g[0] > z + 0.45:
                        w1 = w.who(g[1])
                        break
                    if g[0] > z + 0.30 and s > 0.3 and not w.ride[w.part[g[1]]]:
                        w1 = w.who(g[1])
                        break
                    prev = p + d * s + o * side
                    h = w.ray((prev[0], prev[1], max(z, g[0]) + 0.5), (d[0], d[1], 0), 0.25)
                    if h[0] is not None:
                        w1 = w.who(h[2])
                        break
                    z = g[0]
                    s = s2
                if s > best:
                    best, why = s, w1
                elif best == 0.0:
                    why = w1
            if best < 6.9:
                short.append((best, e["name"], e["zone"], geo.polylen(e["pts"]), p.round(1).tolist(), why))
    short.sort()
    say("   ends with less than 7 m: %d (%d of them less than 6 m, %d less than 4.5 m)" % (len(short), sum(q[0] < 5.9 for q in short), sum(q[0] < 4.5 for q in short)))
    agg = collections.defaultdict(list)
    for q in short:
        agg[(q[2], q[1])].append(q)
    for k, v in sorted(agg.items(), key=lambda q: q[1][0][0])[:70]:
        say("     %-12s %-24s %s" % (k[0], k[1], "; ".join("%.1f m at %s (%s)" % (q[0], q[4], q[5]) for q in v[:3])))
    result["runout"] = {"ends_under_7m": len(short), "list": [[round(float(q[0]), 1), q[2], q[1], q[4], q[5]] for q in short]}


# ---- 9. ends of edges --------------------------------------------------------------------------------------

def check_ends(w, want=1.5, near=0.06, turn=38.0):
    """Measured with rays, on its own: edgefind.py does it with boxes."""
    say("9. ENDS OF EDGES: 1.5 m of room straight on at board and body height, or another edge that carries on (within 6 cm and 38 degrees)")
    ends = []                                              # edge, point, direction in which it leaves
    for i, e in enumerate(w.edges):
        if not e["closed"]:
            P = e["pts"]
            ends += [(i, P[0], geo.unit(P[0] - P[1])), (i, P[-1], geo.unit(P[-1] - P[-2]))]
    A = np.array([q[1] for q in ends])
    D = np.array([q[2] for q in ends])
    c = math.cos(math.radians(turn))
    free, almost = [], []
    for k, (i, p, d) in enumerate(ends):
        dist = np.linalg.norm(A - p, axis=1)
        other = np.array([q[0] != i for q in ends])
        on = other & (-(D @ d) > c)
        if (on & (dist < near)).any():
            continue
        free.append((i, p, d))
        ahead = (A - p) @ d
        m = on & (dist < 0.6) & (ahead > -0.02)
        if m.any():
            j = int(np.flatnonzero(m)[np.argmin(dist[m])])
            almost.append((float(dist[j]), w.edges[i]["name"], w.edges[ends[j][0]]["name"], p.round(2).tolist()))
    bad, worst = collections.defaultdict(list), 9.0
    for i, p, d in free:
        r = room(w, p, d, want)
        if r:
            worst = min(worst, r[0])
            bad[(w.edges[i]["zone"], w.edges[i]["name"])].append((round(r[0], 2), r[1], p.round(1).tolist()))
    n = sum(len(v) for v in bad.values())
    say("   %d ends: %d at an edge that carries on, %d free; with less than %.1f m of room: %d" % (len(ends), len(ends) - len(free), len(free), want, n))
    for (zn, nm), v in sorted(bad.items(), key=lambda q: -len(q[1])):
        say("     %-11s %-24s %3d  %s" % (zn, nm, len(v), "; ".join("%.2f m to %s at %s" % q for q in sorted(v)[:3])))
    say("   ends that stop short of one that would carry on (6-60 cm): %d" % len(almost))
    for q in sorted(almost):
        say("     %.2f m  %s -> %s at %s" % q)
    hid = collections.defaultdict(list)
    for i, p, d in free:
        if goes_on(w, p, d):
            hid[(w.edges[i]["zone"], w.edges[i]["name"])].append(p.round(1).tolist())
    nh = sum(len(v) for v in hid.values())
    say("   ends that do not show (the crease goes straight on): %d" % nh)
    for (zn, nm), v in sorted(hid.items(), key=lambda q: -len(q[1])):
        say("     %-11s %-24s %3d  %s" % (zn, nm, len(v), v[:4]))
    result["ends"] = {"ends": len(ends), "free": len(free), "under_1.5m": n, "almost_joined": len(almost), "hidden": nh}


def room(w, p, d, want):
    """(metres, what) to the first upright thing straight on from an end, or None. The way falls like a board at 5 m/s and follows the ground."""
    H = geo.unit(np.array([d[0], d[1], 0.0]))
    S = np.array([H[1], -H[0], 0.0])
    k = d[2] / max(math.hypot(d[0], d[1]), 1e-6)
    z, s, st = float(p[2]), 0.0, 0.25
    while s < want - 1e-9:
        L = min(st, want - s)
        for lat in (-0.18, -0.09, 0.0, 0.09, 0.18):
            for h in np.arange(0.06, 1.45, 0.1):
                if z < p[2] - 0.1 and h < 0.2:             # on the floor: a low step is rolled up
                    continue
                o = p + H * s + S * lat
                o[2] = z + h
                r = w.ray(o, H, L)
                if r[0] is not None and abs(w.n[r[2]][2]) < 0.5 and float(w.n[r[2]] @ H) < -0.3:
                    return s + r[3], w.who(r[2])
        s += L
        q = p + H * s
        z1 = p[2] + k * s - 4.905 * (s / 5.0) ** 2
        for lat in (-0.06, 0.0, 0.06):
            g = w.down(q[0] + S[0] * lat, q[1] + S[1] * lat, z + 0.3, 6.0)
            if g[0] is not None and w.n[g[1]][2] > 0.5:
                z1 = max(z1, g[0])
        z = z1
    return None


def goes_on(w, p, d):
    """Is the corner that can be ground still there a hand's breadth past the end of the edge?"""
    S = geo.unit(np.array([d[1], -d[0], 0.0]))
    for f in (0.08, 0.16):
        q = p + d * f
        hit = []
        for lat in (-0.03, 0.03):
            g = w.down(q[0] + S[0] * lat, q[1] + S[1] * lat, q[2] + 0.05, 0.12)
            hit.append(g[0] is not None and abs(g[0] - q[2]) < 0.03 and w.n[g[1]][2] > 0.7)
        g = w.down(q[0], q[1], q[2] + 0.05, 0.06)
        rail = g[0] is not None and not hit[0] and not hit[1]
        if not (hit[0] != hit[1] or rail):
            return False
    return True


# ---- 10. list ---------------------------------------------------------------------------------------------

def list_edges(w):
    say("10. EDGES BY OBSTACLE: length and height over the lower ground beside them")
    agg = collections.OrderedDict()
    for e in sorted(w.edges, key=lambda e: (e["zone"], e["name"])):
        hs = []
        for p in samples(e["pts"], 0.5):
            lo = []
            o = e["out"]
            dirs = [o] if np.linalg.norm(o) > 0.5 else [np.array([1, 0, 0]), np.array([-1, 0, 0]), np.array([0, 1, 0]), np.array([0, -1, 0])]
            for q in dirs:
                r = p + q * 0.2
                g = w.down(r[0], r[1], p[2] + 0.03, 12.0)
                if g[0] is not None:
                    lo.append(p[2] - g[0])
            if lo:
                hs.append(max(lo))
        k = (e["zone"], e["name"])
        agg.setdefault(k, []).append((geo.polylen(e["pts"]), min(hs) if hs else 0, max(hs) if hs else 0, e["kind"], e["surf"]))
    table = []
    for (zn, nm), v in agg.items():
        L = sum(q[0] for q in v)
        lo, hi = min(q[1] for q in v), max(q[2] for q in v)
        kinds = "/".join(sorted({q[3] for q in v}))
        say("   %-11s %-24s %2d edges %7.1f m  height %.2f-%.2f m  %s %s" % (zn, nm, len(v), L, lo, hi, kinds, "/".join(sorted({q[4] for q in v}))))
        table.append([zn, nm, len(v), round(L, 2), round(lo, 3), round(hi, 3), kinds])
    result["edge_table"] = table


def main():
    only = ARGS[ARGS.index("--only") + 1].split(",") if "--only" in ARGS else []
    t = time.time()
    w = World()
    say("LEVEL CHECK  collision %d triangles, visual %d triangles, %d parts, %d edges, %d obstacles" % (len(w.t), len(w.d["vis"]), len(w.names), len(w.edges), len(w.meta["groups"])))
    run = [("edges", check_edges), ("clearance", check_clearance), ("ground", check_ground), ("cracks", check_cracks), ("steps", check_steps), ("smooth", check_smooth), ("visual", check_visual), ("fights", check_fights), ("backs", check_backs), ("holes", check_holes), ("leaks", check_leaks),
           ("reach", check_reach), ("slopes", check_slopes), ("runout", check_runout), ("ends", check_ends), ("list", list_edges)]
    for k, f in run:
        if only and k not in only:
            continue
        t0 = time.time()
        f(w)
        say("   [%s %.0f s]" % (k, time.time() - t0))
        say()
    say("done in %.0f s" % (time.time() - t))
    tag = "" if not only else "_" + "_".join(only)
    open(os.path.join(WORK, "check%s.txt" % tag), "w").write("\n".join(lines) + "\n")
    json.dump(result, open(os.path.join(WORK, "check%s.json" % tag), "w"), indent=1)


main()
