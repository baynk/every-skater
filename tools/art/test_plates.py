"""Tests of the enamel plates, tie plates and lamps on the walls (plates.py, signs.py).  cd tools/art && ../../.venv/bin/python -W ignore -m unittest test_plates"""
import json
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anchors
import plates
from rays import Rays
from world import WORK


def load(name):
    return json.load(open(os.path.join(WORK, "geo", name)))


class Atlas(unittest.TestCase):
    def setUp(self):
        self.s = load("signs.json")

    def test_every_plate_that_is_asked_for_is_drawn(self):
        for zone, names in plates.BOARDS.items():
            for n in names:
                self.assertIn(n, self.s, (zone, n))

    def test_nothing_overlaps(self):
        q = list(self.s.items())
        for i, (a, x) in enumerate(q):
            self.assertGreaterEqual(min(x["uv"]), 0.0)
            self.assertLessEqual(max(x["uv"]), 1.0, a)
            for b, y in q[i + 1:]:
                w = min(x["uv"][2], y["uv"][2]) - max(x["uv"][0], y["uv"][0])
                h = min(x["uv"][3], y["uv"][3]) - max(x["uv"][1], y["uv"][1])
                self.assertFalse(w > -0.001 and h > -0.001, (a, b))

    def test_no_real_names(self):
        src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "signs.py")).read()
        for bad in ("METROPOLITAN", "THAMES", "EDISON", "TENNESSEE", "VICKERS", "SIEMENS", "WESTINGHOUSE"):
            self.assertNotIn(bad, src)


class Choosing(unittest.TestCase):
    def test_places_along_a_run(self):
        for L in (3.0, 9.0, 47.0):
            p = plates.places(0.0, L, 14.0)
            self.assertGreaterEqual(len(p), 1)
            self.assertTrue(all(0.5 < x < L - 0.5 for x in p))
            if len(p) > 1:
                self.assertGreater(np.diff(p).min(), 9.0)

    def test_not_the_same_words_in_one_view(self):
        done = [("siren", np.array([0.0, 0, 0]))]
        names = ["siren", "gates", "spillway"]
        self.assertEqual(plates.choose(names, done, np.array([10.0, 0, 0]), 0), "gates")
        self.assertEqual(plates.choose(names, done, np.array([90.0, 0, 0]), 0), "siren")
        done += [("gates", np.array([0.0, 0, 0])), ("spillway", np.array([0.0, 0, 0]))]
        self.assertIsNone(plates.choose(names, done, np.array([10.0, 0, 0]), 0))


class Built(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        d = load("dress.json")
        if "fixed" not in d:
            raise unittest.SkipTest("dress.py has not been run")
        cls.fixed = d["fixed"]
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        cls.info = load("world.json")
        cls.R = Rays(g["V"].astype(float), g["T"])
        cls.slot = g["slot"]
        cls.words = load("paint.json")["words"]

    def frame(self, q):
        n = np.array(q["n"], float)
        u = np.array([n[2], 0, -n[0]])
        return np.array(q["p"], float), n, u

    def test_there_are_some_in_every_district(self):
        for zone in ("plaza", "forecourt", "basin", "spillway", "haulroad", "outfall", "fishladder", "terrace"):
            k = [q for q in self.fixed if q["kind"] == "plate" and q["zone"] == zone]
            self.assertGreaterEqual(len(k), 2, zone)
        self.assertLess(sum(q["kind"] == "plate" for q in self.fixed), 170)

    def test_they_are_on_a_wall(self):
        for q in self.fixed:
            if q["name"] == "brass":                                  # on the round of a generator
                continue
            p, n, u = self.frame(q)
            for a, b in ((0, 0), (-0.46, -0.46), (0.46, -0.46), (0.46, 0.46), (-0.46, 0.46)):
                if q["kind"] == "lamp" and (a or b):
                    continue
                if q.get("round") and (a or b):
                    a, b = a * 0.7, b * 0.7
                o = p + u * a * q["w"] + np.array([0, b * q["h"], 0]) + n * 0.5
                t, i = self.R.cast([o], -n, 1.0)
                self.assertTrue(i[0] >= 0 and abs(t[0] - 0.5) < 0.026, (q["kind"], q["name"], q["p"], float(t[0])))

    def test_on_one_material(self):
        for q in self.fixed:
            if q["kind"] != "plate" or q["zone"] == "hall" or q["name"] in ("brass", "staff"):
                continue
            p, n, u = self.frame(q)
            O = [p + u * a * q["w"] + np.array([0, b * q["h"], 0]) + n * 0.5 for a in (-0.45, 0, 0.45) for b in (-0.45, 0, 0.45)]
            t, i = self.R.cast(O, -n, 1.0)
            self.assertEqual(len(set(self.slot[i].tolist())), 1, (q["name"], q["p"]))

    def test_out_of_the_way(self):
        """What stands out more than 5 cm is 4 m over the ground all round; nothing else stands out more than that."""
        for q in self.fixed:
            if q["proud"] <= 0.048:
                continue
            p, n, u = self.frame(q)
            for a in (-1.2, 0, 1.2):
                for d in (0.15, 0.5, 0.9, 1.4):
                    o = p + u * a + n * d + np.array([0, q.get("low", 0.0), 0])
                    t, i = self.R.cast([o], (0, -1, 0), 30)
                    self.assertTrue(i[0] < 0 or t[0] > 3.99, (q["kind"], q["p"], float(t[0])))

    def test_walls_that_are_ridden_are_bare_to_two_metres(self):
        import coats
        kind = {q["name"]: q["kind"] for q in json.load(open(os.path.join(coats.LEVEL, "meta.json")))["groups"].values()}
        walls = {n: b for n, b in coats.boxes().items() if kind[n] == "wall"}
        for q in self.fixed:
            p, n, u = self.frame(q)
            if not any((p > lo - 0.25).all() and (p < hi + 0.25).all() for lo, hi in walls.values()):
                continue
            t, i = self.R.cast([p + n * 0.5], (0, -1, 0), 30)
            self.assertTrue(i[0] < 0 or t[0] - q["h"] / 2 > 1.97, (q["kind"], q["name"], q["p"], float(t[0])))

    def test_apart(self):
        for i, q in enumerate(self.fixed):
            p, n, u = self.frame(q)
            for r in self.fixed[i + 1:]:
                d = np.array(r["p"]) - p
                if abs(d @ n) > 0.3 or np.array(r["n"]) @ n < 0.9 or q["name"] == r["name"] == "staff":      # a gauge is boards set one on the other
                    continue
                gap = max(abs(d @ u) - (q["w"] + r["w"]) / 2, abs(d[1]) - (q["h"] + r["h"]) / 2)
                self.assertGreater(gap, 0.02, (q["name"], r["name"], q["p"]))

    def test_the_same_words_are_not_in_one_view(self):
        k = [q for q in self.fixed if q["kind"] == "plate" and q["name"] in {n for v in plates.BOARDS.values() for n in v} - plates.SMALL and q["zone"] != "hall"]
        for i, q in enumerate(k):
            for r in k[i + 1:]:
                if q["name"] == r["name"]:
                    self.assertGreater(np.linalg.norm(np.array(q["p"]) - r["p"]), plates.APART - 0.01, q["name"])

    def test_not_over_painted_words(self):
        for q in self.fixed:
            p, n, u = self.frame(q)
            for w in self.words:
                d = np.array(w["p"]) - p
                if abs(d @ n) < 0.1:
                    self.assertFalse(abs(d @ u) < w["r"] + q["w"] / 2 and abs(d[1]) < w["cap"] / 2 + q["h"] / 2, (q["name"], w["text"]))


class Lamps(unittest.TestCase):
    def test_out_of_reach(self):
        """Nobody who rides on anything comes within 3.5 m of a lamp on a bent pipe (proud.py's measure; test_art.py asks it of everything)."""
        import geometry
        import proud
        from scipy.spatial import cKDTree
        col, tri = geometry.collision()
        g = geometry.walkable(col, tri, proud.NOBODY)
        walk = cKDTree(g[g[:, 1] < proud.TOP])
        for q in load("dress.json")["fixed"]:
            if q["kind"] != "lamp":
                continue
            p, n = np.array(q["p"]), np.array(q["n"])
            P = np.array([p + n * a + [0, b, 0] for a, b in ((0.02, 0.0), (0.2, -0.1), (0.4, 0.2), (0.65, -0.2), (0.86, -0.2))])
            self.assertGreaterEqual(walk.query(P)[0].min(), proud.REACH, q)


class Worn(unittest.TestCase):
    """The ribbons along edges that are ground: on painted steel they say so (it is ground bright, not black)."""

    def test_on_steel(self):
        z = np.load(os.path.join(WORK, "geo", "skin_wear.npz"))
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        slots = load("world.json")["slots"]
        self.assertTrue(set(np.unique(z["COL"][:, 2])) <= {0.0, 1.0})
        R = Rays(g["V"].astype(float), g["T"])
        c, n, b = z["V"][z["T"]].astype(float).mean(1), z["N"][z["T"]].mean(1), z["COL"][z["T"]][:, 0, 2]
        n = n / np.linalg.norm(n, axis=1, keepdims=True)
        v = z["UV"][z["T"]][..., 1].mean(1)
        t, i = R.cast(c + n * 0.03, -n, 0.08)
        steel = np.array([slots[k] == "steel_nosing" for k in g["slot"][np.maximum(i, 0)]])
        k = b > 0.5
        self.assertGreater(k.sum(), 40)
        # painted steel: nosings, and since the rails are ground bright too, bars
        painted = np.array([slots[k_].startswith("steel") or slots[k_] in ("iron", "machine_green", "prop") for k_ in g["slot"][np.maximum(i, 0)]])
        self.assertGreater(painted[k & (i >= 0) & (v < 0.3)].mean() if (k & (i >= 0) & (v < 0.3)).any() else 1.0, 0.8)
        self.assertGreater((b[steel & (i >= 0)] > 0.5).mean(), 0.8)


class Rails(unittest.TestCase):
    def test_a_bar_is_bright_on_top_and_not_below(self):
        import wear
        from meshkit import Mesh
        a = np.linspace(0, 2 * np.pi, 13)[:-1]
        P = [(0.03 * np.sin(x), 0.97 + 0.03 * np.cos(x)) for x in a]
        T = []
        for i in range(12):
            (x0, y0), (x1, y1) = P[i], P[(i + 1) % 12]
            A, B, C, D = (x0, y0, 0), (x1, y1, 0), (x1, y1, 3), (x0, y0, 3)
            T += [[A, B, C], [A, C, D]]
        M = Mesh()
        self.assertEqual(wear.rails([dict(kind="rail", pts=[[0, 1, 0], [0, 1, 3]], up=[0, 1, 0], width=0.06)], np.array(T, float), M, np.random.default_rng(1)), 1)
        v, n = np.vstack(M.V), np.vstack(M.N)
        r = np.hypot(v[:, 0], v[:, 1] - 0.97)
        self.assertLess(np.abs(r - 0.03).max(), 0.004)                    # on it
        self.assertGreater(v[:, 1].min(), 0.96)                           # and not under it
        self.assertTrue((n[:, 1] > 0).all())


class Lane(unittest.TestCase):
    def test_the_slip_is_worn_between_its_bars(self):
        """Boards go down where boats did: the traffic map has a lane there, and none where nobody goes."""
        import cv2
        P = anchors.Place()
        if "The Slip" not in P.names:
            self.skipTest("no slip in this level")
        q = json.load(open(os.path.join(WORK, "out", "traffic.json")))
        a = cv2.imread(os.path.join(WORK, "out", "traffic.png"), 0) / 255.0
        lo, hi = P.box("The Slip")
        v = P.V[P.T[P.mask(["iron"])]].reshape(-1, 3)
        v = v[np.all((v > lo - 1.2) & (v < hi + 1.2), axis=1)]
        m, ax = v[:, [0, 2]].mean(0), np.linalg.svd((v - v.mean(0))[:, [0, 2]], full_matrices=False)[2][0]
        s = (v[:, [0, 2]] - m) @ ax
        at = m + np.linspace(s.min(), s.max(), 40)[:, None] * ax
        f = [a[int((z - q["z"]) / q["sz"] * a.shape[0]), int((x - q["x"]) / q["sx"] * a.shape[1])] for x, z in at]
        self.assertGreater(float(np.mean(f)), 0.5)


class Ways(unittest.TestCase):
    """The lines people take (traffic.ways): round what stands there, up stairs, not up walls."""

    def box(self, lo, hi):
        from meshkit import Mesh
        M = Mesh()
        lo, hi = np.array(lo, float), np.array(hi, float)
        M.box((lo + hi) / 2, (1, 0, 0), (0, 1, 0), (0, 0, 1), hi - lo, "x")
        a = M.arrays()
        return a["V"], a["T"]

    def world(self, boxes):
        V, T, n = [], [], 0
        for lo, hi in boxes:
            v, t = self.box(lo, hi)
            V.append(v); T.append(t + n)
            n += len(v)
        return np.vstack(V), np.vstack(T)

    def test_round_a_block(self):
        import traffic
        V, T = self.world([((0, -1, 0), (20, 0, 20)), ((8, 0, 4), (12, 1.0, 16))])
        w = traffic.ways(V, T, [(2, 0, 10), (18, 0, 10)], (0, 0), (20, 20), seed=1)
        self.assertEqual(len(w), 1)
        p = w[0][0]
        self.assertLess(np.linalg.norm(p[0] - [2, 10]), 0.7)
        self.assertLess(np.linalg.norm(p[-1] - [18, 10]), 0.7)
        inside = (p[:, 0] > 8.1) & (p[:, 0] < 11.9) & (p[:, 1] > 4.1) & (p[:, 1] < 15.9)
        self.assertFalse(inside.any())

    def test_up_steps_not_up_a_wall(self):
        import traffic
        steps = [((10 + 0.35 * k, -1, 3), (20, 0.16 * (k + 1), 6)) for k in range(7)]
        V, T = self.world([((0, -1, 0), (20, 0, 10)), ((12.4, -1, 0), (20, 1.12, 10)), *steps])
        w = traffic.ways(V, T, [(2, 0, 8), (18, 1.12, 8)], (0, 0), (20, 10), seed=1)
        self.assertEqual(len(w), 1)
        p = w[0][0]
        k = int(np.argmin(np.abs(p[:, 0] - 11.2)))
        self.assertTrue(3.0 < p[k, 1] < 6.0, p[k])
        V, T = self.world([((0, -1, 0), (20, 0, 10)), ((12.4, -1, 0), (20, 1.12, 10))])
        self.assertEqual(len(traffic.ways(V, T, [(2, 0, 8), (18, 1.12, 8)], (0, 0), (20, 10), seed=1)), 0)


class Racks(unittest.TestCase):
    """The hooks on the back wall of the old lean-to (n14: Rack Wall)."""

    def test_hooks_are_flat_enough_and_over_head_height(self):
        d = load("dress.json")
        meta = json.load(open(os.path.join(os.environ.get("ART_LEVEL") or os.path.join(WORK, "level"), "meta.json")))
        if "Rack Wall" not in {q["name"] for q in meta["groups"].values()}:
            self.skipTest("no Rack Wall in this level")
        k = [q for q in d["fixed"] if q["kind"] == "hook"]
        self.assertGreaterEqual(len(k), 4)
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        R = Rays(g["V"].astype(float), g["T"])
        for q in k:
            self.assertLessEqual(q["proud"], 0.048)
            t, i = R.cast([np.array(q["p"]) - [0, q["h"] / 2, 0] + np.array(q["n"]) * 0.6], (0, -1, 0), 9)
            self.assertTrue(i[0] >= 0 and t[0] > 1.85, q)


class Ghosts(unittest.TestCase):
    """The works' mottoes painted along the tops of the long walls, a part to a bay."""

    @classmethod
    def setUpClass(cls):
        d = load("dress.json")
        cls.ghosts, cls.fixed = d.get("ghosts", []), d.get("fixed", [])
        cls.words = load("paint.json")["words"]
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        cls.R = Rays(g["V"].astype(float), g["T"])

    def at(self, b, a, c, d=0.5):
        n = np.array(b["n"])
        return np.array(b["p"]) + np.array([n[2], 0, -n[0]]) * a * b["w"] + np.array([0, c * b["h"], 0]) + n * d

    def test_there_are_some(self):
        self.assertGreaterEqual(len(self.ghosts), 3)
        self.assertEqual(len(self.ghosts) % 3, 0)

    def test_on_whole_walls_that_the_sun_sees_over_head_height(self):
        for b in self.ghosts:
            n = np.array(b["n"])
            self.assertGreater(n @ plates.SUN, 0.15)
            O = np.array([self.at(b, a, c) for a in np.linspace(-0.5, 0.5, 25) for c in (-0.5, 0, 0.5)])
            t, i = self.R.cast(O, -n, 1.0)
            self.assertTrue((np.abs(t - 0.5) < 0.02).all(), b["text"])
            t, i = self.R.cast(np.array([self.at(b, a, -0.5, 0.7) for a in np.linspace(-0.5, 0.5, 25)]), (0, -1, 0), 30)
            self.assertGreater(t[i >= 0].min(), 2.2, b["text"])

    def test_they_are_painted(self):
        for b in self.ghosts:
            k = [w for w in self.words if w["text"] == b["text"] and np.linalg.norm(np.array(w["p"]) - b["p"]) < 0.7]
            self.assertEqual(len(k), 1, b["text"])
            self.assertEqual(k[0]["drawn"], len(b["text"].replace(" ", "")))

    def test_nothing_is_fixed_over_them(self):
        for b in self.ghosts:
            n = np.array(b["n"])
            u = np.array([n[2], 0, -n[0]])
            for q in self.fixed:
                d = np.array(q["p"]) - b["p"]
                if abs(d @ n) < 0.3 and np.array(q["n"]) @ n > 0.9:
                    self.assertFalse(abs(d @ u) < (b["w"] + q["w"]) / 2 and abs(d[1]) < (b["h"] + q["h"]) / 2, (b["text"], q["name"]))


if __name__ == "__main__":
    unittest.main()
