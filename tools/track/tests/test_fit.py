#!/usr/bin/env python3
"""Tests for the 3D fit, written before fit.py.

A made-up skater rolls, crouches, ollies and lands. We project him through a known camera, add the kind of
errors the real detectors make, and ask the fit to give the motion back.

  .venv/bin/python -I tools/track/tests/test_fit.py
"""
import os
import sys
import unittest
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import numpy as np
import skeleton as sk


def synth(T=60, fps=24.0, seed=0, psi_deg=20.0, pitch_deg=10.0, f=900.0, dist=5.0, noise_px=2.0, depth_noise=0.08):
    """Ground truth in world axes (X travel, Y up, Z rider's right), plus what the camera would see."""
    rng = np.random.default_rng(seed)
    t = np.arange(T) / fps
    # hip height over the deck: stand, crouch, extend, tuck in the air, land, stand
    key_t = np.array([0, 14, 22, 27, 29, 33, 37, 41, 50, 60]) / 24.0
    key_h = np.array([.86, .82, .52, .86, .88, .55, .70, .80, .58, .80])
    from scipy.interpolate import PchipInterpolator
    hip = PchipInterpolator(key_t, key_h)(t)
    bh = np.where((t > 29 / 24) & (t < 41 / 24), 0.40 * 4 * (t - 29 / 24) * (41 / 24 - t) / (12 / 24) ** 2, 0.0)
    pitch = np.interp(t, np.array([28, 29, 31, 35, 37, 41]) / 24.0, np.radians([0, 25, 40, 5, 0, 0]))
    pitch[(t <= 28 / 24)] = 0
    speed = 3.0
    X = np.zeros((T, sk.NJ, 3))
    for i in range(T):
        D = np.array([speed * t[i], 0.11 + bh[i], 0.0])
        ax = np.array([np.cos(pitch[i]), np.sin(pitch[i]), 0])
        n = np.array([-np.sin(pitch[i]), np.cos(pitch[i]), 0])
        yaw = np.radians(60 + 10 * np.sin(2 * t[i]))                 # shoulders open towards travel a little
        lean = np.radians(15 + 25 * (0.86 - hip[i]) / 0.34)
        X[i] = sk.make_pose(D, ax, n, hip[i], lean, yaw, arm=0.5 + 0.3 * np.sin(3 * t[i]))
    # camera: looks at the skater's chest side (camera sits on +Z side), pitched down
    ps, pt = np.radians(psi_deg), np.radians(pitch_deg)
    # world -> camera: rows are camera axes (x right, y down, z forward) in world coordinates
    fwd0 = np.array([np.sin(ps), 0, -np.cos(ps)])                    # looks towards -Z (rider's back side is away)
    right = np.array([np.cos(ps), 0, np.sin(ps)])
    up = np.array([0, 1.0, 0])
    fwd = np.cos(pt) * fwd0 - np.sin(pt) * up
    down = np.cross(fwd, right)
    R = np.stack([right, down, fwd])
    C = np.array([speed * t.mean(), 1.0, 0]) - fwd * dist
    Xc = (X - C) @ R.T
    uv = np.stack([f * Xc[..., 0] / Xc[..., 2] + 640, f * Xc[..., 1] / Xc[..., 2] + 360], -1)
    obs = uv + rng.normal(0, noise_px, uv.shape)
    bad = rng.random(uv.shape[:2]) < 0.02
    obs[bad] += rng.normal(0, 60, (bad.sum(), 2))
    conf = np.where(bad, 0.5, 0.85)
    g = R @ np.array([0, -1.0, 0])
    # relative depth with smooth errors, as a lifter would give
    ray = Xc[:, sk.J["pelvis"]] / np.linalg.norm(Xc[:, sk.J["pelvis"]], axis=1, keepdims=True)
    z = ((Xc - Xc[:, [sk.J["pelvis"]]]) * ray[:, None]).sum(-1)          # depth along the line of sight
    err = rng.normal(0, depth_noise, z.shape)
    from scipy.ndimage import gaussian_filter1d
    err = gaussian_filter1d(err, 3, axis=0) * 3.2
    return dict(X=X, Xc=Xc, R=R, C=C, uv=uv, obs=obs, conf=conf, g=np.repeat(g[None], T, 0), zrel=z * 0.9 + err,
                t=t, fps=fps, f=f, cxy=(640, 360), pitch=pitch, bh=bh)


class TestSkeleton(unittest.TestCase):
    def test_standard_height(self):
        self.assertAlmostEqual(sk.standing_height(), 1.78, delta=0.02)

    def test_bones_in_make_pose(self):
        d = synth(T=10)
        L = sk.bone_lengths(d["X"])
        for k, (a, b) in enumerate(sk.BONES):
            self.assertLess(np.abs(L[:, k] - sk.LEN[k]).max(), 0.02, f"{a}-{b}")


class TestFit(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        import fit
        cls.fit = fit
        d = synth()
        cls.d = d
        T = len(d["t"])
        contact = np.zeros((T, 2), bool)
        air = (d["bh"] > 0) | (d["pitch"] > 0.02)
        contact[:] = ~air[:, None]
        p = fit.Problem(obs=d["obs"], conf=d["conf"], f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"],
                        zprior=d["zrel"], rolling=~air, contact=contact, static=True)
        cls.p = p
        cls.r = fit.solve(p)

    def err(self, X):
        d = self.d
        Xc = d["Xc"]
        a = X - X[:, [sk.J["pelvis"]]]
        b = Xc - Xc[:, [sk.J["pelvis"]]]
        s = (b * a).sum() / (a * a).sum()          # overall size is arbitrary for one camera
        return np.linalg.norm(a * s - b, axis=-1)

    def test_accuracy(self):
        e = self.err(self.r["X"])[:, sk.BODY]
        self.assertLess(e.mean(), 0.045)
        self.assertLess(np.percentile(e, 95), 0.11)

    def test_better_than_prior(self):
        """The fit must beat simply using the lifter's depth."""
        d = self.d
        ray = np.stack([(d["obs"][..., 0] - 640) / d["f"], (d["obs"][..., 1] - 360) / d["f"], np.ones(d["obs"].shape[:2])], -1)
        Z0 = d["Xc"][:, [sk.J["pelvis"]], 2]
        naive = ray * (Z0 + d["zrel"])[..., None]
        self.assertLess(self.err(self.r["X"])[:, sk.BODY].mean(), 0.75 * self.err(naive)[:, sk.BODY].mean())

    def test_bones_constant(self):
        # only distances that are a single bone in a real body; the trunk and shoulder girdle are meant to flex
        L = sk.bone_lengths(self.r["X"])[:, sk.RIGID]
        self.assertLess(L.std(0).max(), 0.006)

    def test_reprojection(self):
        X = self.r["X"]
        uv = np.stack([self.d["f"] * X[..., 0] / X[..., 2] + 640, self.d["f"] * X[..., 1] / X[..., 2] + 360], -1)
        e = np.linalg.norm(uv - self.d["uv"], axis=-1)[:, sk.BODY]
        self.assertLess(np.median(e), 3.0)

    def test_board(self):
        N, Tt = self.r["X"][:, sk.J["nose_b"]], self.r["X"][:, sk.J["tail_b"]]
        ax = (N - Tt) / np.linalg.norm(N - Tt, axis=1, keepdims=True)
        up = -self.d["g"]
        pit = np.degrees(np.arcsin((ax * up).sum(1)))
        self.assertLess(np.abs(pit - np.degrees(self.d["pitch"])).mean(), 4.0)

    def test_travel_direction(self):
        r = self.r
        N, Tt = r["X"][:, sk.J["nose_b"]], r["X"][:, sk.J["tail_b"]]
        ax = (N - Tt)[~(self.d["pitch"] > 0.02)]
        ax = ax.mean(0) / np.linalg.norm(ax.mean(0))
        true = self.d["R"] @ np.array([1.0, 0, 0])
        self.assertGreater(ax @ true, np.cos(np.radians(10)))

    def test_pop_not_blunted(self):
        """Upward speed of the hips through the pop is kept to within 12%."""
        j = sk.J["pelvis"]
        up = -self.d["g"][0]
        v = np.gradient(self.r["X"][:, j] @ up, 1 / self.d["fps"]) * self.scale()
        v0 = np.gradient(self.d["Xc"][:, j] @ up, 1 / self.d["fps"])
        self.assertLess(abs(v[20:34].max() / v0[20:34].max() - 1), 0.12)

    def scale(self):
        a = self.r["X"] - self.r["X"][:, [sk.J["pelvis"]]]
        b = self.d["Xc"] - self.d["Xc"][:, [sk.J["pelvis"]]]
        return (b * a).sum() / (a * a).sum()


class TestEndOnBoard(unittest.TestCase):
    """Seen nearly along the board, which end is nearer must come from the feet (the detectors give no depth for the board)."""

    def run_one(self, psi, use_psi=False):
        import fit
        d = synth(psi_deg=psi, seed=3)
        T = len(d["t"])
        air = (d["bh"] > 0) | (d["pitch"] > 0.02)
        contact = np.repeat(~air[:, None], 2, 1)
        z = d["zrel"].copy()
        z[:, [sk.J["nose_b"], sk.J["tail_b"]]] = np.nan
        up = -d["g"]
        e1 = np.array([1.0, 0, 0]) - up[:, :1] * up
        e1 /= np.linalg.norm(e1, axis=1, keepdims=True)
        e3 = np.cross(e1, up)
        ax = d["Xc"][:, sk.J["nose_b"]] - d["Xc"][:, sk.J["tail_b"]]
        true = np.arctan2((ax * e3).sum(1), (ax * e1).sum(1))
        p = fit.Problem(obs=d["obs"], conf=d["conf"], f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"], zprior=z,
                        rolling=~air, contact=contact, static=False, psi=np.full(T, true[0]) if use_psi else None,
                        yaw_lock=np.full(T, 0.7) if use_psi else None)
        X = fit.solve(p)["X"]
        a = X[:, sk.J["nose_b"]] - X[:, sk.J["tail_b"]]
        got = np.arctan2((a * e3).sum(1), (a * e1).sum(1))
        e = np.degrees(np.abs((got - true + np.pi) % (2 * np.pi) - np.pi))
        return e[~air]

    def test_towards(self):
        self.assertLess(np.percentile(self.run_one(-65), 90), 25)

    def test_away(self):
        self.assertLess(np.percentile(self.run_one(65), 90), 25)

    def test_towards_known_travel(self):
        self.assertLess(np.percentile(self.run_one(-65, True), 90), 12)


class TestBoardInTheAir(unittest.TestCase):
    """Ten pictures a second and no foot on the board while it flips: nothing measures how far from the camera it is, but it stays below the rider."""

    def run_one(self, seed):
        import fit
        d = synth(T=25, fps=10.0, psi_deg=35, seed=seed)
        T = len(d["t"])
        air = (d["bh"] > 0) | (d["pitch"] > 0.02)
        z = d["zrel"].copy()
        z[:, [sk.J["nose_b"], sk.J["tail_b"]]] = np.nan
        conf = d["conf"].copy()
        obs = d["obs"].copy()
        conf[air, sk.J["tail_b"]] = conf[air, sk.J["nose_b"]] = 0        # nobody saw it
        for k in ("lank", "rank", "lheel", "rheel", "ltoe", "rtoe", "lkne", "rkne"):
            z[air, sk.J[k]] -= 0.35                                     # the lifter has the legs too near the camera
        up = -d["g"]
        e1 = np.array([1.0, 0, 0]) - up[:, :1] * up
        e1 /= np.linalg.norm(e1, axis=1, keepdims=True)
        ax = d["Xc"][:, sk.J["nose_b"]] - d["Xc"][:, sk.J["tail_b"]]
        true = np.arctan2((ax * np.cross(e1, up)).sum(1), (ax * e1).sum(1))
        p = fit.Problem(obs=obs, conf=conf, f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"], zprior=z, rolling=~air,
                        contact=np.repeat(~air[:, None], 2, 1), static=False, psi=np.full(T, true[0]), yaw_lock=np.full(T, 0.3))
        X = fit.solve(p)["X"]
        mid = (X[:, sk.J["nose_b"]] + X[:, sk.J["tail_b"]]) / 2 - (X[:, sk.J["lank"]] + X[:, sk.J["rank"]]) / 2
        ray = X[:, sk.J["pelvis"]] / np.linalg.norm(X[:, sk.J["pelvis"]], axis=1, keepdims=True)
        h = ray - (ray * up).sum(1)[:, None] * up
        h /= np.linalg.norm(h, axis=1, keepdims=True)
        return np.abs((mid * h).sum(1))[air]

    def test_stays_below_the_rider(self):
        for seed in (11, 12, 13):
            self.assertLess(self.run_one(seed).max(), 0.10)


class TestTilt(unittest.TestCase):
    """On a wall or in the air the deck is not near vertical: its normal follows the line from the feet to the body."""

    def test_wall(self):
        import fit
        d = synth(psi_deg=20, seed=5)
        T = len(d["t"])
        roll = np.radians(50)                                 # tip the whole skater over sideways, as when carving across a wall
        c, n = np.cos(roll), np.sin(roll)
        Rx = np.array([[1, 0, 0], [0, c, -n], [0, n, c]])
        X = (d["X"] - [0, 0.11, 0]) @ Rx.T + [0, 1.0, 0]
        Xc = (X - d["C"]) @ d["R"].T
        uv = np.stack([d["f"] * Xc[..., 0] / Xc[..., 2] + 640, d["f"] * Xc[..., 1] / Xc[..., 2] + 360], -1)
        ray = Xc[:, sk.J["pelvis"]] / np.linalg.norm(Xc[:, sk.J["pelvis"]], axis=1, keepdims=True)
        z = ((Xc - Xc[:, [sk.J["pelvis"]]]) * ray[:, None]).sum(-1)
        z[:, [sk.J["nose_b"], sk.J["tail_b"]]] = np.nan
        air = (d["bh"] > 0) | (d["pitch"] > 0.02)
        p = fit.Problem(obs=uv, conf=d["conf"] * 0 + .85, f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"], zprior=z,
                        rolling=np.zeros(T, bool), contact=np.repeat(~air[:, None], 2, 1), static=False, tilt=np.ones(T))
        r = fit.solve(p)
        nrm = r["normal"]
        true = d["R"] @ (Rx @ np.array([0, 1.0, 0]))
        e = np.degrees(np.arccos(np.clip((nrm * true).sum(1), -1, 1)))[~air]
        self.assertLess(np.percentile(e, 90), 30)

    def test_no_board(self):
        """A bail: the board is out of the picture. The body must still come back and the board must not upset anything."""
        import fit
        d = synth(seed=6)
        T = len(d["t"])
        conf = d["conf"].copy()
        conf[:, [sk.J["nose_b"], sk.J["tail_b"]]] = 0
        z = d["zrel"].copy()
        z[:, [sk.J["nose_b"], sk.J["tail_b"]]] = np.nan
        p = fit.Problem(obs=d["obs"], conf=conf, f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"], zprior=z,
                        rolling=np.zeros(T, bool), contact=np.zeros((T, 2), bool), static=False)
        X = fit.solve(p)["X"]
        a = X - X[:, [sk.J["pelvis"]]]
        b = d["Xc"] - d["Xc"][:, [sk.J["pelvis"]]]
        k = [j for j in sk.BODY]
        s = (b[:, k] * a[:, k]).sum() / (a[:, k] * a[:, k]).sum()
        e = np.linalg.norm(a[:, k] * s - b[:, k], axis=-1)
        self.assertLess(e.mean(), 0.06)
        self.assertTrue(np.isfinite(X).all())


def grabbing(t):
    """A rider rolling along folded over, right hand on the right edge of his board."""
    X = np.zeros((len(t), sk.NJ, 3))
    for i in range(len(t)):
        D = np.array([3.0 * t[i], 0.11, 0.0])
        X[i] = sk.make_pose(D, np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), 0.42, np.radians(78), np.radians(70))
        edge = D + np.array([-0.08, sk.DROP, 0.10])
        sh = X[i, sk.J["rsho"]]
        lens = [np.linalg.norm(X[i, sk.J[a]] - X[i, sk.J[b]]) for a, b in (("rsho", "relb"), ("relb", "rwri"), ("rwri", "rhand"))]
        a, b, v = lens[0], lens[1] + lens[2], edge - sh
        r = np.linalg.norm(v)
        assert r < a + b, "the edge is out of reach: the test is wrong"
        c = (a * a + r * r - b * b) / (2 * a * r)
        out = np.array([-1.0, 0.5, 0.3])
        out = out - (out @ v) * v / r ** 2
        el = sh + v / r * a * c + out / np.linalg.norm(out) * a * np.sqrt(1 - c * c)
        X[i, sk.J["relb"]], X[i, sk.J["rwri"]], X[i, sk.J["rhand"]] = el, el + (edge - el) * lens[1] / b, edge
    return X


class TestGrip(unittest.TestCase):
    """A rider folded over with a hand on the edge of his board. The detectors see the arm, the lifter puts the hand 25 cm too far away.
    Told which edge the hand is on, the fit puts it there (and so nearer to the truth)."""

    def setUp(self):
        d = synth(T=24, psi_deg=25, seed=11)
        T = len(d["t"])
        X = grabbing(d["t"])
        Xc = (X - d["C"]) @ d["R"].T
        uv = np.stack([d["f"] * Xc[..., 0] / Xc[..., 2] + 640, d["f"] * Xc[..., 1] / Xc[..., 2] + 360], -1)
        ray = Xc[:, sk.J["pelvis"]] / np.linalg.norm(Xc[:, sk.J["pelvis"]], axis=1, keepdims=True)
        z = ((Xc - Xc[:, [sk.J["pelvis"]]]) * ray[:, None]).sum(-1)
        for k, e in (("relb", .12), ("rwri", .22), ("rhand", .25)):
            z[:, sk.J[k]] += e
        z[:, [sk.J["nose_b"], sk.J["tail_b"]]] = np.nan
        conf = d["conf"] * 0 + .85
        conf[:, [sk.J[k] for k in ("relb", "rwri", "rhand")]] = .3                # half hidden, as a grabbing hand is
        self.d, self.T, self.Xc, self.uv, self.z, self.conf = d, T, Xc, uv, z, conf

    def solve(self, side):
        import fit
        d, T = self.d, self.T
        grip = None
        if side:
            grip = np.zeros((T, 2))
            grip[6:18, 1] = side
        p = fit.Problem(obs=self.uv, conf=self.conf, f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"], zprior=self.z,
                        rolling=np.ones(T, bool), contact=np.ones((T, 2), bool), static=True, grip=grip)
        r = fit.solve(p)
        X, m = r["X"][6:18], self.Xc[6:18]
        a, n, l, D = fit.deck_frame(p, r["X"])
        q = r["X"][:, sk.J["rhand"]] - D
        off = np.hypot((q * l).sum(1) - 0.10, (q * n).sum(1))[6:18]
        A, B = X - X[:, [sk.J["pelvis"]]], m - m[:, [sk.J["pelvis"]]]
        s = (B[:, sk.BODY] * A[:, sk.BODY]).sum() / (A[:, sk.BODY] ** 2).sum()
        e = np.linalg.norm(A[:, sk.J["rhand"]] * s - B[:, sk.J["rhand"]], axis=1)
        return off, e

    def test_hand_on_the_edge(self):
        off0, e0 = self.solve(0)
        off1, e1 = self.solve(1)
        self.assertGreater(off0.mean(), 0.10, "without being told the fit already has the hand there: the test proves nothing")
        self.assertLess(off1.max(), 0.06)
        self.assertLess(e1.mean(), 0.6 * e0.mean())

    def test_wrong_edge_is_the_other_one(self):
        """+1 is the edge on the right of nose-to-tail travel, -1 the left one."""
        off, _ = self.solve(-1)
        self.assertGreater(off.mean(), 0.05)


class TestKneeWeight(unittest.TestCase):
    """The lifter says both knees bend backwards (towards the heels). The plain knee rule leaves some 30 cm the wrong way; a heavier
    one brings every knee to straight or forwards. (First written as "97 % of knees no more than 2 cm behind the line", a guess: with
    the depth against it the rule, whose width is 3 cm, can only bring a leg to straight give or take that width, hence 6 cm.)"""

    def run_one(self, w, seed):
        import fit
        d = synth(T=24, psi_deg=10, seed=seed)
        T = len(d["t"])
        z = d["zrel"].copy()
        for k, a, b in (("rkne", "rhip", "rank"), ("lkne", "lhip", "lank")):
            chord = (z[:, sk.J[a]] + z[:, sk.J[b]]) / 2
            z[:, sk.J[k]] = 2 * chord - z[:, sk.J[k]]
        p = fit.Problem(obs=d["obs"], conf=d["conf"], f=np.full(T, d["f"]), cxy=np.array(d["cxy"]), g=d["g"], fps=d["fps"], zprior=z,
                        rolling=np.ones(T, bool), contact=np.ones((T, 2), bool), static=True, knee_w=w)
        X = fit.solve(p)["X"]
        ahead = []
        for s in "lr":
            mid = (X[:, sk.J[s + "hip"]] + X[:, sk.J[s + "ank"]]) / 2
            toe = X[:, sk.J[s + "toe"]] - X[:, sk.J[s + "heel"]]
            ahead.append(((X[:, sk.J[s + "kne"]] - mid) * toe).sum(1) / np.linalg.norm(toe, axis=1))
        return np.array(ahead)

    def test_knees_do_not_bend_backwards(self):
        for seed in (7, 8, 9):
            self.assertGreater(self.run_one(3.0, seed).min(), -0.06)
        self.assertLess(min(self.run_one(1.0, s).min() for s in (8, 9)), -0.2)


class TestReadingHelpers(unittest.TestCase):
    def test_flip_depth(self):
        """A joint's depth is mirrored about the line between its two neighbours, in the frames asked for and nowhere else."""
        import build
        zp = np.full((3, sk.NJ), np.nan)
        zp[:, sk.J["rhip"]], zp[:, sk.J["rank"]], zp[:, sk.J["rkne"]] = 0.1, 0.3, 0.5
        build.flip_depth(zp, "rkne", np.array([False, True, False]))
        np.testing.assert_allclose(zp[:, sk.J["rkne"]], [0.5, -0.1, 0.5])

    def test_balance_without_levelling(self):
        """`bal`: on a sloping ledge the body is balanced over a board that is not level."""
        import build
        ns = [10, 11, 12, 13]
        w = build.balance_weights(ns, np.array([True, False, False, False]), dict(bal=[(12, 12)], balance=2.0))
        np.testing.assert_allclose(w, [2, 0, 2, 0])
        w = build.balance_weights(ns, np.zeros(4, bool), dict(level=[(13, 13)]))
        np.testing.assert_allclose(w, [0, 0, 0, 1])

    def test_heading_with_half_turns(self):
        """`turn` adds the half turns of a 180 (picture degrees, clockwise from above) to the line of travel for the board alone."""
        import build
        ns = [0, 4, 5, 6, 10]
        self.assertIsNone(build.heading(ns, dict(turn={0: 0, 1: 180})))
        np.testing.assert_allclose(np.degrees(build.heading(ns, dict(travel={0: 10, 10: 20}))), [10, 14, 15, 16, 20])
        np.testing.assert_allclose(np.degrees(build.heading(ns, dict(travel={0: 10, 10: 20}, turn={4: 0, 6: -180}))), [10, 14, -75, -164, -160])

    def test_box_ends(self):
        """The detector's box puts both ends of the board at one height in the picture. That is so for a board side on; with the heading known the line
        through them is laid as a board with that heading lies on the ground, and far from side on the box says nothing about the ends."""
        import build
        p = np.radians(12.0)
        g = np.array([0, np.cos(p), np.sin(p)])                          # the camera looks 12 degrees down
        up = -g
        e1 = np.array([1.0, 0, 0]) - up[0] * up
        e1 /= np.linalg.norm(e1)
        e3 = np.cross(e1, up)
        f, c, at = 1000.0, np.array([640.0, 360.0]), np.array([0.5, 0.9, 6.0])
        px = lambda q: f * q[:2] / q[2] + c
        for deg, kept in ((170, True), (192, True), (-8, True), (10, True), (130, False), (60, False), (-120, False)):
            a = np.cos(np.radians(deg)) * e1 + np.sin(np.radians(deg)) * e3
            nose, tail = px(at + 0.4 * a), px(at - 0.4 * a)
            y = (nose[1] + tail[1]) / 2
            tips, tc = np.array([[[nose[0], y], [tail[0], y]]]), np.full((1, 2), 0.4)
            T, C = build.box_ends(tips, tc, np.radians([deg]), g[None], np.array([f]), c)
            self.assertEqual(bool((C > 0).all()), kept, deg)
            if kept:
                np.testing.assert_allclose(T[0], [nose, tail], atol=1.0)
                self.assertGreater(abs(nose[1] - y), 1.5, deg)           # (and there was something to put right)
        # ends that were not taken from a box are not level and stay as they are, wherever the board points; so do ends that are switched off
        tips, tc = np.array([[[500.0, 400.0], [600.0, 420.0]]]), np.full((1, 2), 0.8)
        T, C = build.box_ends(tips, tc, np.radians([120]), g[None], np.array([f]), c)
        np.testing.assert_allclose(T, tips)
        np.testing.assert_allclose(C, tc)

    def test_heading_lock(self):
        """On the ground the wheels roll where the board points: it is held to the travel there, harder than in the air, and not at all while it is
        spun; where it skids (a revert, a slide, a crooked landing) it is held no harder than in the air."""
        import build
        ns = [0, 1, 2, 3, 4, 5]
        roll, ok = np.array([1, 1, 0, 0, 1, 1], bool), np.zeros(6, bool)
        ann = dict(lockw=0.3, spin=[(2, 2)], skid=[(4, 4)])
        np.testing.assert_allclose(build.heading_lock(ns, roll, ok, ann, np.zeros(6)), [0.3, 0.3, 0, 0.3, 0.3, 0.3])
        np.testing.assert_allclose(build.heading_lock(ns, roll, ok, dict(ann, rollw=1.0), np.zeros(6)), [1, 1, 0, 0.3, 0.3, 1])
        np.testing.assert_allclose(build.heading_lock(ns, roll, ok, dict(rollw=1.0), np.zeros(6)), [1.5, 1.5, 1.5, 1.5, 1.5, 1.5])
        # in a manual the board is tipped (so not `roll`, which lays it flat), but two wheels roll where it points all the same
        np.testing.assert_allclose(build.heading_lock(ns, roll, ok, dict(ann, rollw=1.0, manual=[(3, 3)]), np.zeros(6)), [1, 1, 0, 1, 0.3, 1])
        # no known travel: the board's own ends say where it points, where they are seen
        np.testing.assert_allclose(build.heading_lock(ns, roll, np.array([1, 0, 1, 1, 1, 1], bool), ann, None), [0, 1, 0, 1, 0, 0])

    def test_untip(self):
        """A lifter that does not know how far the camera looks down tips the whole body over. Riding, the body stands over its feet:
        `untip_angle` finds the angle from those frames (and only those), and turning the depths by it puts the centre of mass over the feet."""
        import build
        import fit
        S = synth(T=40, pitch_deg=18.0, noise_px=0.0, depth_noise=0.0)
        X, g = S["Xc"], S["g"]
        rel = X - X[:, :1]
        on = np.zeros(40, bool)
        on[2:24] = True
        tip = np.radians(14.0)
        z = rel[..., 2] - np.tan(tip) * rel[..., 1]
        z[30:] += 0.5 * rel[30:, :, 1]                                  # nonsense outside the riding frames does not count
        a = build.untip_angle(z, rel[..., :2], g, on)
        self.assertLess(abs(np.degrees(np.median(a[on])) - 14.0), 4.0)
        self.assertTrue(np.isnan(a[~on]).all())
        fixed = build.untip(z, rel[..., 1], np.full(40, np.nanmedian(a)))
        fw = np.array([0, 0, 1.0]) - (np.array([0, 0, 1.0]) @ g[0]) * g[0]
        fw /= np.linalg.norm(fw)
        R = rel.copy()
        R[..., 2] = fixed
        com = sum(R[:, sk.J[k]] * w for k, w in fit.COM_W.items())
        feet = (R[:, sk.J["lank"]] + R[:, sk.J["rank"]]) / 2
        self.assertLess(abs(np.median(((com - feet) @ fw)[on])), 0.02)
        # seen from the front, the centre of mass is wanted 5 cm ahead of the ankles, over the middle of the feet: towards the camera
        b = build.untip_angle(z, rel[..., :2], g, on, ahead=np.full(40, -0.05))
        R[..., 2] = build.untip(z, rel[..., 1], np.full(40, np.nanmedian(b)))
        com = sum(R[:, sk.J[k]] * w for k, w in fit.COM_W.items())
        self.assertAlmostEqual(float(np.median(((com - (R[:, sk.J["lank"]] + R[:, sk.J["rank"]]) / 2) @ fw)[on])), -0.05, delta=0.02)

    def test_untip_off_axis(self):
        """A person high or low in a wide picture is looked up at or down on as well: the depths are along the line of sight."""
        import build
        S = synth(T=40, pitch_deg=0.0, noise_px=0.0, depth_noise=0.0)
        X, g = S["Xc"] + np.array([0, -1.6, 0]), S["g"]                   # well above the middle of the picture
        ur = X[:, 0] / np.linalg.norm(X[:, 0], axis=1, keepdims=True)
        rel = X - X[:, :1]
        ey = np.array([0, 1.0, 0]) - ur * ur[:, 1:2]
        ey /= np.linalg.norm(ey, axis=1, keepdims=True)
        ex = np.cross(ey, ur)
        z = (rel * ur[:, None]).sum(-1)
        xy = np.stack([(rel * ex[:, None]).sum(-1), (rel * ey[:, None]).sum(-1)], -1)
        on = np.zeros(40, bool)
        on[2:24] = True
        flat = build.untip_angle(z - np.tan(np.radians(10)) * xy[..., 1], xy, g, on, ray=ur)
        self.assertLess(abs(np.degrees(np.nanmedian(flat)) - 10.0), 4.0)

    def test_untip_schedule(self):
        """True: frame by frame from the rolling frames, smoothed and carried over the gaps. A number, or {frame: degrees}: as given."""
        import build
        ns = list(range(60))
        raw = np.radians(np.linspace(5, 15, 60))
        raw[20:35] = np.nan
        a = build.untip_schedule(True, raw, ns, 24.0)
        self.assertLess(np.abs(np.degrees(a) - np.linspace(5, 15, 60)).max(), 1.5)
        np.testing.assert_allclose(np.degrees(build.untip_schedule(7.5, raw, ns, 24.0)), 7.5)
        np.testing.assert_allclose(np.degrees(build.untip_schedule({0: 0, 59: 59}, raw, ns, 24.0)), np.arange(60))
        np.testing.assert_allclose(np.degrees(build.untip_schedule([(0, 4)], raw, ns, 24.0)), np.degrees(np.median(raw[:5])))
        np.testing.assert_allclose(build.untip_schedule(True, np.full(60, np.nan), ns, 24.0), 0.0)


class TestRolling(unittest.TestCase):
    """The second round's fits: a board that rolls on the ground points along the travel, whatever the detectors made of it."""

    def test_board_points_along_the_travel(self):
        import export
        import segio
        from annot_open import OPEN_ANN
        bad = []
        for n, ann in OPEN_ANN.items():
            if ann.get("noboard") or not os.path.exists(segio.d(n, "fit.npz")):
                continue
            L = export.load(n)
            A = export.angles(L["X"], L["mult"]["board"], L["nrm"], L["tilt"])
            off = np.abs((A["board_yaw"] + 90) % 180 - 90)                 # half turns do not matter: fakie rolls as well
            for i, q in enumerate(L["ns"]):
                on_wheels = L["rolling"][i] or any(a <= q <= b for a, b in ann.get("manual", []))
                if on_wheels and off[i] > 25 and not any(a <= q <= b for a, b in ann.get("skid", [])):
                    bad.append(f"{n} {q}: {off[i]:.0f}")
        self.assertEqual(bad, [])


class TestGrabs(unittest.TestCase):
    """A hand read by eye to be on an edge of the board is there in the fit: within 8 cm of the edge (middle of the hand)."""

    def test_hand_is_on_the_board(self):
        import export
        import segio
        from annot import ANN
        bad, some = [], 0
        for n, ann in ANN.items():
            for hand, edge, fr in ann.get("grip", []):
                L = export.load(n)
                nrm, X = L["nrm"], L["X"]                                     # exported: regular, left foot in front
                h = hand if not L["mirrored"] else {"l": "r", "r": "l"}[hand]
                for i, q in enumerate(L["ns"]):
                    if fr[0] <= q <= fr[1]:
                        N, Tt = X[i, sk.J["nose_b"]], X[i, sk.J["tail_b"]]
                        a = (N - Tt) / np.linalg.norm(N - Tt)
                        side = np.cross(a, nrm[i]) * (1 if edge == "toe" else -1)
                        v = X[i, sk.J[h + "hand"]] - (N + Tt) / 2
                        gap = np.hypot(v @ side - 0.10, v @ nrm[i])
                        some += 1
                        if gap > 0.08:
                            bad.append(f"{n} {q}: {gap:.2f}")
        self.assertEqual(bad, [])
        self.assertGreater(some, 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
