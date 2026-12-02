"""Fit one 3D skeleton (constant bone lengths) and board to 2D key points over a whole segment.

Unknowns: every joint and the board's nose and tail in 3D, camera axes (x right, y down, z forward), every frame,
plus one length multiplier per bone group. Solved by damped Gauss-Newton on a banded system, robust weights refreshed
every step. Units are metres of a 1.78 m person (see skeleton.py).

Terms (sigma = one standard deviation):
  2D key points          about 1 cm on the body, down-weighted by confidence, Cauchy loss
  bone lengths           4 mm for limbs, looser for the soft parts of the trunk
  lifted depth           8 cm on joint depth relative to the pelvis, 6 cm along each bone, Cauchy loss
  smoothness             acceleration of each joint about the pelvis; see cutoff() for the equivalent low pass
  feet on the deck       heel and toe 1 cm from the deck, middle of foot 4 cm from the centre line, no slip
  board                  rigid length; level when rolling on flat ground; constant height when the camera is static
  knees                  bend towards the toes
  balance                centre of mass over the board when rolling, 4.5 cm across it, 13 cm along it
"""
import dataclasses
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.linalg import solveh_banded
from scipy.ndimage import gaussian_filter1d
import skeleton as sk

J, NJ = sk.J, sk.NJ
COM_W = {"head": .08, "neck": .06, "spine": .30, "pelvis": .15, "lsho": .02, "rsho": .02, "lelb": .02, "relb": .02, "lwri": .02, "rwri": .02,
         "lhip": .04, "rhip": .04, "lkne": .06, "rkne": .06, "lank": .03, "rank": .03}
_w = sum(COM_W.values())
COM_W = {k: v / _w for k, v in COM_W.items()}
ACC = {n: 40.0 for n in sk.NAMES}                  # m/s^2, about the pelvis
ACC.update({"spine": 18.0, "neck": 22.0, "head": 25.0, "headtop": 25.0, "nose": 25.0, "lear": 25.0, "rear": 25.0, "lsho": 25.0, "rsho": 25.0,
            "lhip": 12.0, "rhip": 12.0, "lhand": 60.0, "rhand": 60.0, "lwri": 50.0, "rwri": 50.0, "nose_b": 60.0, "tail_b": 60.0})


def cutoff(sig_obs, sig_acc, fps):
    """-3 dB frequency (Hz) of the smoothing that a second-difference penalty applies to data with noise sig_obs."""
    lam = sig_obs ** 2 / (sig_acc ** 2 / fps ** 4)
    x = (0.4142 / lam) ** 0.25 / 2
    return fps / np.pi * np.arcsin(x) if x < 1 else fps / 2


@dataclasses.dataclass
class Problem:
    obs: np.ndarray                                 # (T, NJ, 2) px
    conf: np.ndarray                                # (T, NJ) 0..1
    f: np.ndarray                                   # (T,) focal length, px
    cxy: np.ndarray                                 # principal point
    g: np.ndarray                                   # (T, 3) unit gravity (down) in camera axes
    fps: float
    zprior: np.ndarray                              # (T, NJ) depth along the line of sight relative to pelvis, m; nan = none
    rolling: np.ndarray                             # (T,) wheels on flat ground
    contact: np.ndarray                             # (T, 2) left, right foot on the deck
    static: bool = False
    deck_up: np.ndarray = None                      # (T, 3) surface normal in camera axes where it is not vertical
    times: np.ndarray = None
    sig_m: float = 0.012                            # 2D noise, metres on the body
    zsig: float = 0.09
    loose: np.ndarray = None                        # (T,) multiplier on allowed acceleration (near pop and landing)
    scale0: np.ndarray = None                       # (T,) starting px per metre
    ground_foot: np.ndarray = None                  # (T, 2) foot flat on the ground (pushing)
    balance: np.ndarray = None                      # (T,) weight of the balance term, default rolling
    board_mult: float = 1.0
    board_sig: float = 0.08
    mult0: dict = None
    xyprior: np.ndarray = None
    heel_h: float = sk.HEEL_H
    psi: np.ndarray = None                          # (T,) known travel direction (rad, see export.travel_angle); board is held to it
    yaw_lock: np.ndarray = None                     # (T,) weight: in the air the board keeps pointing along travel (0 while it is spun)
    level: np.ndarray = None                        # (T,) board level but not on the ground (grinding or rolling on a ledge)
    tilt: np.ndarray = None                         # (T,) 0..1: deck normal follows the feet-to-body line (walls, airs), not the vertical
    slide: np.ndarray = None                        # (T, 2) foot on the deck but free to slide along it
    flat: np.ndarray = None                         # (T, 2) foot flat on the deck (both heel and toe), default = contact
    knee_w: float = 1.0                             # how hard knees are kept bending towards the toes (a leg seen end on can flip)
    grip: np.ndarray = None                         # (T, 2) left, right hand on the board's edge: +1 the edge right of travel, -1 the left one, 0 no


class Rows:
    def __init__(self, N, G):
        self.N, self.G = N, G
        self.r, self.c, self.v, self.gr, self.gv = [], [], [], [], []
        self.n = 0
        self.cost = {}

    def add(self, name, r, cols, vals, gcol=None, gval=None):
        """r (n,), cols (n,m), vals (n,m); optional one global column per row."""
        if len(r) == 0:
            return
        self.cost[name] = self.cost.get(name, 0) + float((r ** 2).sum())
        self.r.append(r)
        self.c.append((np.repeat(np.arange(len(r)) + self.n, cols.shape[1]), cols.ravel(), vals.ravel()))
        if gcol is not None:
            self.gr.append((np.arange(len(r)) + self.n, gcol, gval))
        self.n += len(r)

    def solve(self, lam, bw):
        import scipy.sparse as sp
        r = np.concatenate(self.r)
        ri = np.concatenate([x[0] for x in self.c])
        ci = np.concatenate([x[1] for x in self.c])
        vi = np.concatenate([x[2] for x in self.c])
        A = sp.csr_matrix((vi, (ri, ci)), shape=(self.n, self.N))
        Hm = (A.T @ A).tocoo()
        d = Hm.row - Hm.col
        assert np.abs(d).max() <= bw, (np.abs(d).max(), bw)
        ab = np.zeros((bw + 1, self.N))
        m = d <= 0
        np.add.at(ab, (bw + d[m], Hm.col[m]), Hm.data[m])
        ab[bw] += lam + 1e-9
        b = -(A.T @ r)
        if self.gr:
            gi = np.concatenate([x[0] for x in self.gr])
            gc = np.concatenate([x[1] for x in self.gr])
            gv = np.concatenate([x[2] for x in self.gr])
            Gm = sp.csr_matrix((gv, (gi, gc)), shape=(self.n, self.G))
            B = (A.T @ Gm).toarray()
            C = (Gm.T @ Gm).toarray() + np.eye(self.G) * 1e-9
            bg = -(Gm.T @ r)
            S = solveh_banded(ab, np.column_stack([b, B]), lower=False, check_finite=False)
            y, Y = S[:, 0], S[:, 1:]
            dg = np.linalg.solve(C - B.T @ Y, bg - B.T @ y)
            return y - Y @ dg, dg
        return solveh_banded(ab, b, lower=False, check_finite=False), np.zeros(self.G)


def cauchy(r, c):
    return 1 / np.sqrt(1 + (r / c) ** 2)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def fill(x, ok):
    """Linear interpolation along time of the bad entries of x (T, ...)."""
    x = x.copy()
    T = len(x)
    i = np.arange(T)
    if ok.sum() == 0:
        return x
    for k in np.ndindex(x.shape[1:]):
        s = (slice(None),) + k
        x[s] = np.interp(i, i[ok], x[s][ok])
    return x


def start(p):
    """Starting guess: key points pushed out to the lifted depth."""
    T = len(p.obs)
    obs = p.obs.copy()
    good = p.conf > 0.3
    # fill gaps relative to the hips (or, for the board, the ankles), in units of the person's size, so fast travel does not drag them
    hips = np.nan_to_num((obs[:, J["lhip"]] + obs[:, J["rhip"]]) / 2)
    ank = np.nan_to_num((obs[:, J["lank"]] + obs[:, J["rank"]]) / 2)
    sc = p.scale0 if p.scale0 is not None else np.ones(T)
    for j in range(NJ):
        if not good[:, j].any():
            obs[:, j] = np.nan
            continue
        ref = ank if sk.NAMES[j] in ("nose_b", "tail_b") else hips
        obs[:, j] = fill((obs[:, j] - ref) / sc[:, None], good[:, j]) * sc[:, None] + ref
    pel = J["pelvis"]
    mid = {"pelvis": ("lhip", "rhip"), "spine": ("pelvis", "neck"), "head": ("lear", "rear"), "neck": ("lsho", "rsho")}
    for n, (a, b) in mid.items():                       # joints nobody marks: start between their neighbours
        if not np.isfinite(obs[:, J[n]]).all():
            obs[:, J[n]] = (obs[:, J[a]] + obs[:, J[b]]) / 2
    for n, sg in (("nose_b", 1), ("tail_b", -1)):       # a board nobody sees starts under the feet
        if not np.isfinite(obs[:, J[n]]).all():
            obs[:, J[n]] = ank + sg * np.array([0.5 * sk.BOARD_L, 0]) * sc[:, None]
    for j in range(NJ):                                 # anything still unknown starts at the neck or pelvis
        if not np.isfinite(obs[:, j]).all():
            obs[:, j] = obs[:, J["neck"]] if sk.NAMES[j] in ("head", "headtop", "nose", "lear", "rear") else obs[:, pel]
    ray = np.concatenate([(obs - p.cxy) / p.f[:, None, None], np.ones((T, NJ, 1))], -1)
    ur = unit(ray[:, pel])
    z = p.zprior.copy()
    z[:, pel] = 0
    if p.scale0 is None:
        s = np.zeros(T)
        for t in range(T):
            q = []
            for k, (a, b) in enumerate(sk.BONES):
                if sk.GROUP[k] in ("thigh", "shank", "uarm", "farm", "trunk") and sk.SIG[k] < .01 and good[t, a] and good[t, b]:
                    l2 = np.linalg.norm(obs[t, a] - obs[t, b])
                    dz = z[t, a] - z[t, b] if np.isfinite(z[t, a] - z[t, b]) else 0
                    # l2/s and dz make up the bone length
                    L = np.sqrt(max(sk.LEN[k] ** 2 - dz ** 2, (0.35 * sk.LEN[k]) ** 2))
                    q.append((l2 / L, sk.LEN[k]))
            q = np.array(q)
            o = np.argsort(q[:, 0])
            cw = np.cumsum(q[o, 1])
            s[t] = q[o, 0][np.searchsorted(cw, 0.6 * cw[-1])]
        from scipy.signal import medfilt
        from scipy.ndimage import gaussian_filter1d
        k = min(7, (T - 1) // 2 * 2 + 1)
        s = medfilt(np.pad(s, 3, mode="edge"), k if k % 2 else k - 1)[3:-3] if T > 7 else s
        s = gaussian_filter1d(s, 2.0, mode="nearest") if T > 5 else s
    else:
        s = p.scale0
    Z0 = p.f / s                                            # along the optical axis
    R0 = Z0 / ur[:, 2] * 1.0
    X = np.zeros((T, NJ, 3))
    zz = np.where(np.isfinite(z), z, 0)
    for j in (J["nose_b"], J["tail_b"]):
        if not np.isfinite(z[:, j]).any():
            zz[:, j] = tip_depth(p, obs, zz, s)[:, 0 if j == J["nose_b"] else 1]
    for j in range(NJ):
        rj = unit(ray[:, j])
        # distance along the ray so that the component along the pelvis line of sight is R0 + z
        X[:, j] = rj * ((R0 + zz[:, j]) / np.maximum((rj * ur).sum(1), .2))[:, None]
    assert np.isfinite(X).all(), "start has holes"
    return X, s, ur


def tip_depth(p, obs, z, s):
    """Starting depth (m, relative to the pelvis) of the board's nose and tail. Nobody measures it, so: the known travel direction if
    given, else the line through the two ankles, carried on to the ends."""
    T = len(obs)
    half = 0.5 * sk.BOARD_L
    la, ra, n, t = (obs[:, J[k]] for k in ("lank", "rank", "nose_b", "tail_b"))
    zl, zr = z[:, J["lank"]], z[:, J["rank"]]
    mid = (zl + zr) / 2
    if p.psi is not None:
        d = -half * np.sin(p.psi)
        return np.stack([mid + d, mid - d], 1)
    # the component of the foot line along the board is what counts; in metres, depth against sideways
    ax = n - t
    L = np.linalg.norm(ax, axis=1)
    u = ax / np.maximum(L, 1e-9)[:, None]
    side = ((la - ra) * u).sum(1) / s                             # left ankle ahead of right along nose direction, m in the picture
    dz = zl - zr
    both = p.contact.all(1)
    # along the board the feet are about half its length apart; the nose-ward foot's depth difference gives the nose's
    lead = np.where(np.abs(side) > 0.04, np.sign(side), 0)        # +1: left foot is the nose-ward one
    if (lead[both] != 0).any():
        lead = np.full(T, np.sign(np.sum(lead[both] * np.abs(side[both])) or 1.0))
    sep = np.sqrt(side ** 2 + dz ** 2)
    k = np.where(both & (sep > 0.05), lead * dz / np.maximum(sep, .25) , np.nan)
    if np.isfinite(k).any():
        i = np.arange(T)
        k = np.interp(i, i[np.isfinite(k)], k[np.isfinite(k)])
        # the picture already says how much of the length is seen side on
        seen = np.clip(L / s / (2 * half), 0, 1)
        dep = np.sign(k) * np.minimum(np.abs(k) * half, half * np.sqrt(np.maximum(1 - seen ** 2, 0.0)) + 0.05)
    else:
        dep = np.zeros(T)
    return np.stack([mid + dep, mid - dep], 1)


def deck_frame(p, X):
    N, Tt = X[:, J["nose_b"]], X[:, J["tail_b"]]
    a = unit(N - Tt)
    up = -p.g if p.deck_up is None else p.deck_up
    if p.tilt is not None and (p.tilt > 0).any():
        com = sum(X[:, J[k]] * w for k, w in COM_W.items())
        b = unit(com - (X[:, J["lank"]] + X[:, J["rank"]]) / 2)
        b = unit(gaussian_filter1d(b, 1.5, axis=0, mode="nearest")) if len(b) > 5 else b
        up = unit((1 - p.tilt[:, None]) * up + p.tilt[:, None] * b)
    n = unit(up - (up * a).sum(1, keepdims=True) * a)
    l = np.cross(a, n)                                      # rider's right of travel if a = travel and n = up in a right-handed view
    return a, n, l, (N + Tt) / 2


def solve(p, iters=60, verbose=False, hold=None):
    T = len(p.obs)
    N = T * NJ * 3
    bw = 3 * NJ * 3 - 1
    bw = min(bw, N - 1)
    X, s0, ur = start(p) if hold is None else hold
    dt = 1.0 / p.fps
    glob = {g: i for i, g in enumerate(sk.GROUPS)}
    gid = len(glob)
    m = np.ones(gid + 1)
    if p.mult0:
        for k, v in p.mult0.items():
            m[glob[k]] = v
    m[glob["board"]] = p.board_mult
    up = -p.g
    ycol = gid                                              # ground height (static camera only)
    a0, n0, l0, D0 = deck_frame(p, X)
    if p.static and p.rolling.any():
        m[ycol] = np.median((D0 * up).sum(1)[p.rolling])

    def col(t, j, k):
        return (t * NJ + j) * 3 + k

    tt = np.arange(T)
    flat = p.contact if p.flat is None else p.flat
    com_j = np.array([J[k] for k in COM_W])
    com_w = np.array(list(COM_W.values()))
    loose = np.ones(T) if p.loose is None else p.loose
    cost_hist = []
    lam = 1.0
    for it in range(iters):
        R = Rows(N, gid + 1)
        hot = it >= 12                                      # constraints that need a sensible pose come in after a few steps
        # --- 2D
        sig = p.sig_m * p.f / np.maximum(X[:, J["pelvis"], 2], .3)
        tj = np.argwhere(p.conf > 0.12)
        tj = tj[(tj[:, 1] != J["nose_b"]) & (tj[:, 1] != J["tail_b"])]
        t_, j_ = tj[:, 0], tj[:, 1]
        P = X[t_, j_]
        zc = np.maximum(P[:, 2], 0.2)
        ff = p.f[t_]
        for k in (0, 1):
            uv = ff * P[:, k] / zc + p.cxy[k]
            w = 1 / (sig[t_] * (0.7 + 2.5 * np.clip(0.85 - p.conf[t_, j_], 0, 1) ** 1.0 * 2))
            e = np.hypot(ff * P[:, 0] / zc + p.cxy[0] - p.obs[t_, j_, 0], ff * P[:, 1] / zc + p.cxy[1] - p.obs[t_, j_, 1]) * w
            w = w * cauchy(e, 20.0 if it < 20 else 8.0 if it < 30 else 4.0)      # start strict, then let true outliers go
            r = (uv - p.obs[t_, j_, k]) * w
            R.add("2d", r, np.stack([col(t_, j_, k), col(t_, j_, 2)], 1), np.stack([ff / zc * w, -ff * P[:, k] / zc ** 2 * w], 1))
        # --- board ends. A shoe often covers an end, so the mask may stop short of it but never runs past it.
        for je, jo in ((J["nose_b"], J["tail_b"]), (J["tail_b"], J["nose_b"])):
            ok = p.conf[:, je] > 0.12
            if not ok.any():
                continue
            t_ = tt[ok]
            ax2 = np.where((p.conf[t_, jo] > 0.12)[:, None], unit(p.obs[t_, je] - p.obs[t_, jo]), np.array([1.0, 0.0]))
            px2 = np.stack([-ax2[:, 1], ax2[:, 0]], 1)
            P, ff = X[t_, je], p.f[t_]
            zc = np.maximum(P[:, 2], 0.2)
            d2 = np.stack([ff * P[:, 0] / zc + p.cxy[0], ff * P[:, 1] / zc + p.cxy[1]], 1) - p.obs[t_, je]
            covered = p.conf[t_, je] < 0.5
            base = 1 / (sig[t_] * (0.7 + 5 * np.clip(0.85 - p.conf[t_, je], 0, 1)))
            for dirv, along in ((ax2, True), (px2, False)):
                r = (d2 * dirv).sum(1)
                w = base.copy()
                if along:
                    w = np.where(covered, np.where(r > 0, 1 / (sig[t_] * 6), 1 / (sig[t_] * 1.2)), w)
                else:
                    w = np.where(covered, 1 / (sig[t_] * 1.8), w)
                w = w * cauchy(r * w, 20.0 if it < 20 else 4.0)
                cols = np.stack([col(t_, je, k) for k in range(3)], 1)
                vals = np.stack([ff / zc * dirv[:, 0], ff / zc * dirv[:, 1], -ff * (P[:, 0] * dirv[:, 0] + P[:, 1] * dirv[:, 1]) / zc ** 2], 1) * w[:, None]
                R.add("tips", r * w, cols, vals)
        # --- bones
        stiff = 4.0 if it < 4 else 2.0 if it < 16 else 1.0
        for k, (a, b) in enumerate(sk.BONES):
            d = X[:, a] - X[:, b]
            L = np.maximum(np.linalg.norm(d, axis=1), 1e-4)
            u = d / L[:, None]
            g = glob[sk.GROUP[k]]
            w = 1 / (sk.SIG[k] * stiff)
            r = (L - sk.LEN[k] * m[g]) * w
            cols = np.concatenate([np.stack([col(tt, a, q) for q in range(3)], 1), np.stack([col(tt, b, q) for q in range(3)], 1)], 1)
            R.add("bone", r, cols, np.concatenate([u, -u], 1) * w, np.full(T, g), np.full(T, -sk.LEN[k] * w))
        # multiplier priors (one row per group, counted strongly: T rows of bone data pull on them)
        for gname, gi in glob.items():
            base = p.board_mult if gname == "board" else (p.mult0 or {}).get(gname, 1.0)
            sg = p.board_sig if gname == "board" else sk.GROUP_SIG[gname]
            w = 1 / sg * np.sqrt(T / 8.0)
            R.add("mult", np.array([(m[gi] - base) * w]), np.array([[0]]), np.array([[0.0]]), np.array([gi]), np.array([w]))
        # one camera cannot tell a small near person from a big far one: fix standing height at 1.78 m
        hg = {"thigh": sk.THIGH, "shank": sk.SHANK, "trunk": sk.PEL_SPI + sk.SPI_NECK, "headlen": sk.NECK_HEAD + sk.HEAD_TOP}
        tot_h = sum(hg.values())
        w = 1 / 0.002
        gi_ = np.array([glob[k] for k in hg])
        R.add("height", np.array([sum((m[glob[k]] - 1) * v for k, v in hg.items()) * w]), np.zeros((1, 1), int), np.zeros((1, 1)))
        R.gr.append((np.full(len(hg), R.n - 1), gi_, np.array([v * w for v in hg.values()])))
        # --- depth prior
        pel = J["pelvis"]
        fin = np.isfinite(p.zprior)
        tj = np.argwhere(fin)
        t_, j_ = tj[:, 0], tj[:, 1]
        q = j_ != pel
        t_, j_ = t_[q], j_[q]
        d = ((X[t_, j_] - X[t_, pel]) * ur[t_]).sum(1) - p.zprior[t_, j_]
        w = 1 / p.zsig * cauchy(d / p.zsig, 2.0)
        cols = np.concatenate([np.stack([col(t_, j_, k) for k in range(3)], 1), np.stack([col(t_, pel, k) for k in range(3)], 1)], 1)
        R.add("zroot", d * w, cols, np.concatenate([ur[t_], -ur[t_]], 1) * w[:, None])
        for k, (a, b) in enumerate(sk.BONES):
            ok = fin[:, a] & fin[:, b]
            if not ok.any():
                continue
            t_ = tt[ok]
            d = ((X[t_, a] - X[t_, b]) * ur[t_]).sum(1) - (p.zprior[t_, a] - p.zprior[t_, b])
            zb = p.zsig * 1.1
            w = 1 / zb * cauchy(d / zb, 2.0)
            cols = np.concatenate([np.stack([col(t_, a, q) for q in range(3)], 1), np.stack([col(t_, b, q) for q in range(3)], 1)], 1)
            R.add("zbone", d * w, cols, np.concatenate([ur[t_], -ur[t_]], 1) * w[:, None])
        # --- smoothness about the pelvis (and of the pelvis itself for a static camera, or its depth for a moving one)
        if T > 2:
            t_ = tt[1:-1]
            lw = loose[1:-1]
            for j in range(NJ):
                if j == pel:
                    continue
                w = dt * dt * ACC[sk.NAMES[j]] * lw
                e = X[:, j] - X[:, pel]
                a = e[2:] - 2 * e[1:-1] + e[:-2]
                for k in range(3):
                    cols = np.stack([col(t_ - 1, j, k), col(t_, j, k), col(t_ + 1, j, k), col(t_ - 1, pel, k), col(t_, pel, k), col(t_ + 1, pel, k)], 1)
                    vals = np.tile(np.array([1., -2, 1, -1, 2, -1]), (T - 2, 1)) / w[:, None]
                    R.add("acc", a[:, k] / w, cols, vals)
            a = X[2:, pel] - 2 * X[1:-1, pel] + X[:-2, pel]
            if p.static:
                # remove nothing: gravity (9.8) is inside the allowance
                for k in range(3):
                    w = dt * dt * (14.0) * lw
                    R.add("acc", a[:, k] / w, np.stack([col(t_ - 1, pel, k), col(t_, pel, k), col(t_ + 1, pel, k)], 1), np.tile(np.array([1., -2, 1]), (T - 2, 1)) / w[:, None])
            w = np.full(T - 2, dt * dt * 5.0)
            r = (a * ur[1:-1]).sum(1) / w
            cols = np.concatenate([np.stack([col(t_ + o, pel, k) for k in range(3)], 1) for o in (-1, 0, 1)], 1)
            vals = np.concatenate([ur[1:-1], -2 * ur[1:-1], ur[1:-1]], 1) / w[:, None]
            R.add("accz", r, cols, vals)
        # --- board
        a_, n_, l_, D_ = deck_frame(p, X)
        nb, tb = J["nose_b"], J["tail_b"]
        lev = p.rolling if p.level is None else p.rolling | p.level
        if hot and lev.any():
            t_ = tt[lev]
            u = (up if p.deck_up is None else p.deck_up)[t_]
            w = 1 / 0.012
            r = ((X[t_, nb] - X[t_, tb]) * u).sum(1) * w
            cols = np.concatenate([np.stack([col(t_, nb, k) for k in range(3)], 1), np.stack([col(t_, tb, k) for k in range(3)], 1)], 1)
            R.add("level", r, cols, np.concatenate([u, -u], 1) * w)
            if p.static and p.rolling.any():
                t_ = tt[p.rolling]
                u = (up if p.deck_up is None else p.deck_up)[t_]
                cols = np.concatenate([np.stack([col(t_, nb, k) for k in range(3)], 1), np.stack([col(t_, tb, k) for k in range(3)], 1)], 1)
                w = 1 / 0.02
                r = ((X[t_, nb] + X[t_, tb]) / 2 * u).sum(1) * w - m[ycol] * w
                R.add("ground", r, cols, np.concatenate([u, u], 1) / 2 * w, np.full(len(t_), ycol), np.full(len(t_), -w))
        # the board keeps pointing the way it was rolling, unless it is being spun
        if hot and p.yaw_lock is not None and (p.rolling.any() or p.psi is not None) and (p.yaw_lock > 0).any():
            xc = np.array([1.0, 0, 0])
            e1 = unit(xc - (up @ xc)[:, None] * up)
            e3 = np.cross(e1, up)
            if p.psi is not None:
                psi = p.psi
            else:
                seen = p.rolling & (np.minimum(p.conf[:, nb], p.conf[:, tb]) > 0.12)
                ri = np.where(seen if seen.any() else p.rolling)[0]
                ps = np.unwrap(np.arctan2((a_[ri] * e3[ri]).sum(1), (a_[ri] * e1[ri]).sum(1)))
                psi = np.interp(tt, ri, ps)
                psi = gaussian_filter1d(psi, 3.0, mode="nearest") if T > 5 else psi
            zw = -np.sin(psi)[:, None] * e1 + np.cos(psi)[:, None] * e3
            ok = p.yaw_lock > 0
            t_ = tt[ok]
            d = ((X[t_, nb] - X[t_, tb]) * zw[t_]).sum(1)
            w = p.yaw_lock[ok] / 0.12 * cauchy(d / 0.12, 3.0)
            cols = np.concatenate([np.stack([col(t_, nb, k) for k in range(3)], 1), np.stack([col(t_, tb, k) for k in range(3)], 1)], 1)
            R.add("yaw", d * w, cols, np.concatenate([zw[t_], -zw[t_]], 1) * w[:, None])
            if p.psi is not None:
                xw = np.cos(psi)[:, None] * e1 + np.sin(psi)[:, None] * e3
                d = ((X[t_, nb] - X[t_, tb]) * xw[t_]).sum(1) - 0.3
                bad = d < 0
                if bad.any():
                    t2 = t_[bad]
                    w = p.yaw_lock[t2] / 0.1
                    cols = np.concatenate([np.stack([col(t2, nb, k) for k in range(3)], 1), np.stack([col(t2, tb, k) for k in range(3)], 1)], 1)
                    R.add("yaw", d[bad] * w, cols, np.concatenate([xw[t2], -xw[t2]], 1) * w[:, None])
        # in the air with no foot on it nothing says how far away the board is: it stays below the rider, give or take 10 cm
        off = ~p.contact.any(1)
        if hot and off.any() and not off.all():
            t_ = tt[off]
            h = unit(ur[t_] - (ur[t_] * up[t_]).sum(1)[:, None] * up[t_])
            la, ra = J["lank"], J["rank"]
            w = 1 / 0.10
            r = ((X[t_, nb] + X[t_, tb] - X[t_, la] - X[t_, ra]) / 2 * h).sum(1) * w
            cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (nb, tb, la, ra)], 1)
            R.add("under", r, cols, np.concatenate([h, h, -h, -h], 1) / 2 * w)
        # --- feet on deck
        if hot:
            for fi, s in enumerate("lr"):
                on = p.contact[:, fi]
                if on.any():
                    for part, h in (("heel", sk.HEEL_H), ("toe", sk.TOE_H)):
                        ok = on & flat[:, fi]
                        # the ball of the foot stays down even when the heel lifts
                        ok = on if part == "toe" else ok
                        t_ = tt[ok]
                        if len(t_) == 0:
                            continue
                        j = J[s + part]
                        xb = ((X[t_, j] - D_[t_]) * a_[t_]).sum(1)
                        d = ((X[t_, j] - D_[t_]) * n_[t_]).sum(1) - h + sk.deck_drop(xb, sk.BOARD_L * m[glob["board"]])
                        # heels come up off the deck in a set-up; they may not go into it
                        sg = np.full(len(d), 0.010) if part == "toe" else np.where(d < 0, 0.015, 0.06)
                        w = 1 / sg * cauchy(d / sg, 4.0 if part == "toe" else 2.0)
                        cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (j, nb, tb)], 1)
                        R.add("deck", d * w, cols, np.concatenate([n_[t_], -n_[t_] / 2, -n_[t_] / 2], 1) * w[:, None])
                    t_ = tt[on]
                    h_, o_ = J[s + "heel"], J[s + "toe"]
                    mid = (X[t_, h_] + X[t_, o_]) / 2
                    d = ((mid - D_[t_]) * l_[t_]).sum(1)
                    w = 1 / 0.04 * cauchy(d / 0.04, 3.0)
                    cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (h_, o_, nb, tb)], 1)
                    R.add("centre", d * w, cols, np.concatenate([l_[t_] / 2, l_[t_] / 2, -l_[t_] / 2, -l_[t_] / 2], 1) * w[:, None])
                    # no slip along and across the deck between neighbouring frames in contact
                    still = on if p.slide is None else on & ~p.slide[:, fi]
                    t_ = tt[:-1][still[:-1] & still[1:]]
                    for j in (h_, o_) if len(t_) else ():
                        for ax in (a_, l_):
                            q0 = ((X[t_, j] - D_[t_]) * ax[t_]).sum(1)
                            q1 = ((X[t_ + 1, j] - D_[t_ + 1]) * ax[t_ + 1]).sum(1)
                            d = q1 - q0
                            w = 1 / 0.012 * cauchy(d / 0.012, 3.0)
                            A0, A1 = ax[t_], ax[t_ + 1]
                            cols = np.concatenate([np.stack([col(t_ + o, q, k) for k in range(3)], 1) for o in (0, 1) for q in (j, nb, tb)], 1)
                            vals = np.concatenate([-A0, A0 / 2, A0 / 2, A1, -A1 / 2, -A1 / 2], 1) * w[:, None]
                            R.add("slip", d * w, cols, vals)
                # a hand holding an edge of the board
                if p.grip is not None and (p.grip[:, fi] != 0).any():
                    t_ = tt[p.grip[:, fi] != 0]
                    j = J[s + "hand"]
                    for ax, at in ((l_, p.grip[t_, fi] * 0.10), (n_, 0.0)):
                        d = ((X[t_, j] - D_[t_]) * ax[t_]).sum(1) - at
                        w = 1 / 0.02 * cauchy(d / 0.02, 10.0)
                        cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (j, nb, tb)], 1)
                        R.add("grip", d * w, cols, np.concatenate([ax[t_], -ax[t_] / 2, -ax[t_] / 2], 1) * w[:, None])
                # knees bend towards the toes (and towards the front of the pelvis)
                h_, k_, a2, o_, e_ = J[s + "hip"], J[s + "kne"], J[s + "ank"], J[s + "toe"], J[s + "heel"]
                foot = unit(X[:, o_] - X[:, e_])
                # forward of the pelvis on the level: left hip direction x up (the trunk may be folded flat, so it is not used)
                pf = unit(np.cross(X[:, J["lhip"]] - X[:, J["rhip"]], up))
                fw = unit(0.4 * foot + 0.6 * pf)
                d = ((X[:, k_] - 0.5 * (X[:, h_] + X[:, a2])) * fw).sum(1) - 0.01
                bad = d < 0
                if bad.any():
                    t_ = tt[bad]
                    w = p.knee_w / 0.03 * cauchy(d[bad] / 0.03, 3.0 * p.knee_w)[:, None]
                    cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (k_, h_, a2)], 1)
                    R.add("knee", d[bad] * w[:, 0], cols, np.concatenate([fw[t_], -fw[t_] / 2, -fw[t_] / 2], 1) * w)
                # toes point the way the knee bends (or the way the pelvis faces when the leg is straight)
                kb = X[:, k_] - 0.5 * (X[:, h_] + X[:, a2])
                kb = kb - (kb * up).sum(1, keepdims=True) * up
                kl = np.linalg.norm(kb, axis=1, keepdims=True)
                td = unit(kb + pf * np.maximum(0.10 - kl, 0.02))
                L = sk.LEN[sk.BONES.index((e_, o_))] if (e_, o_) in sk.BONES else 0.21
                d = ((X[:, o_] - X[:, e_]) * td).sum(1) - 0.35 * L
                bad = d < 0
                if bad.any():
                    t_ = tt[bad]
                    w = 1 / 0.04 * cauchy(d[bad] / 0.04, 4.0)[:, None]
                    cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (o_, e_)], 1)
                    R.add("toedir", d[bad] * w[:, 0], cols, np.concatenate([td[t_], -td[t_]], 1) * w)
                # foot flat on the ground when pushing
                if p.ground_foot is not None and p.ground_foot[:, fi].any():
                    t_ = tt[p.ground_foot[:, fi]]
                    u = up[t_]
                    for part, h in (("toe", sk.TOE_H), ("heel", sk.HEEL_H)):
                        j = J[s + part]
                        d = ((X[t_, j] - D_[t_]) * u).sum(1) - h + (sk.DECK_H + sk.DROP) * m[glob["board"]]
                        sg = 0.015 if part == "toe" else 0.05
                        w = 1 / sg * cauchy(d / sg, 3.0)
                        cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in (j, nb, tb)], 1)
                        R.add("gfoot", d * w, cols, np.concatenate([u, -u / 2, -u / 2], 1) * w[:, None])
            # balance
            bal = p.rolling.astype(float) if p.balance is None else p.balance
            if (bal > 0).any():
                t_ = tt[bal > 0]
                com = (X[t_][:, com_j] * com_w[None, :, None]).sum(1)
                cols = np.concatenate([np.stack([col(t_, q, k) for k in range(3)], 1) for q in list(com_j) + [nb, tb]], 1)
                # the lifters tip the whole body towards or away from the camera by 10 degrees or so; a rider cannot be
                # that far off balance, so across the board this is held tighter than the depth prior
                for ax, sg in ((l_, 0.045), (a_, 0.13)):
                    d = ((com - D_[t_]) * ax[t_]).sum(1)
                    w = bal[t_] / sg * cauchy(d / sg, 5.0)
                    vals = np.concatenate([ax[t_] * cw for cw in com_w] + [-ax[t_] / 2, -ax[t_] / 2], 1) * w[:, None]
                    R.add("balance", d * w, cols, vals)
        # ground height column needs a weak prior so the system is never singular
        R.add("y0", np.array([0.0]), np.array([[0]]), np.array([[0.0]]), np.array([ycol]), np.array([1e-3]))
        dx, dg = R.solve(lam, bw)
        step = dx.reshape(T, NJ, 3)
        # the whole body may move freely towards or away from the camera; single joints are held back (short bones overshoot)
        mean = np.median(step, axis=1, keepdims=True)
        rel = step - mean
        sn = np.linalg.norm(rel, axis=2, keepdims=True)
        mx = np.linalg.norm(step, axis=2).max()
        lim = 0.30 if it < 24 else 0.10 if it < 34 else 0.04 if it < 50 else 0.02
        mean = mean * np.minimum(1.0, 0.8 / np.maximum(np.linalg.norm(mean, axis=2, keepdims=True), 1e-9))
        X = X + mean + rel * np.minimum(1.0, lim / np.maximum(sn, 1e-9))
        m = m + np.clip(dg, -0.1, 0.1)
        tot = sum(R.cost.values())
        cost_hist.append(tot)
        lam = 30.0 if it > 20 else 1.0
        if verbose and (it % 10 == 0 or it == iters - 1):
            print(it, round(tot), {k_: round(v) for k_, v in R.cost.items()}, "step", round(mx, 4))
        if it > 35 and mx < 2e-4:
            break
    return dict(X=X, mult={g: float(m[i]) for g, i in glob.items()}, y0=float(m[ycol]), cost=R.cost, hist=cost_hist, s0=s0, ray=ur, normal=deck_frame(p, X)[1])
