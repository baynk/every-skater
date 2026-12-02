"""The geometry kit: every piece makes a visual mesh, a collision mesh and (where explicit) grind edges.

A World holds Zones; a Zone holds parts. Pieces made inside `with zone.spot("Name"):` belong to that
obstacle: their collision can be named by a test and their edges share its group number.
Collision has no bevels; the visual of a straight piece has small ones (within 2 cm of collision).
Curved pieces use the same fine mesh for both.
"""
import contextlib
import math

import numpy as np

import geo
import mesh
from geo import left, unit

# material slot -> (surface for wheels and sound, greybox colour, roughness, metallic)
MATS = {
    "brick_paving": ("brick", (0.34, 0.17, 0.13), 0.85, 0.0),
    "brick_bank": ("brick", (0.36, 0.19, 0.15), 0.85, 0.0),
    "brick_wall": ("brick", (0.38, 0.20, 0.15), 0.9, 0.0),
    "brick_infill": ("brick", (0.36, 0.08, 0.06), 0.9, 0.0),
    "brick_sett": ("brick", (0.30, 0.22, 0.19), 0.85, 0.0),
    "granite": ("granite", (0.40, 0.40, 0.40), 0.7, 0.0),
    "granite_nosing": ("granite", (0.33, 0.33, 0.34), 0.65, 0.0),
    "granite_ashlar": ("granite", (0.45, 0.43, 0.39), 0.85, 0.0),
    "granite_rust": ("granite", (0.43, 0.41, 0.37), 0.9, 0.0),
    "conc_smooth": ("smooth", (0.50, 0.50, 0.49), 0.55, 0.0),
    "conc_slab": ("smooth", (0.46, 0.45, 0.43), 0.65, 0.0),
    "conc_worn": ("concrete", (0.42, 0.41, 0.38), 0.8, 0.0),
    "conc_pale": ("concrete", (0.58, 0.56, 0.52), 0.8, 0.0),
    "conc_board": ("concrete", (0.38, 0.36, 0.33), 0.85, 0.0),
    "conc_wall": ("concrete", (0.44, 0.43, 0.40), 0.85, 0.0),
    "plinth_white": ("concrete", (0.74, 0.73, 0.70), 0.8, 0.0),
    "steel_brown": ("steel", (0.31, 0.22, 0.17), 0.6, 0.2),
    "steel_dark": ("steel", (0.10, 0.10, 0.11), 0.45, 0.6),
    "steel_rivet": ("steel", (0.23, 0.21, 0.20), 0.5, 0.5),
    "steel_coping": ("steel", (0.30, 0.28, 0.26), 0.35, 0.8),
    "steel_nosing": ("steel", (0.13, 0.12, 0.12), 0.4, 0.7),
    "iron": ("steel", (0.07, 0.07, 0.07), 0.6, 0.4),
    "tile_floor": ("tile", (0.48, 0.45, 0.39), 0.4, 0.0),
    "tile_cream": ("tile", (0.66, 0.61, 0.50), 0.35, 0.0),
    "tile_green": ("tile", (0.14, 0.27, 0.20), 0.35, 0.0),
    "mosaic": ("tile", (0.30, 0.36, 0.48), 0.4, 0.0),
    "marble": ("granite", (0.66, 0.64, 0.60), 0.35, 0.0),
    "plaster": ("concrete", (0.60, 0.57, 0.49), 0.9, 0.0),
    "timber": ("wood", (0.30, 0.20, 0.12), 0.8, 0.0),
    "leaves": ("leaves", (0.40, 0.24, 0.09), 0.95, 0.0),
    "gravel": ("gravel", (0.44, 0.41, 0.36), 0.95, 0.0),
    "grass": ("grass", (0.22, 0.27, 0.12), 0.95, 0.0),
    "stone_wall": ("rough", (0.36, 0.34, 0.31), 0.95, 0.0),
    "slate": ("rough", (0.20, 0.21, 0.24), 0.7, 0.0),
    "glass": ("smooth", (0.20, 0.25, 0.27), 0.15, 0.0),
    "ivy": ("leaves", (0.13, 0.20, 0.08), 0.95, 0.0),
    "bark": ("wood", (0.17, 0.13, 0.10), 0.95, 0.0),
    "machine_green": ("steel", (0.13, 0.22, 0.18), 0.5, 0.3),
    "copper": ("steel", (0.45, 0.25, 0.15), 0.45, 0.7),
    "river_bed": ("rough", (0.16, 0.16, 0.13), 0.95, 0.0),
    "water": ("smooth", (0.10, 0.14, 0.14), 0.08, 0.0),
    "lamp_glass": ("smooth", (0.80, 0.78, 0.70), 0.2, 0.0),
    "prop": ("wood", (0.42, 0.33, 0.20), 0.8, 0.0),              # what stands about (props.py): the art leaves these faces out and puts a model there
}


ANGLE = 0.07             # height of the steel angle in the edge of a pad
COPING_IN = 0.003        # its grind line lies this much on the deck's side of the lip: straight on past its end nobody rolls exactly along the joint of deck and wall
COPING_ANG = 36.0       # a lip has a coping down to this steepness; on a sharper crest than that the board cannot roll on past its end


def surf_of(mat):
    return MATS[mat][0]


class Edge:
    """One grind line. out is horizontal, pointing away from the solid; zero for free rails."""

    def __init__(self, pts, kind, surf, out=(0, 0, 0), up=(0, 0, 1), width=0.0, closed=False, group=0, name="", outs=None, zone=""):
        self.pts = np.asarray(pts, float)
        self.kind, self.surf, self.width, self.closed = kind, surf, width, closed
        self.out = np.asarray(out, float)
        self.up = np.asarray(up, float)
        self.group, self.name, self.zone = group, name, zone
        self.outs = None if outs is None else np.asarray(outs, float)

    def length(self):
        return geo.polylen(self.pts)


class World:
    def __init__(self, ids=None):
        """ids: {"zone/name": number} of every obstacle there ever was; numbers stay with their names from build to build."""
        self.ids = dict(ids or {})
        self.zones = {}
        self.groups = []
        self.meta = {"spawns": [], "water": [], "lines": {}, "zones": [], "gaps": []}

    def zone(self, name, display=None):
        if name not in self.zones:
            self.zones[name] = Zone(self, name, display or name)
        return self.zones[name]

    def group(self, name, zone, kind="ledge"):
        """Number of an obstacle (0 is plain ground, walls and scenery)."""
        for g in self.groups:
            if g["name"] == name and g["zone"] == zone:
                return g["id"]
        n = self.ids.setdefault(zone + "/" + name, max(self.ids.values(), default=0) + 1)
        g = {"id": n, "name": name, "zone": zone, "kind": kind}
        self.groups.append(g)
        return g["id"]

    def gap(self, name, a, b, group=None, over=None, steep=False):
        """A jump with a name. a (where it begins) and b (where it ends): an obstacle's number, a plan-space box
        ((x0, y0, z0), (x1, y1, z1)), or a list of both, of which either will do. group: the obstacle it stands for (stairs).
        over: an obstacle he must have had under him. steep: only from a slope (a hip is no hip from the floor)."""
        self.meta["gaps"].append({"name": name, "from": a, "to": b, "group": group, "over": over, "steep": steep})


class Loft:
    """Result of a sweep: P[profile][path] points and its border lines."""

    def __init__(self, P):
        self.P = P

    @property
    def foot(self):
        return self.P[0]

    @property
    def lip(self):
        return self.P[-1]

    @property
    def start(self):
        return self.P[:, 0]

    @property
    def end(self):
        return self.P[:, -1]


class Zone:
    def __init__(self, world, name, display):
        self.world, self.name, self.display = world, name, display
        self.vis, self.col, self.edges = [], [], []
        self._spots = []
        self.late = False

    @contextlib.contextmanager
    def after_all(self):
        """What is solid of what is made inside comes after everything else in the collision, in bodies of its own: the bodies there were stay the same, in the same order
        (the engine answers a ray that meets two of them at once by their order, and the runs that are kept stand on that)."""
        self.late = True
        try:
            yield
        finally:
            self.late = False

    # ---- bookkeeping ---------------------------------------------------------------------

    @contextlib.contextmanager
    def spot(self, name, kind="ledge"):
        """Everything made inside belongs to this obstacle: one group number for its surfaces and its edges."""
        self._spots.append((self.world.group(name, self.name, kind), name))
        try:
            yield self._spots[-1][0]
        finally:
            self._spots.pop()

    @contextlib.contextmanager
    def named(self, name):
        """A name for tests and reports without being an obstacle (group 0)."""
        self._spots.append((0, name))
        try:
            yield
        finally:
            self._spots.pop()

    def cur(self):
        return self._spots[-1] if self._spots else (0, self.display)

    def add_vis(self, v, t, uv, mat, crease=35.0, tm=None, n=None):
        """uv per corner (m,3,2). mat a name, or a list of names with tm the index per triangle."""
        t = np.asarray(t, int).reshape(-1, 3)
        if not len(t):
            return
        mats = [mat] if isinstance(mat, str) else list(mat)
        for m in mats:
            MATS[m]
        self.vis.append({"v": np.asarray(v, float), "t": t, "uv": np.asarray(uv, float).reshape(-1, 3, 2), "mats": mats,
                         "tm": np.zeros(len(t), int) if tm is None else np.asarray(tm, int), "crease": crease, "group": self.cur()[0], "n": n})

    def add_col(self, v, t, surf, name=None, ts=None, ride=False, noedge=False, hidden=False):
        t = np.asarray(t, int).reshape(-1, 3)
        if not len(t):
            return
        surfs = [surf] if isinstance(surf, str) else list(surf)
        g, gn = self.cur()
        self.col.append({"v": np.asarray(v, float), "t": t, "surfs": surfs, "ts": np.zeros(len(t), int) if ts is None else np.asarray(ts, int),
                         "name": name or gn, "group": g, "ride": ride, "noedge": noedge, "hidden": hidden, "late": self.late})

    def col_soup(self):
        vs, ts, ss, b = [], [], [], 0
        for p in self.col:
            vs.append(p["v"])
            ts.append(p["t"] + b)
            ss += [p["surfs"][i] for i in p["ts"]]
            b += len(p["v"])
        return np.vstack(vs), np.vstack(ts), ss

    def vis_soup(self):
        vs, ts, b = [], [], 0
        for p in self.vis:
            vs.append(p["v"])
            ts.append(p["t"] + b)
            b += len(p["v"])
        return np.vstack(vs), np.vstack(ts)

    def edge(self, pts, kind="ledge", surf="granite", out=(0, 0, 0), closed=False, width=0.0, up=(0, 0, 1), outs=None, name=None):
        g, gn = self.cur()
        self.edges.append(Edge(pts, kind, surf, out, up, width, closed, g, name or gn, outs, self.name))

    def curve_edge(self, pts, side, kind="ledge", surf="granite", closed=False, name=None):
        """Curved ledge or coping. side +1: the open side is to the right of the direction of the points."""
        pts = np.asarray(pts, float)
        n = len(pts)
        t = np.zeros_like(pts)
        for i in range(n):
            if closed:
                a, b = pts[(i - 1) % n], pts[(i + 1) % n]
            else:
                a, b = pts[max(i - 1, 0)], pts[min(i + 1, n - 1)]
            t[i] = unit(b - a)
        outs = np.stack([t[:, 1], -t[:, 0], np.zeros(n)], 1) * side
        outs /= np.maximum(np.linalg.norm(outs, axis=1), 1e-9)[:, None]
        mean = outs.mean(0)
        if closed or np.linalg.norm(mean) < 0.35:
            mean = np.zeros(3)
        else:
            mean = unit(mean)
        if closed:
            pts = np.vstack([pts, pts[:1]])
            outs = np.vstack([outs, outs[:1]])
        self.edge(pts, kind, surf, mean, closed, outs=outs, name=name)

    def steel_edge(self, pts, side=1, w=0.07, h=0.06, proud=0.005, up=0.006, name=None):
        """A steel angle let into the top corner of something solid: the grind line is the corner itself, the angle is only drawn (that much proud
        of the stone, so that the two do not flicker). pts: along the corner. side +1: the solid is to the left of them."""
        pts = np.asarray(pts, float)
        prof = [(-proud, -h), (w, -h), (w, up), (-proud, up)]
        self.extr([tuple(p) for p in pts], prof if side > 0 else [(-d, q) for d, q in prof][::-1], "steel_nosing", col=False, name=name)
        self.curve_edge(pts, side, "ledge", "steel", name=name)

    # ---- flat ground ---------------------------------------------------------------------

    def sheet(self, z, down=False, name=None):
        return Sheet(self, z, down, name)

    # ---- solids --------------------------------------------------------------------------

    def prism(self, poly, z0, z1, mat, top_mat=None, bevel=0.010, corner_r=0.012, bottom=False, top=True, surf=None, top_surf=None,
              name=None, noedge=False, vis=True, col=True, crease=40.0, uv_rot=0.0):
        """Upright solid on a plan polygon. z1 may be a function of (x, y) (a sloping top)."""
        poly = geo.ccw(poly)
        top_mat = top_mat or mat
        f0 = z0 if callable(z0) else (lambda x, y, _z=z0: _z)
        f1 = z1 if callable(z1) else (lambda x, y, _z=z1: _z)
        n = len(poly)

        def ring(p, f, d=0.0):
            return np.array([(q[0], q[1], f(q[0], q[1]) + d) for q in p])

        if col:
            a, b = ring(poly, f0), ring(poly, f1)
            v = np.vstack([a, b])
            t = []
            for i in range(n):
                j = (i + 1) % n
                t += [(i, j, n + j), (i, n + j, n + i)]
            ts = [0] * len(t)
            if top or bottom:
                _, tt = geo.tri_poly(poly)
                V, tt = geo.tri_poly(poly)
                if len(V) != n:
                    raise ValueError("prism polygon has doubled points")
                o = _match(V, poly)
                tt = o[tt]
                if top:
                    t += (tt + n).tolist()
                    ts += [1] * len(tt)
                if bottom:
                    t += tt[:, ::-1].tolist()
                    ts += [0] * len(tt)
            self.add_col(v, t, [surf or surf_of(mat), top_surf or surf or surf_of(top_mat)], name, ts, noedge=noedge)
        if vis:
            wmin = min(np.linalg.norm(poly[i] - poly[(i + 1) % n]) for i in range(n))
            cr = min(corner_r, wmin * 0.2)
            b = min(bevel, wmin * 0.2)
            if cr > 1e-4:
                b = min(b, cr * 0.9)
            o = geo.round_poly(poly, cr, 45) if cr > 1e-4 else poly
            rings = [ring(o, f0)]
            if b > 1e-4:
                c45 = math.cos(math.pi / 4)
                rings += [ring(o, f1, -b), ring(geo.inset(o, b * (1 - c45)), f1, -b * (1 - c45)), ring(geo.inset(o, b), f1)]
            else:
                rings += [ring(o, f1)]
            m = len(o)
            per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([o, o[:1]]), axis=0), axis=1))])
            v, t, uv, tm = [], [], [], []
            for r in rings:
                v += list(r)
            for k in range(len(rings) - 1):
                for i in range(m):
                    j = (i + 1) % m
                    q = [k * m + i, k * m + j, (k + 1) * m + j, (k + 1) * m + i]
                    zz = [v[x][2] for x in q]
                    uu = [per[i], per[i + 1], per[i + 1], per[i]]
                    c = list(zip(uu, zz))
                    t += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
                    uv += [(c[0], c[1], c[2]), (c[0], c[2], c[3])]
                    tm += [0 if k == 0 else 1] * 2
            if top:
                tp = rings[-1]
                V, tt = geo.tri_poly(tp[:, :2])
                oi = _match(V, tp[:, :2])
                base = (len(rings) - 1) * m
                ca, sa = math.cos(math.radians(uv_rot)), math.sin(math.radians(uv_rot))
                for q in oi[tt]:
                    t.append(tuple(base + q))
                    uv.append([(tp[x][0] * ca + tp[x][1] * sa, -tp[x][0] * sa + tp[x][1] * ca) for x in q])
                    tm.append(1)
            if bottom:
                V, tt = geo.tri_poly(o)
                oi = _match(V, o)
                for q in oi[tt][:, ::-1]:
                    t.append(tuple(q))
                    uv.append([(o[x][0], o[x][1]) for x in q])
                    tm.append(0)
            self.add_vis(v, t, uv, [mat, top_mat], crease, tm)
        return poly

    def box(self, x0, y0, x1, y1, z0, z1, mat, **kw):
        return self.prism(geo.rect(x0, y0, x1, y1), z0, z1, mat, **kw)

    def cyl(self, cx, cy, r, z0, z1, mat, n=24, **kw):
        kw.setdefault("corner_r", 0.0)
        kw.setdefault("noedge", True)
        return self.prism(geo.circle(cx, cy, r, n), z0, z1, mat, **kw)

    def extr(self, path3, prof, mat, prof_col=None, seg_mats=None, surf=None, caps=True, closed=False, step=6.0, crease=40.0,
             name=None, noedge=False, vis=True, col=True, max_seg=None, ride=False):
        """Closed profile [(d, h)] carried along a plan path (x, y, z[, r]); d is to the left, h up."""
        pts = [(p[0], p[1], p[3] if len(p) > 3 else 0.0) for p in path3]
        zz = np.array([p[2] for p in path3], float)
        path = geo.path(pts, closed, step, max_seg)
        z = _carry_z(path, np.array([q[:2] for q in pts]), zz, closed)
        if col:
            v, t, _, seg = _extrude(path, z, np.asarray(prof_col if prof_col is not None else prof, float), caps)
            self.add_col(v, t, surf or surf_of(mat), name, noedge=noedge, ride=ride)
        if vis:
            v, t, uv, seg = _extrude(path, z, np.asarray(prof, float), caps)
            mats = [mat]
            tm = np.zeros(len(t), int)
            if seg_mats:
                mats = sorted(set(seg_mats) | {mat})
                tm = np.array([mats.index(seg_mats[s]) if 0 <= s < len(seg_mats) else mats.index(mat) for s in seg])
            self.add_vis(v, t, uv, mats, crease, tm)
        return path

    def extrude_profile(self, prof, origin, dir2, width, mat, seg_mats=None, prof_col=None, surf=None, name=None, caps=True, noedge=False,
                        ride=False, vis=True, col=True, crease=30.0, w0=None, w1=None, cuts=()):
        """Closed outline [(s, h)] in the vertical plane of dir2, extended sideways by width (or w0..w1).

        The outline is seen with s forward and h up; sides are closed. Open outlines (first and last
        point joined) are closed by the straight line between them.
        """
        S = np.array(unit(dir2))
        W = left(S)
        w0 = -width / 2 if w0 is None else w0
        w1 = width / 2 if w1 is None else w1
        ws = [w0] + [c for c in cuts if w0 < c < w1] + [w1]
        o = np.asarray(origin, float)

        def make(pr):
            pr = geo.ccw(np.asarray(pr, float))
            n = len(pr)
            rows = []
            for w in ws:
                rows.append(np.stack([o[0] + S[0] * pr[:, 0] + W[0] * w, o[1] + S[1] * pr[:, 0] + W[1] * w, o[2] + pr[:, 1]], 1))
            v = np.vstack(rows)
            per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([pr, pr[:1]]), axis=0), axis=1))])
            t, uv, seg = [], [], []
            for r in range(len(ws) - 1):
                for i in range(n):
                    j = (i + 1) % n
                    a, b, c, d = r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i
                    t += [(a, d, c), (a, c, b)]
                    ua, ub = per[i], per[i + 1]
                    uv += [((ws[r], ua), (ws[r + 1], ua), (ws[r + 1], ub)), ((ws[r], ua), (ws[r + 1], ub), (ws[r], ub))]
                    seg += [i, i]
            if caps:
                V, tt = geo.tri_poly(pr)
                oi = _match(V, pr)
                last = (len(ws) - 1) * n
                for q in oi[tt]:
                    t.append((q[0], q[1], q[2]))
                    uv.append([(pr[x][0], pr[x][1]) for x in (q[0], q[1], q[2])])
                    seg.append(-1)
                    t.append((last + q[0], last + q[2], last + q[1]))
                    uv.append([(pr[x][0], pr[x][1]) for x in (q[0], q[2], q[1])])
                    seg.append(-1)
            t = np.array(t)
            if _volume(v, t) < 0:
                t = t[:, ::-1]
                uv = [u[::-1] for u in uv]
            return v, t, uv, seg, pr

        if col:
            v, t, _, _, _ = make(prof_col if prof_col is not None else prof)
            self.add_col(v, t, surf or surf_of(mat), name, noedge=noedge, ride=ride)
        if vis:
            flip = geo.area(np.asarray(prof, float)) < 0
            v, t, uv, seg, pr = make(prof)
            mats = [mat]
            tm = np.zeros(len(t), int)
            if seg_mats:
                sm = list(seg_mats)
                n = len(pr)
                sm = sm + [mat] * (n - len(sm))
                if flip:
                    sm = [sm[(n - 2 - i) % n] for i in range(n)]
                mats = sorted(set(sm) | {mat})
                tm = np.array([mats.index(sm[s]) if s >= 0 else mats.index(mat) for s in seg])
            self.add_vis(v, t, uv, mats, crease, tm)

    def stairs(self, top, dir2, width, n, rise, tread, mat, nose_mat=None, depth=0.35, top_tread=0.35, name=None, nose=0.012, surf=None):
        """n risers going down along dir2 from the top edge centre. Returns where the last riser stands."""
        col = [(-top_tread, 0.0), (0.0, 0.0)]
        vis = [(-top_tread, 0.0)]
        nm = nose_mat or mat
        strip = min(0.05, tread * 0.3)                   # how much of it lies on the tread
        for k in range(n):
            s, h = k * tread, -k * rise
            b = nose
            vis += [(s - strip, h), (s - b, h), (s - b * 0.293, h - b * 0.293), (s, h - b), (s, h - 0.045), (s - 0.012, h - 0.055)]
            vis.append((s - 0.012, h - rise))
            if k == n - 1:
                vis.append((s, h - rise))                 # closed up to the floor the stairs stand on
            col += [(s, h - rise)]
            if k < n - 1:
                col.append((s + tread, h - rise))
        foot = (n - 1) * tread
        bot = -n * rise - depth
        col += [(foot, bot), (-top_tread, bot)]
        vis += [(foot, bot), (-top_tread, bot)]
        # material list by walking the points again (simple and certain)
        sm = []
        for i in range(len(vis)):
            a, b = vis[i], vis[(i + 1) % len(vis)]
            mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            isn = False
            for k in range(n):
                s, h = k * tread, -k * rise
                if s - strip - 1e-6 <= mid[0] <= s + 1e-6 and h - 0.056 <= mid[1] <= h + 1e-6:
                    isn = True
            sm.append(nm if isn else mat)
        self.extrude_profile(vis, top, dir2, width, mat, seg_mats=sm, prof_col=col, name=name, surf=surf, crease=50.0, noedge=True)
        S = np.array(unit(dir2))
        W = left(S)
        o = np.array(top[:2], float)
        h = width / 2
        fp = np.array([o - S * top_tread - W * h, o - S * top_tread + W * h, o + S * foot + W * h, o + S * foot - W * h])
        return {"foot": foot, "footprint": geo.ccw(fp), "z": top[2] - n * rise}

    def wall(self, a, b, z0, z1, thick, mat, openings=(), reveal=None, back_mat=None, top_mat=None, name=None, noedge=False, vis=True, col=True,
             bottom=True, extra_lines=(), surf=None, crease=30.0, top_fn=None, bands=()):
        """Straight wall with openings. Its front face runs a -> b (facing right of travel), thickness to the left.

        top_fn may give a sloping or stepped top as a list of (s, z) points from s=0 to s=L instead of z1.
        bands: [(z, front material, back material or None)], each used below that height (lowest first).
        """
        a, b = np.array(a, float), np.array(b, float)
        L = float(np.linalg.norm(b - a))
        u = (b - a) / L
        nl = left(u)
        outline = [(0, z0), (L, z0)] + ([(L, z1), (0, z1)] if top_fn is None else [(s, z) for s, z in reversed(top_fn)])
        lines = list(extra_lines) + [[(0, b[0]), (L, b[0])] for b in bands]
        V, T, mem = geo.cdt([outline] + [np.asarray(o, float) for o in openings], lines)
        keep = np.array([0 in m and not any(k > 0 for k in m) for m in mem], bool)
        T = T[keep]
        used = np.unique(T)
        remap = -np.ones(len(V), int)
        remap[used] = np.arange(len(used))
        V, T = V[used], remap[T]
        n = len(V)
        fr = np.stack([a[0] + u[0] * V[:, 0], a[1] + u[1] * V[:, 0], V[:, 1]], 1)
        bk = fr + np.array([nl[0], nl[1], 0]) * thick
        v = np.vstack([fr, bk])
        reveal = reveal or mat
        back_mat = back_mat or mat
        top_mat = top_mat or mat
        mats = [mat, back_mat, reveal, top_mat]
        for bd in bands:
            mats += [bd[1], bd[2] or back_mat]

        def band(q, side):
            zc = (V[q[0]][1] + V[q[1]][1] + V[q[2]][1]) / 3
            for k, bd in enumerate(bands):
                if zc < bd[0]:
                    return 4 + 2 * k + side
            return side
        t, uv, tm = [], [], []
        uvf = lambda i: (V[i][0], V[i][1])
        # seen from the front (right of travel) a->b runs to the right, so (s, z) is already the right way round
        for q in T:
            t.append((q[0], q[1], q[2]))
            uv.append([uvf(x) for x in q])
            tm.append(band(q, 0))
            t.append((n + q[0], n + q[2], n + q[1]))
            uv.append([(-V[x][0], V[x][1]) for x in (q[0], q[2], q[1])])
            tm.append(band(q, 1))
        seen = {}
        for q in T:
            for i, j in ((q[0], q[1]), (q[1], q[2]), (q[2], q[0])):
                seen[(i, j)] = seen.get((i, j), 0) + 1
        for (i, j) in seen:
            if (j, i) in seen:
                continue
            p, q = V[i], V[j]
            on_bottom = abs(p[1] - z0) < 1e-6 and abs(q[1] - z0) < 1e-6
            on_end = (abs(p[0]) < 1e-6 and abs(q[0]) < 1e-6) or (abs(p[0] - L) < 1e-6 and abs(q[0] - L) < 1e-6)
            on_top = not on_bottom and not on_end and _on_top(p, q, z1 if top_fn is None else None, top_fn)
            if on_bottom and not bottom:
                continue
            k = 3 if on_top else (0 if on_end or on_bottom else 2)
            t += [(j, i, n + i), (j, n + i, n + j)]
            l = float(np.linalg.norm(q - p))
            base = p[1] if abs(p[1] - q[1]) > abs(p[0] - q[0]) else p[0]
            sg = 1.0 if (q[1] - p[1] if abs(p[1] - q[1]) > abs(p[0] - q[0]) else q[0] - p[0]) > 0 else -1.0
            ui, uj = base, base + sg * l
            uv += [((0, uj), (0, ui), (thick, ui)), ((0, uj), (thick, ui), (thick, uj))]
            tm += [k, k]
        if vis:
            self.add_vis(v, t, uv, mats, crease, tm)
        if col:
            self.add_col(v, t, [surf or surf_of(m) for m in mats], name, tm, noedge=noedge)
        return {"a": a, "u": u, "n": nl, "L": L}

    def wall_strip(self, pts, z0, z1, mat, out=None, name=None, noedge=False, vis=True, col=True, closed=False, surf=None, max_dz=None):
        """One-sided upright face along a plan polyline. z0, z1 numbers or functions of (x, y).

        Faces the right of travel, or the side `out` points to.
        """
        p = np.asarray(pts, float)[:, :2]
        if out is not None:
            d = p[1] - p[0]
            if d[1] * out[0] - d[0] * out[1] < 0:
                p = p[::-1]
        f0 = z0 if callable(z0) else (lambda x, y: z0)
        f1 = z1 if callable(z1) else (lambda x, y: z1)
        n = len(p)
        q = np.vstack([p, p[:1]]) if closed else p
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
        v, t, uv = [], [], []
        for i in range(len(q)):
            v += [(q[i][0], q[i][1], f0(*q[i])), (q[i][0], q[i][1], f1(*q[i]))]
        for i in range(len(q) - 1):
            a, b, c, d = 2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1
            ua, ub = s[i], s[i + 1]
            t += [(a, b, c), (a, c, d)]
            uv += [((ua, v[a][2]), (ub, v[b][2]), (ub, v[c][2])), ((ua, v[a][2]), (ub, v[c][2]), (ua, v[d][2]))]
        if vis:
            self.add_vis(v, t, uv, mat, 30.0)
        if col:
            self.add_col(v, t, surf or surf_of(mat), name, noedge=noedge)

    def panel(self, origin, U, V, outline, mat, holes=(), name=None, noedge=True, vis=True, col=True, surf=None, hidden=False):
        """One-sided flat face: outline [(u, v)] in the plane of U and V, facing U x V."""
        o, U, V = np.asarray(origin, float), np.asarray(U, float), np.asarray(V, float)
        P, T = geo.tri_poly(geo.ccw(outline), holes)
        v = o + P[:, :1] * U + P[:, 1:2] * V
        uv = P[T]
        if vis:
            self.add_vis(v, T, uv, mat, 0.0)
        if col:
            self.add_col(v, T, surf or surf_of(mat), name, noedge=noedge, hidden=hidden)

    def ring(self, poly, z0, h, w, mat, bevel=0.012, name=None, r=0.0, **kw):
        """Rim of width w and height h standing on z0, its outside on the plan polygon."""
        poly = geo.ccw(poly)
        b = bevel
        vis = [(0, -0.05), (w, -0.05), (w, h - b), (w - b * 0.293, h - b * 0.293), (w - b, h), (b, h), (b * 0.293, h - b * 0.293), (0, h - b)]
        self.extr([(q[0], q[1], z0, r) for q in poly], vis, mat, prof_col=[(0, -0.05), (w, -0.05), (w, h), (0, h)], closed=True, name=name, **kw)

    def saddleback(self, a, b, width, z0, ztop, mat, pitch=52.0, name=None):
        """Wall from a to b (plan, its middle line) with a pitched top: something that plainly cannot be ground. ztop is its ridge."""
        w = width / 2
        ze = ztop - w * math.tan(math.radians(pitch))
        e, f = 0.012, 0.006                                  # the drawn ridge is rounded
        vis = [(-w, z0), (w, z0), (w, ze), (e, ztop - f), (0.0, ztop - 0.002), (-e, ztop - f), (-w, ze)]
        self.extr([(a[0], a[1], 0.0), (b[0], b[1], 0.0)], vis, mat, prof_col=[(-w, z0), (w, z0), (w, ze), (0.0, ztop), (-w, ze)], name=name, noedge=True, crease=30.0)

    def planter(self, x0, y0, x1, y1, z0, h, mat, rim=0.36, soil="leaves", drop=0.04, name=None):
        """Granite planter: a rim to grind, earth inside a hand's breadth lower."""
        self.ring(geo.rect(x0, y0, x1, y1), z0, h, rim, mat, name=name)
        e = rim - 0.01
        sh = self.sheet(z0 + h - drop, name=name)
        sh.area(geo.rect(x0 + e, y0 + e, x1 - e, y1 - e), soil)
        sh.build(ride=False, noedge=True)

    def pad(self, poly, z0, h, edge_mat, top_mat, w=0.10, name=None):
        """Manual pad: a slab with its edges bound in another material. Steel is an angle let into the edge of a concrete slab: the sides
        are drawn as concrete up to it."""
        poly = geo.ccw(poly)
        a = ANGLE if surf_of(edge_mat) == "steel" and h > ANGLE + 0.04 else 0.0
        self.ring(poly, z0, h, w, edge_mat, bevel=0.006, name=name, vis=not a)
        if a:
            b, q, ring = 0.006, 0.004, [(p[0], p[1], z0, 0.0) for p in poly]
            self.extr(ring, [(q, -0.05), (w, -0.05), (w, h - a), (q, h - a)], top_mat, closed=True, name=name, col=False)
            self.extr(ring, [(0, h - a), (w, h - a), (w, h), (b, h), (b * 0.293, h - b * 0.293), (0, h - b)], edge_mat, closed=True, name=name, col=False)
        self.prism(geo.inset(poly, w), z0 - 0.05, z0 + h, top_mat, bevel=0.0, corner_r=0.0, name=name, noedge=True)

    def approach(self, a, b, z0, h, mat, deg=12.0, r=1.2, name=None):
        """A ramp as wide as the side a -> b of something h high that stands on the left of it: what lies on a way is rolled on to."""
        a, b = np.array(a, float), np.array(b, float)
        up = left(unit(b - a))
        k = geo.prof_bank(h, deg, r, r)
        o = (a + b) / 2 - up * k[-1, 0]
        self.extrude_profile([tuple(q) for q in k] + [(k[-1, 0], -0.05), (0.0, -0.05)], (o[0], o[1], z0), tuple(up), float(np.linalg.norm(b - a)), mat, name=name)

    def coping(self, lip, m, mat="steel_coping", r=0.03, proud=0.012, closed=False, surf="steel", kind="coping", name=None, parts=None):
        """Pipe along a lip (drawn only: it stands at most `proud` out of the collision) and its grind line.

        m: plan vectors from the transition towards the deck, one per point.
        """
        lip = np.asarray(lip, float)
        m = np.asarray(m, float)
        m = m / np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None]
        c = lip.copy()
        c[:, :2] += m * (r - proud)
        c[:, 2] += proud - r
        pts = [tuple(p) for p in c]
        self.tube(pts + ([pts[0]] if closed else []), r, mat, sides=10, col=False, caps=not closed)
        outs = np.column_stack([-m, np.zeros(len(m))])
        p, o = lip.copy(), outs
        p[:, :2] += m * COPING_IN
        if closed:
            p, o = np.vstack([p, p[:1]]), np.vstack([o, o[:1]])
        a = 0
        for end, nm, kd in (parts or [(len(p) - 1, None, None)]):
            end = min(end, len(p) - 1)
            if end <= a:
                continue
            q, oo = p[a:end + 1], o[a:end + 1]
            a = end
            whole = closed and parts is None
            mean = oo.mean(0)
            mean = unit(mean) if np.linalg.norm(mean) > 0.35 and not whole else np.zeros(3)
            straight = float((oo @ oo[0]).min()) > 0.999
            if nm is None:
                self.edge(q, kind, surf, mean, whole, outs=None if straight else oo, name=name)
            else:
                with self.spot(nm, kd):
                    self.edge(q, kind, surf, mean, whole, outs=None if straight else oo)

    def coping_run(self, lip, m, ang, seg_names, min_ang=COPING_ANG, **kw):
        """Coping wherever the wall is steeper than min_ang at its lip. seg_names: (name, kind) for each piece between two points."""
        n = len(lip)
        j = 0
        while j < n:
            if ang[j] <= min_ang:
                j += 1
                continue
            k = j
            while k + 1 < n and ang[k + 1] > min_ang:
                k += 1
            if k > j:
                parts = []
                for i in range(j, k):
                    nm = seg_names[i]
                    if parts and parts[-1][1] == nm[0]:
                        parts[-1] = (i + 1 - j, nm[0], nm[1])
                    else:
                        parts.append((i + 1 - j, nm[0], nm[1]))
                self.coping(lip[j:k + 1], m[j:k + 1], parts=parts, **kw)
            j = k + 1

    # ---- swept and turned surfaces ---------------------------------------------------------

    def loft(self, P, mat, hint="up", closed_v=False, closed_u=False, seg_mats=None, name=None, ride=True, vis=True, col=True, noedge=True, surf=None,
             crease=35.0, u_len=None, v_len=None, parts=None, jmats=None):
        """Grid of points P[i][j] (i across, j along). hint: 'up', a direction, or a function of centroids.

        parts: [(last j, name, kind)] cuts the collision into several obstacles along the path.
        jmats: [(last j, material)] changes the material along the path.
        """
        P = np.asarray(P, float)
        nu, nv = P.shape[:2]
        v = P.reshape(-1, 3)
        iu = np.arange(nu if closed_u else nu - 1)
        jv = np.arange(nv if closed_v else nv - 1)
        I, J = np.meshgrid(iu, jv, indexing="ij")
        I, J = I.ravel(), J.ravel()
        I2, J2 = (I + 1) % nu, (J + 1) % nv
        a, b, c, d = I * nv + J, I2 * nv + J, I2 * nv + J2, I * nv + J2
        # split along the shorter diagonal
        dac = np.linalg.norm(v[a] - v[c], axis=1)
        dbd = np.linalg.norm(v[b] - v[d], axis=1)
        s = dac <= dbd + 1e-9
        t1 = np.where(s[:, None], np.stack([a, b, c], 1), np.stack([a, b, d], 1))
        t2 = np.where(s[:, None], np.stack([a, c, d], 1), np.stack([b, c, d], 1))
        t = np.empty((2 * len(a), 3), int)
        t[0::2], t[1::2] = t1, t2
        seg = np.repeat(I, 2)
        jj = np.repeat(J, 2)
        # uv: along the path (v index) and across (u index) by arc length
        if u_len is None:
            du = np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1)
            u_len = np.concatenate([[0], np.cumsum(du)])
        if v_len is None:
            dv = np.linalg.norm(np.diff(P, axis=1), axis=2)
            k = int(np.argmax(dv.sum(1)))
            v_len = np.concatenate([[0], np.cumsum(dv[k])])
        ul = np.asarray(u_len, float)
        vl = np.asarray(v_len, float)
        ua = ul[I]
        ub = np.where(I2 > I, ul[I2], ul[I] + np.linalg.norm(v[a] - v[b], axis=1)) if closed_u else ul[I2]
        va = vl[J]
        vb = np.where(J2 > J, vl[J2], vl[J] + np.linalg.norm(P[-1][J] - P[-1][J2], axis=1)) if closed_v else vl[J2]
        A, B, C, D = np.stack([va, ua], 1), np.stack([va, ub], 1), np.stack([vb, ub], 1), np.stack([vb, ua], 1)
        uv = np.empty((2 * len(a), 3, 2))
        uv[0::2] = np.where(s[:, None, None], np.stack([A, B, C], 1), np.stack([A, B, D], 1))
        uv[1::2] = np.where(s[:, None, None], np.stack([A, C, D], 1), np.stack([B, C, D], 1))
        ok = mesh.tri_area(v, t) > 1e-9
        t, uv, seg, jj = t[ok], uv[ok], seg[ok], jj[ok]
        cr = mesh.tri_cross(v, t)
        if isinstance(hint, str):
            score = cr[:, 2].sum()
        elif callable(hint):
            score = (cr * hint(v[t].mean(1))).sum()
        else:
            score = (cr @ np.asarray(hint, float)).sum()
        if score < 0:
            t = t[:, ::-1]
            uv = uv[:, ::-1]
        mats, tm = [mat], np.zeros(len(t), int)
        if seg_mats is not None:
            names = [seg_mats[i] if i < len(seg_mats) else mat for i in range(nu)]
            mats = sorted(set(names))
            tm = np.array([mats.index(names[i]) for i in seg])
        elif jmats is not None:
            mats = sorted({m for _, m in jmats})
            ends = np.array([e for e, _ in jmats])
            pick = np.clip(np.searchsorted(ends, jj, side="right"), 0, len(ends) - 1)
            tm = np.array([mats.index(jmats[i][1]) for i in pick])
        if vis:
            self.add_vis(v, t, uv, mats, crease, tm)
        if col:
            for k, nm, kind in _sections(parts, jj):
                if nm is None:
                    self.add_col(v, t[k], [surf or surf_of(m) for m in mats], name, tm[k], ride=ride, noedge=noedge)
                else:
                    with self.spot(nm, kind):
                        self.add_col(v, t[k], [surf or surf_of(m) for m in mats], None, tm[k], ride=ride, noedge=noedge)
        return Loft(P)

    def zip_strip(self, A, B, mat, hint="up", v0=0.0, name=None, ride=True, noedge=True):
        """Ruled strip between two lines of points that start and end together, whatever their spacing."""
        A, B = np.asarray(A, float), np.asarray(B, float)
        la = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))])
        lb = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(B, axis=0), axis=1))])
        ua, ub = la / la[-1], lb / lb[-1]
        wd = float(np.linalg.norm(A[0] - B[0]) + np.linalg.norm(A[-1] - B[-1])) / 2
        v = np.vstack([A, B])
        na = len(A)
        t, uv = [], []
        i = j = 0
        ca = lambda k: (v0, la[k])
        cb = lambda k: (v0 + wd, lb[k])
        while i < na - 1 or j < len(B) - 1:
            if j == len(B) - 1 or (i < na - 1 and ua[i + 1] <= ub[j + 1]):
                t.append((i, i + 1, na + j))
                uv.append((ca(i), ca(i + 1), cb(j)))
                i += 1
            else:
                t.append((i, na + j + 1, na + j))
                uv.append((ca(i), cb(j + 1), cb(j)))
                j += 1
        t, uv = np.array(t), np.array(uv)
        cr = mesh.tri_cross(v, t)
        d = np.array((0.0, 0.0, 1.0)) if isinstance(hint, str) else np.asarray(hint, float)
        if float((cr @ d).sum()) < 0:
            t, uv = t[:, ::-1], uv[:, ::-1]
        self.add_vis(v, t, uv, mat, 35.0)
        self.add_col(v, t, surf_of(mat), name, ride=ride, noedge=noedge)

    def sweep(self, path, prof, mat, z0=0.0, lip=False, seg_mats=None, caps=(None, None), cap_mat=None, v0=0.0, **kw):
        """Ride profile (d, h) carried along a plan path whose left side is the rising side.

        lip=True: the path is the lip line, otherwise the foot line. prof may be (n,2) or (path,n,2).
        z0 is the height of the foot (number or one per path point). caps: how far behind the lip the
        end face is closed at (start, end), None = open.
        """
        prof = np.asarray(prof, float)
        n = len(path.pts)
        if prof.ndim == 2:
            prof = np.repeat(prof[None], n, 0)
        z = np.broadcast_to(np.asarray(z0, float), (n,))
        d = prof[:, :, 0]
        if lip:
            d = d - d[:, -1:]
        P = np.empty((prof.shape[1], n, 3))
        P[:, :, :2] = (path.pts[:, None, :] + path.m[:, None, :] * d[:, :, None]).transpose(1, 0, 2)
        P[:, :, 2] = (z[:, None] + prof[:, :, 1]).T
        longest = int(np.argmax(np.linalg.norm(np.diff(prof, axis=1), axis=2).sum(1)))
        g = self.loft(P, mat, "up", closed_v=path.closed, seg_mats=seg_mats, v_len=path.s + v0, u_len=_plen(prof[longest]), **kw)
        g.d = d
        for k, back in enumerate(caps):
            if back is None:
                continue
            j = 0 if k == 0 else n - 1
            self.sweep_cap(g, path, j, z[j], back, cap_mat or mat, start=(k == 0))
        return g

    def sweep_cap(self, g, path, j, zbase, back, mat, start, drop=0.06, name=None):
        """Upright face closing the end of a sweep: under the profile, down to just below the foot."""
        pr = g.P[:, j]
        dd = g.d[j] if hasattr(g, "d") else None
        o, m = path.pts[j], path.m[j]
        s = (pr[:, :2] - o) @ m / float(m @ m)
        poly = [(a, b) for a, b in zip(s, pr[:, 2])]
        poly += [(s[-1] + back, pr[-1][2])] if back > 1e-6 else []
        poly += [(s[-1] + back, zbase - drop), (s[0], zbase - drop)]
        poly = np.array(poly)
        V, T = geo.tri_poly(geo.ccw(poly))
        v = np.stack([o[0] + m[0] * V[:, 0], o[1] + m[1] * V[:, 0], V[:, 1]], 1)
        t = T
        # face away from the sweep
        k = 1 if start else len(path.pts) - 2
        inward = path.pts[k] - o
        nrm = mesh.tri_normals(v, t[:1])[0][:2]
        if float(nrm @ inward) > 0:
            t = t[:, ::-1]
        uv = [[(V[x][0], V[x][1]) for x in q] for q in t]
        self.add_vis(v, t, uv, mat, 0.0)
        self.add_col(v, t, surf_of(mat), name)

    def lathe(self, centre, prof, mat, toward_axis=True, n=None, a0=0.0, a1=360.0, seg_mats=None, **kw):
        """Profile [(r, z)] turned about a vertical axis."""
        prof = np.asarray(prof, float)
        full = abs(a1 - a0) >= 360 - 1e-9
        if n is None:
            n = math.ceil(abs(a1 - a0) / geo.STEP)
        a = np.radians(np.linspace(a0, a1, n + 1))
        if full:
            a = a[:-1]
        P = np.empty((len(prof), len(a), 3))
        P[:, :, 0] = centre[0] + prof[:, 0][:, None] * np.cos(a)
        P[:, :, 1] = centre[1] + prof[:, 0][:, None] * np.sin(a)
        P[:, :, 2] = prof[:, 1][:, None]
        c = np.array([centre[0], centre[1]])
        sg = -1.0 if toward_axis else 1.0

        def hint(cen):
            h = np.zeros_like(cen)
            h[:, :2] = (cen[:, :2] - c) * sg
            h[:, :2] /= np.maximum(np.linalg.norm(h[:, :2], axis=1), 1e-9)[:, None]
            h[:, 2] = 1.0
            return h
        return self.loft(P, mat, hint, closed_v=full, seg_mats=seg_mats, u_len=_plen(prof), **kw)

    # ---- bars and tubes -------------------------------------------------------------------

    def tube(self, path3, r, mat, sides=12, caps=True, closed=False, name=None, vis=True, col=True, col_sides=8, surf=None, bend=0.0, noedge=True):
        """Round bar through points (x, y, z[, bend radius])."""
        c = bend_path([p[:3] for p in path3], [p[3] if len(p) > 3 else bend for p in path3], closed)
        if vis:
            v, t, uv = _tube(c, r, sides, caps, closed)
            self.add_vis(v, t, uv, mat, 50.0)
        if col:
            v, t, _ = _tube(c, r, col_sides, caps, closed)
            self.add_col(v, t, surf or surf_of(mat), name, noedge=noedge)
        return c

    def rail(self, pts, r, mat, top=True, ground=None, posts=None, spacing=1.8, bend=0.14, ends=None, kind="rail", surf="steel", post_r=None,
             edge=True, sides=12, name=None, grind=None):
        """Grindable round bar. pts are on the grind line (top) when top=True. ends: extra points before/after
        that are drawn but not ground (for handrails that turn down to the floor)."""
        p = [np.array(q[:3], float) for q in pts]
        line = bend_path(p, [bend] * len(p))
        cen = _lower(line, r) if top else line
        full = [tuple(q) for q in cen]
        if ends:                                     # a cut just before the bar turns down, so that only those 6 cm lose height
            full[1:1] = [tuple(_point_at(cen, 0.06))]
            full[-1:-1] = [tuple(_point_at(cen, geo.polylen(cen) - 0.06))]
            full = [tuple(q) for q in (ends[0] or [])] + full + [tuple(q) for q in (ends[1] or [])]
        self.tube([(q[0], q[1], q[2]) for q in full], r, mat, sides=sides, name=name, surf=surf, bend=0.0)
        if edge:
            g = line if top else _lower(line, -r)
            if grind is None and ends:
                grind = (0.06, -0.06)
            if grind is not None:
                g = _trim(g, grind[0], grind[1])
            self.edge(g, kind, surf, (0, 0, 0), width=2 * r, name=name)
        pr = post_r or r * 0.8
        if posts is None and ground is not None:
            L = geo.polylen(cen)
            k = max(1, round(L / spacing))
            posts = [L * i / k for i in range(k + 1)]
            posts[0], posts[-1] = min(0.12, L * 0.1), L - min(0.12, L * 0.1)
        for s in posts or []:
            q = _point_at(cen, s)
            gz = ground(q[0], q[1]) if callable(ground) else (ground if ground is not None else q[2] - 0.5)
            self.tube([(q[0], q[1], gz - 0.05), (q[0], q[1], q[2])], pr, mat, sides=10, caps=False, name=name, surf=surf)
        return line

    def bar(self, pts, w, h, mat, name=None, surf="steel", edge=True, kind="rail", posts=None, ground=None, spacing=1.6, post_w=0.05):
        """Flat bar with its top on pts (a grind line down its middle)."""
        self.extr([tuple(p) for p in pts], [(-w / 2, -h), (w / 2, -h), (w / 2, -0.004), (w / 2 - 0.004, 0), (-w / 2 + 0.004, 0), (-w / 2, -0.004)], mat,
                  prof_col=[(-w / 2, -h), (w / 2, -h), (w / 2, 0.0), (-w / 2, 0.0)], name=name, noedge=True, surf=surf)
        if edge:
            self.edge(np.array(pts, float), kind, surf, (0, 0, 0), width=w, name=name)
        if ground is not None:
            P = np.array(pts, float)
            L = geo.polylen(P)
            k = max(1, round(L / spacing))
            d = unit(P[-1][:2] - P[0][:2])
            for i in range(k + 1):
                s = np.clip(L * i / k, 0.1, L - 0.1)
                q = _point_at(P, s)
                gz = ground(q[0], q[1]) if callable(ground) else ground
                self.prism(geo.obox(q[0], q[1], post_w, min(post_w, w), math.degrees(math.atan2(d[1], d[0]))), gz - 0.05, q[2] - h + 0.002, mat, bevel=0.0, corner_r=0.0, noedge=True, name=name)


class Sheet:
    """Level (or evenly sloping) ground made of overlapping areas; the last one laid wins."""

    def __init__(self, zone, z, down, name):
        self.zone, self.down, self.name = zone, down, name
        self.h = z if callable(z) else (lambda x, y: z)
        self.items, self.lines = [], []

    def area(self, poly, mat, surf=None, uv=0.0):
        self.items.append((np.asarray(poly, float)[:, :2], mat, surf or surf_of(mat), uv))
        return self

    def hole(self, poly):
        self.items.append((np.asarray(poly, float)[:, :2], None, None, 0.0))
        return self

    def line(self, pts):
        self.lines.append(np.asarray(pts, float)[:, :2])
        return self

    def build(self, vis=True, col=True, ride=True, noedge=False):
        V, T, mem = geo.cdt([i[0] for i in self.items], self.lines)
        pick = np.array([max(m) if m else -1 for m in mem], int)
        ok = pick >= 0
        ok &= np.array([i >= 0 and self.items[i][1] is not None for i in pick], bool)
        T, pick = T[ok], pick[ok]
        used = np.unique(T)
        remap = -np.ones(len(V), int)
        remap[used] = np.arange(len(used))
        V, T = V[used], remap[T]
        v = np.stack([V[:, 0], V[:, 1], [self.h(x, y) for x, y in V]], 1)
        t = T[:, ::-1] if self.down else T
        mats = sorted({self.items[i][1] for i in pick})
        surfs = sorted({self.items[i][2] for i in pick})
        tm = np.array([mats.index(self.items[i][1]) for i in pick])
        ts = np.array([surfs.index(self.items[i][2]) for i in pick])
        uv = np.empty((len(t), 3, 2))
        for i in np.unique(pick):
            a = math.radians(self.items[i][3])
            k = pick == i
            q = V[t[k]]
            uv[k, :, 0] = q[..., 0] * math.cos(a) + q[..., 1] * math.sin(a)
            uv[k, :, 1] = -q[..., 0] * math.sin(a) + q[..., 1] * math.cos(a)
        if vis:
            self.zone.add_vis(v, t, uv, mats, 0.0, tm)
        if col:
            self.zone.add_col(v, t, surfs, self.name, ts, ride=ride and not self.down, noedge=noedge)
        return v, t


# ---- helpers -------------------------------------------------------------------------------

def _match(V, P):
    """For triangulation points V, the index of the same point in P."""
    P = np.asarray(P, float)[:, :2]
    out = np.empty(len(V), int)
    for i, q in enumerate(V):
        d = ((P - q[:2]) ** 2).sum(1)
        k = int(d.argmin())
        if d[k] > 1e-7:
            raise ValueError("triangulation made a new point (polygon crosses itself?) at %s" % (q,))
        out[i] = k
    return out


def _volume(v, t):
    v = v - v.mean(0)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    return float((a * np.cross(b, c)).sum() / 6.0)


def _sections(parts, j):
    """(mask, name, kind) per section of a split loft; one unnamed section when not split."""
    if not parts:
        return [(np.ones(len(j), bool), None, None)]
    out, a = [], 0
    for end, nm, kind in parts:
        out.append(((j >= a) & (j < end), nm, kind))
        a = end
    return [q for q in out if q[0].any()]


def _plen(p):
    return np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.asarray(p, float), axis=0), axis=1))])


def _on_top(p, q, z1, top_fn):
    if top_fn is None:
        return abs(p[1] - z1) < 1e-6 and abs(q[1] - z1) < 1e-6
    for (s0, z0), (s1, zz1) in zip(top_fn[:-1], top_fn[1:]):
        lo, hi = min(s0, s1) - 1e-6, max(s0, s1) + 1e-6
        if lo <= p[0] <= hi and lo <= q[0] <= hi:
            f = lambda s: z0 + (zz1 - z0) * (s - s0) / (s1 - s0) if abs(s1 - s0) > 1e-9 else zz1
            if abs(f(p[0]) - p[1]) < 1e-5 and abs(f(q[0]) - q[1]) < 1e-5:
                return True
    return False


def _carry_z(path, corners, zz, closed):
    """Heights for path points by projecting them on the original polyline."""
    if np.ptp(zz) < 1e-12:
        return np.full(len(path.pts), zz[0])
    C = np.vstack([corners, corners[:1]]) if closed else corners
    Z = np.r_[zz, zz[:1]] if closed else zz
    out = []
    for p in path.pts:
        best, bz = 1e9, 0.0
        for i in range(len(C) - 1):
            d = C[i + 1] - C[i]
            L2 = float(d @ d)
            f = 0.0 if L2 < 1e-12 else np.clip(float((p - C[i]) @ d) / L2, 0, 1)
            q = C[i] + d * f
            e = float(((p - q) ** 2).sum())
            if e < best - 1e-12:
                best, bz = e, Z[i] + (Z[i + 1] - Z[i]) * f
        out.append(bz)
    return np.array(out)


def _extrude(path, z, prof, caps):
    n, m = len(prof), len(path.pts)
    P = np.empty((m, n, 3))
    P[:, :, :2] = path.pts[:, None, :] + path.m[:, None, :] * prof[None, :, 0:1]
    P[:, :, 2] = z[:, None] + prof[None, :, 1]
    v = P.reshape(-1, 3)
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([prof, prof[:1]]), axis=0), axis=1))])
    s = np.r_[path.s, path.L]
    t, uv, seg = [], [], []
    for j in range(m if path.closed else m - 1):
        j2 = (j + 1) % m
        for k in range(n):
            k2 = (k + 1) % n
            a, b, c, d = j * n + k, j2 * n + k, j2 * n + k2, j * n + k2
            t += [(a, b, c), (a, c, d)]
            uv += [((s[j], per[k]), (s[j + 1], per[k]), (s[j + 1], per[k + 1])), ((s[j], per[k]), (s[j + 1], per[k + 1]), (s[j], per[k + 1]))]
            seg += [k, k]
    if caps and not path.closed:
        V, tt = geo.tri_poly(prof)
        oi = _match(V, prof)
        last = (m - 1) * n
        for q in oi[tt]:
            t.append((q[0], q[2], q[1]))
            uv.append([(prof[x][0], prof[x][1]) for x in (q[0], q[2], q[1])])
            t.append((last + q[0], last + q[1], last + q[2]))
            uv.append([(prof[x][0], prof[x][1]) for x in (q[0], q[1], q[2])])
            seg += [-1, -1]
    t = np.array(t)
    uv = np.array(uv)
    body = t[:len(seg)]
    if caps and not path.closed:
        # make caps agree with the body, then face everything outwards
        if not _consistent(t):
            k = np.array(seg) == -1
            t[k] = t[k][:, ::-1]
            uv[k] = uv[k][:, ::-1]
    if _volume(v, t) < 0:
        t = t[:, ::-1].copy()
        uv = uv[:, ::-1].copy()
    return v, t, uv, seg


def _consistent(t):
    e = set()
    for a, b, c in t.tolist():
        for k in ((a, b), (b, c), (c, a)):
            if k in e:
                return False
            e.add(k)
    return True


def bend_path(pts, radii, closed=False, step=9.0):
    """3D polyline with rounded corners."""
    P = [np.array(p, float) for p in pts]
    n = len(P)
    out = []
    for i in range(n):
        if not closed and i in (0, n - 1):
            out.append(P[i])
            continue
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]
        d1, d2 = unit(b - a), unit(c - b)
        cosp = float(np.clip(d1 @ d2, -1, 1))
        phi = math.acos(cosp)
        r = radii[i]
        if phi < 1e-4 or r < 1e-6:
            out.append(b)
            continue
        tl = min(r * math.tan(phi / 2), 0.45 * np.linalg.norm(b - a), 0.45 * np.linalg.norm(c - b))
        r = tl / math.tan(phi / 2)
        ax = unit(np.cross(d1, d2))
        nrm = np.cross(ax, d1)
        s = b - d1 * tl
        cen = s + nrm * r
        k = max(2, math.ceil(math.degrees(phi) / step))
        for j in range(k + 1):
            th = phi * j / k
            out.append(cen - nrm * r * math.cos(th) + d1 * r * math.sin(th))
    return np.array(out)


def _frames(c, closed):
    n = len(c)
    tan = np.empty_like(c)
    for i in range(n):
        a = c[i - 1] if (i > 0 or closed) else c[i]
        b = c[(i + 1) % n] if (i < n - 1 or closed) else c[i]
        tan[i] = unit(b - a)
    up = np.array([0, 0, 1.0])
    if abs(tan[0] @ up) > 0.95:
        up = np.array([1.0, 0, 0])
    nn = unit(up - tan[0] * (up @ tan[0]))
    N = [nn]
    for i in range(1, n):
        v = np.cross(tan[i - 1], tan[i])
        l = np.linalg.norm(v)
        if l > 1e-9:
            ang = math.atan2(l, float(tan[i - 1] @ tan[i]))
            k = v / l
            nn = nn * math.cos(ang) + np.cross(k, nn) * math.sin(ang) + k * float(k @ nn) * (1 - math.cos(ang))
        nn = unit(nn - tan[i] * float(nn @ tan[i]))
        N.append(nn)
    N = np.array(N)
    return tan, N, np.cross(tan, N)


def _tube(c, r, sides, caps, closed):
    tan, N, B = _frames(c, closed)
    n = len(c)
    # circumscribe a little so flats and corners straddle the true radius: corners on it
    a = np.arange(sides) * 2 * math.pi / sides
    # mitre: scale so straight runs keep their radius through bends
    P = np.empty((n, sides, 3))
    for i in range(n):
        P[i] = c[i] + r * (np.cos(a)[:, None] * N[i] + np.sin(a)[:, None] * B[i])
    v = P.reshape(-1, 3)
    s = _plen(c)
    t, uv = [], []
    for i in range(n if closed else n - 1):
        i2 = (i + 1) % n
        ln = s[i + 1] if i + 1 < n else s[i] + float(np.linalg.norm(c[0] - c[-1]))
        for k in range(sides):
            k2 = (k + 1) % sides
            p, q, w, x = i * sides + k, i * sides + k2, i2 * sides + k2, i2 * sides + k
            u0, u1 = r * a[k], r * (a[k] + a[1])
            t += [(p, q, w), (p, w, x)]
            uv += [((s[i], u0), (s[i], u1), (ln, u1)), ((s[i], u0), (ln, u1), (ln, u0))]
    if caps and not closed:
        for k in range(1, sides - 1):
            t.append((0, k + 1, k))
            uv.append([(0, 0), (r, 0), (r, r)])
            b = (n - 1) * sides
            t.append((b, b + k, b + k + 1))
            uv.append([(0, 0), (r, 0), (r, r)])
    t = np.array(t)
    if _volume(v, t) < 0:
        t = t[:, ::-1]
        uv = [u[::-1] for u in uv]
    return v, t, uv


def _lower(line, r):
    """The centre line of a bar of radius r whose top runs along `line`."""
    line = np.asarray(line, float)
    out = []
    n = len(line)
    for i in range(n):
        a, b = line[max(i - 1, 0)], line[min(i + 1, n - 1)]
        t = unit(b - a)
        side = unit(np.cross(t, (0, 0, 1.0)))
        up = np.cross(side, t)
        out.append(line[i] - up * r)
    return np.array(out)


def _point_at(line, s):
    d = _plen(line)
    s = float(np.clip(s, 0, d[-1]))
    i = int(np.clip(np.searchsorted(d, s) - 1, 0, len(line) - 2))
    f = (s - d[i]) / max(d[i + 1] - d[i], 1e-9)
    return np.asarray(line[i]) * (1 - f) + np.asarray(line[i + 1]) * f


def _trim(line, s0, s1):
    """Part of a polyline between arc lengths."""
    d = _plen(line)
    s1 = d[-1] + s1 if s1 <= 0 else s1
    pts = [_point_at(line, s0)]
    for i in range(len(line)):
        if s0 + 1e-6 < d[i] < s1 - 1e-6:
            pts.append(np.asarray(line[i]))
    pts.append(_point_at(line, s1))
    return np.array(pts)
