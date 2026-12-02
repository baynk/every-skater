"""The posable body + shoes that clothes are draped on, shared by drape.py and compose.py."""
import os
import numpy as np
import cloth as C
import rigmath as R
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = [None]


def init(preset):
    OUT[0] = os.path.join(ROOT, "work/hero", preset)
    return OUT[0]


SOLE = .022


def load_body():
    d = np.load(OUT[0] + "/body.npz")
    J = {k: p.copy() for k, p in zip(d["jn"], d["jp"])}
    for k in J:
        J[k][2] += SOLE
    v = d["v"].copy(); v[:, 2] += SOLE
    return v, d["quads"], d["W"], list(d["names"]), J


def tris_of(q):
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    return t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]


def subdivide(v, t, W):
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); s = np.sort(e, 1)
    u, inv = np.unique(s, axis=0, return_inverse=True); inv = inv.ravel()
    m = len(t); n = len(v)
    a, b, c = inv[:m] + n, inv[m:2 * m] + n, inv[2 * m:] + n
    t2 = np.concatenate([np.c_[t[:, 0], a, c], np.c_[a, t[:, 1], b], np.c_[c, b, t[:, 2]], np.c_[a, b, c]])
    return np.r_[v, v[u].mean(1)], t2, np.r_[W, W[u].mean(1)]


def smooth_taubin(v, t, it=2):
    import scipy.sparse as sp
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(v), len(v))).tocsr(); A = ((A + A.T) > 0).astype(float)
    D = np.asarray(A.sum(1)).ravel()
    for _ in range(it):
        v = v + .5 * (A @ v / D[:, None] - v); v = v - .52 * (A @ v / D[:, None] - v)
    return v


def shoe_proxy():
    """Smooth closed outside of each shoe (hull of every height slice), so cloth never sees laces or the inside."""
    from scipy.spatial import ConvexHull
    sh = np.load(OUT[0] + "/shoes_fit.npz"); v = sh["v"]; nR = int(sh["nR"])
    V, F = [], []; k = 0
    for part in (v[:nR], v[nR:]):
        zs = np.linspace(.002, part[:, 2].max() - .002, 26); na = 80
        prev = None; rows = []
        for z in zs[::-1]:                      # from the top down, hulls only grow
            p = part[np.abs(part[:, 2] - z) < .006][:, :2]
            if prev is not None:
                p = np.r_[p, prev]
            h = p[ConvexHull(p).vertices]; prev = h if z > .03 else None
            c = C.resample(np.r_[h, h[:1]], na)[:-1]
            c0 = h.mean(0); i = np.argmin(np.arctan2(c[:, 1] - c0[1], c[:, 0] - c0[0])); c = np.roll(c, -i, 0)
            rows.append(np.c_[c, np.full(na, z)])
        rows = rows[::-1]
        top = rows[-1].mean(0)[None]
        P = np.concatenate(rows + [top]); n = len(rows)
        f = []
        for r in range(n - 1):
            for a in range(na):
                b = (a + 1) % na; f += [[r * na + a, r * na + b, (r + 1) * na + b], [r * na + a, (r + 1) * na + b, (r + 1) * na + a]]
        for a in range(na):
            f.append([(n - 1) * na + a, (n - 1) * na + (a + 1) % na, n * na])
        f = np.array(f); P = smooth_taubin(P, f, 3)
        V.append(P); F.append(f + k); k += len(P)
    return np.concatenate(V), np.concatenate(F)


def hip_proxy(col, pose, root, tv, zlo=.70, zhi=None):
    """Smooth outside of hips + trousers (hull of each height slice) for the shirt to lie on."""
    from scipy.spatial import ConvexHull
    G = R.fk(col.J, pose, 1, root)
    p = R.skin(col.v, col.W, col.names, col.J, G)
    arm = sum(col.W[:, col.names.index(n)] for n in col.names if any(k in n for k in ("Arm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Shoulder")))
    b = p[(arm < .05)]
    al = np.r_[b, tv]
    top = tv[:, 2].max() + .05 if zhi is None else zhi
    rows = []; na = 110
    for z in np.arange(zlo, top, .008):
        q = al[np.abs(al[:, 2] - z) < .010][:, :2]
        h = q[ConvexHull(q).vertices]
        c = C.resample(np.r_[h, h[:1]], na)[:-1]; c0 = h.mean(0)
        c = np.roll(c, -np.argmin(np.arctan2(c[:, 1] - c0[1], c[:, 0] - c0[0])), 0)
        rows.append(np.c_[c, np.full(na, z)])
    P = np.concatenate(rows); f = []
    for r in range(len(rows) - 1):
        for a in range(na):
            b_ = (a + 1) % na; f += [[r * na + a, r * na + b_, (r + 1) * na + b_], [r * na + a, (r + 1) * na + b_, (r + 1) * na + a]]
    f = np.array(f); P = smooth_taubin(P, f, 10); n = C.vertex_normals(P, f)
    k = slice(na * 2, len(P) - na * 2)
    return P[k], n[k]


class Collider:
    """Body (bare feet removed) plus shoes, posable."""

    def __init__(self):
        v, q, W, names, J = load_body()
        self.J, self.names = J, names
        foot = sum(W[:, names.index(s + k)] for s in ("Left", "Right") for k in ("Foot", "Toes"))
        head = W[:, names.index("Head")]
        t = tris_of(q)
        v, t, W2 = subdivide(v, t, W); v = smooth_taubin(v, t, 2)
        foot = sum(W2[:, names.index(s + k)] for s in ("Left", "Right") for k in ("Foot", "Toes"))
        self.v, self.t, self.W = v, t, W2
        keep = ~((foot > .55) & (v[:, 2] < SOLE + .075))
        sv, sf = shoe_proxy()
        n = len(v)
        Ws = np.zeros((len(sv), len(names)))
        for s, sg in (("Left", 1), ("Right", -1)):
            Ws[(sv[:, 0] * sg) > 0, names.index(s + "Foot")] = 1
        self.v = np.r_[v, sv]; self.W = np.r_[W2, Ws]; self.t = np.r_[t, sf + n]
        self.use = np.r_[keep, np.ones(len(sv), bool)]

    def at(self, pose, t=1.0, root=None, pad=0.0):
        """pad: thickness of the trousers, added round the hips and thighs."""
        root = (0, 0, 0) if root is None else root
        G = R.fk(self.J, pose, t, root)
        p = R.skin(self.v, self.W, self.names, self.J, G)
        n = C.vertex_normals(p, self.t)
        if pad:
            k = self.names.index
            p = p + n * (pad * np.clip(self.W[:, k("Hips")] + self.W[:, k("LeftUpperLeg")] + self.W[:, k("RightUpperLeg")] + .5 * self.W[:, k("Spine")], 0, 1))[:, None]
        return p[self.use], n[self.use]


def trouser_kw(preset, A):
    """Pattern measurements for this body: the waist follows the girth it sits on."""
    import presets
    from scipy.spatial import ConvexHull
    par = presets.PRESETS[preset].get("trousers", {})
    ztop = par.get("ztop", 1.015) + SOLE

    def girth(z):
        q = A[0][(np.abs(A[0][:, 2] - z) < .008) & (np.abs(A[0][:, 0]) < .24)][:, :2]
        h = q[ConvexHull(q).vertices]
        return C.length(np.r_[h, h[:1]])
    kw = {k: v for k, v in par.items() if k != "ztop"}
    kw.setdefault("waist", girth(ztop - .01) * 1.0 + .03)
    return kw, ztop


def tshirt_kw(preset):
    import presets
    par = presets.PRESETS[preset].get("tshirt", {})
    return {k: v for k, v in par.items() if k != "z0"}, par.get("z0", 1.545) + SOLE
