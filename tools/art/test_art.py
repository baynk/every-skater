"""Tests for the art pipeline's geometry. Run: .venv/bin/python -m unittest tools/art/test_art.py -v"""
import json
import os
import sys
import unittest

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import charts
import raster
from world import WORK, World


def quad_world(quads):
    """quads: list of (4 corners, 4 uvs, slot)"""
    w = World()
    V, UV, T, S = [], [], [], []
    for c, u, s in quads:
        b = len(V)
        V += list(c); UV += list(u)
        T += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
        S += [s, s]
    w.V, w.UV, w.T = np.array(V, float), np.array(UV, float), np.array(T)
    w.slots = sorted(set(S)); w.slot = np.array([w.slots.index(s) for s in S])
    w.zones = ["z"]; w.zone = np.zeros(len(T), int)
    w.meshes = ["z_0_0"]; w.mesh = np.zeros(len(T), int)
    f = np.cross(w.V[w.T[:, 1]] - w.V[w.T[:, 0]], w.V[w.T[:, 2]] - w.V[w.T[:, 0]])
    w.N = np.zeros_like(w.V)
    for k in range(3):
        np.add.at(w.N, w.T[:, k], f)
    w.N /= np.linalg.norm(w.N, axis=1, keepdims=True)
    return w


class Raster(unittest.TestCase):
    def test_cover_counts_once(self):
        uv = np.array([[[0, 0], [10, 0], [10, 10]], [[0, 0], [10, 10], [0, 10]]], float) + 1
        c = raster.cover(uv, 12, 12)
        self.assertEqual(c.max(), 1)
        self.assertGreaterEqual(c.sum(), 90)

    def test_paint_bary(self):
        uv = np.array([[[0, 0], [8, 0], [0, 8]]], float)
        idx, a, b, d = raster.paint(uv, 8, 8, 1.5)
        self.assertEqual(idx[0, 0], 0)
        x = a * uv[0, 0, 0] + b * uv[0, 1, 0] + (1 - a - b) * uv[0, 2, 0]
        self.assertAlmostEqual(x[2, 3], 3.5, places=4)
        self.assertGreaterEqual((idx >= 0).sum(), 28)

    def test_fill_grows(self):
        im = np.zeros((9, 9, 1)); ok = np.zeros((9, 9), bool)
        im[4, 4] = 3.0; ok[4, 4] = True
        out, ok2 = raster.fill(im, ok, 2)
        self.assertEqual(ok2.sum(), 25)
        self.assertTrue(np.allclose(out[2:7, 2:7], 3.0))


class Charts(unittest.TestCase):
    def two(self):
        # a 4x3 floor in two quads sharing an edge, uv continuous, different slot
        return quad_world([
            ([(0, 0, 0), (2, 0, 0), (2, 0, -3), (0, 0, -3)], [(0, 0), (2, 0), (2, 3), (0, 3)], "a"),
            ([(2, 0, 0), (4, 0, 0), (4, 0, -3), (2, 0, -3)], [(2, 0), (4, 0), (4, 3), (2, 3)], "b"),
        ])

    def test_continuous_uv_is_one_chart(self):
        w = self.two()
        c = charts.find(w)
        self.assertEqual(len(set(c)), 1)

    def test_uv_jump_is_two_charts(self):
        w = self.two()
        w.UV[4:] += 50
        self.assertEqual(len(set(charts.find(w))), 2)

    def test_tube_is_volume_lit(self):
        n, quads = 12, []
        for i in range(n):
            a, b = 2 * np.pi * i / n, 2 * np.pi * (i + 1) / n
            r = 0.03
            p = lambda t, x: (x, 1 + r * np.sin(t), r * np.cos(t))
            quads.append(([p(a, 0), p(a, 5), p(b, 5), p(b, 0)], [(0, r * a), (5, r * a), (5, r * b), (0, r * b)], "steel_dark"))
        w = quad_world(quads)
        c = charts.find(w)
        self.assertEqual(len(set(c)), 1)
        self.assertTrue(charts.thin(w, c)[0])
        w = self.two()
        self.assertFalse(charts.thin(w, charts.find(w))[0])

    def test_overlap_is_split(self):
        # a folded strip whose two halves use the same uv
        w = quad_world([
            ([(0, 0, 0), (2, 0, 0), (2, 1, 0), (0, 1, 0)], [(0, 0), (2, 0), (2, 1), (0, 1)], "a"),
            ([(0, 1, 0), (2, 1, 0), (2, 2, 0), (0, 2, 0)], [(0, 1), (2, 1), (2, 0), (0, 0)], "a"),
        ])
        c = charts.find(w)
        self.assertEqual(len(set(c)), 2)
        for k in set(c):
            t = np.flatnonzero(c == k)
            self.assertLessEqual(raster.cover((w.UV[w.T[t]]) * 16 + 1, 40, 40).max(), 1)

    def test_pack_no_overlap_inside_pages(self):
        rng = np.random.default_rng(3)
        sizes = [(int(a), int(b)) for a, b in rng.integers(3, 60, (200, 2))]
        masks = [np.ones(s, bool) for s in sizes]
        masks[0] = np.zeros((120, 120), bool); masks[0][:8] = True; masks[0][:, :8] = True      # an L: others may sit in its hollow
        pos = charts.pack(masks, 256, 2)
        occ = {}
        for (p, y, x), m in zip(pos, masks):
            g = occ.setdefault(p, np.zeros((256, 256), int))
            self.assertTrue(y >= 0 and x >= 0 and y + m.shape[0] <= 256 and x + m.shape[1] <= 256)
            g[y:y + m.shape[0], x:x + m.shape[1]] += m
        for g in occ.values():
            self.assertLessEqual(g.max(), 1)
        used = sum(m.sum() for m in masks) / (len(occ) * 256 * 256)
        self.assertGreater(used, 0.55)

    def test_tangent_follows_u(self):
        w = self.two()
        t = charts.tangents(w)
        self.assertTrue(np.allclose(t[w.T[:, 0]][:, :3], [1, 0, 0], atol=1e-6))
        # v grows towards -z while the normal is +y: n x t = (0,1,0)x(1,0,0) = (0,0,-1), so the sign is +1 with v up
        self.assertTrue(np.allclose(np.abs(t[:, 3]), 1))


class Families(unittest.TestCase):
    def strip(self):
        a = np.radians([0, 15, 30, 45])
        p = np.stack([np.cos(a), np.sin(a), 0 * a], 1)
        P = []
        for k in range(3):
            c = [p[k], p[k + 1], p[k + 1] + [0, 0, 1], p[k] + [0, 0, 1]]
            P += [[c[0], c[1], c[2]], [c[0], c[2], c[3]]]
        return np.array(P), np.array([0, 0, 1, 1, 2, 2])

    def test_pieces_of_one_casting_share_their_tone(self):
        P, ch = self.strip()
        f = charts.families(P, ch, np.ones(6, bool))
        self.assertEqual(len(set(f.tolist())), 1)

    def test_stones_do_not_nor_what_meets_at_an_edge(self):
        P, ch = self.strip()
        self.assertEqual(len(set(charts.families(P, ch, np.zeros(6, bool)).tolist())), 3)
        self.assertEqual(len(set(charts.families(P, ch, np.ones(6, bool), deg=10.0).tolist())), 3)


class Casters(unittest.TestCase):
    SUN = np.array([-0.6, 0.6, 0.53])

    def floor(self, y, r, up=True):
        q = [(-r, y, r), (r, y, r), (r, y, -r), (-r, y, -r)]
        return q if up else q[::-1]

    def test_ground_casts_nothing_and_a_roof_does(self):
        import casters
        u = [(0, 0)] * 4
        w = quad_world([(self.floor(0, 20), u, "ground"), (self.floor(4, 3), u, "roof"), (self.floor(3.8, 3, False), u, "ceiling")])
        keep = casters.useful(w.V, w.T, self.SUN / np.linalg.norm(self.SUN))
        self.assertEqual(keep.tolist(), [False, False, True, True, False, False])

    def test_only_the_lit_side_of_a_wall(self):
        import casters
        u = [(0, 0)] * 4
        west = [(0, 0, 2), (0, 3, 2), (0, 3, -2), (0, 0, -2)]          # faces -x, towards the sun
        n = np.cross(np.subtract(west[1], west[0]), np.subtract(west[2], west[0]))
        self.assertLess(n[0], 0)
        east = [(0.3, 0, -2), (0.3, 3, -2), (0.3, 3, 2), (0.3, 0, 2)]
        w = quad_world([(self.floor(0, 20), u, "ground"), (west, u, "wall"), (east, u, "wall")])
        keep = casters.useful(w.V, w.T, self.SUN / np.linalg.norm(self.SUN))
        self.assertEqual(keep.tolist(), [False, False, True, True, False, False])

    def block(self, x0, x1, y, z):
        """A solid block on the ground: its top, its side towards the sun, its side away from it."""
        u = [(0, 0)] * 4
        top = [(x0, y, z), (x1, y, z), (x1, y, -z), (x0, y, -z)]
        sun = [(x0, 0, z), (x0, y, z), (x0, y, -z), (x0, 0, -z)]
        lee = [(x1, 0, -z), (x1, y, -z), (x1, y, z), (x1, 0, z)]
        return [(top, u, "block"), (sun, u, "block"), (lee, u, "block")]

    def test_a_deck_of_whose_shadow_little_is_seen_is_a_caster_all_the_same(self):
        """(what made rings and crescents of light in the banks' shadow: of a broad deck only the last hand's breadth before its edge
        throws a shadow on something; a few points strewn over it missed that)"""
        import casters
        s = np.array([-0.80, 0.39, 0.0])
        u = [(0, 0)] * 4
        for y in (0.10, 0.30):
            ground = [(0, 0, 5), (9, 0, 5), (9, 0, -5), (0, 0, -5)]                    # (there is none under the block)
            w = quad_world([(ground, u, "ground")] + self.block(-40, 0, y, 3.0))
            keep = casters.useful(w.V, w.T, s / np.linalg.norm(s))
            self.assertTrue(keep[2:4].any(), "deck %.2f m high" % y)
            self.assertEqual(keep[:2].tolist() + keep[6:].tolist(), [False] * 4)

    def test_a_facet_that_is_lit_only_by_its_smooth_normal_is_a_thing_to_throw_a_shadow_on(self):
        """The foot of a curve under its own deck: the facets face away from the sun but are shaded as if they did not."""
        import casters
        s = np.array([-0.80, 0.39, 0.0])
        w = quad_world(self.block(-3, 0, 1.0, 2.0))                                     # nothing round it that could be lit
        self.assertEqual(casters.useful(w.V, w.T, s).tolist(), [False] * 6)
        N = w.N.copy()
        N[8:12] = (-0.2, 0.98, 0.0)                                                     # the side away from the sun
        keep = casters.useful(w.V, w.T, s, N=N).tolist()
        self.assertTrue(any(keep[:2]) and not any(keep[4:]), keep)

    def test_a_sheet_with_no_back_throws_a_shadow_from_its_front(self):
        """A quarter at the edge of the place has nothing behind it: its face is all there is to stop the sun."""
        import casters
        u = [(0, 0)] * 4
        lee = [(0.0, 0, -2), (0.0, 3, -2), (0.0, 3, 2), (0.0, 0, 2)]
        w = quad_world([(self.floor(0, 20), u, "ground"), (lee, u, "sheet")])
        s = self.SUN / np.linalg.norm(self.SUN)
        keep, turn = casters.useful(w.V, w.T, s, turned=True)
        self.assertEqual(keep.tolist(), [False, False, True, True])
        self.assertEqual(turn.tolist(), [False, False, True, True])


class Sky(unittest.TestCase):
    """Clouds away from the sun have a body too; the light that comes from them stays what it was."""

    def clouds(self, w=1024):
        rng = np.random.default_rng(3)
        from scipy import ndimage as ndi
        n = sum(ndi.gaussian_filter(rng.standard_normal((w // 2, w)), s, mode=("nearest", "wrap")) * s * a for s, a in ((14, 1.0), (4, 0.5)))
        n /= n.std()
        return (np.exp(0.16 * n)[..., None] * np.array([0.9, 1.0, 1.2])).astype(np.float32)

    def band(self, im, a0, a1, e0, e1, az):
        from scipy import ndimage as ndi
        h, w = im.shape[:2]
        k = w / 360.0
        L = np.log(im @ np.array([0.3, 0.5, 0.2], np.float32))
        b = ndi.gaussian_filter(L, 1.5 * k, mode=("nearest", "wrap")) - ndi.gaussian_filter(L, 8 * k, mode=("nearest", "wrap"))
        e = 90 - (np.arange(h) + 0.5) * 180 / h
        d = np.abs(((np.arange(w) + 0.5) / k - az + 180) % 360 - 180)
        return np.sqrt((b[np.ix_((e > e0) & (e < e1), (d > a0) & (d < a1))] ** 2).mean())

    def test_shape_is_given_away_from_the_sun_only(self):
        import sky
        im = self.clouds()
        out = sky.shape(im, 229.5, 12.8)
        self.assertGreater(self.band(out, 110, 180, 4, 30, 229.5), 1.4 * self.band(im, 110, 180, 4, 30, 229.5))
        self.assertLess(abs(self.band(out, 0, 22, 4, 30, 229.5) / self.band(im, 0, 22, 4, 30, 229.5) - 1), 0.06)
        self.assertLess(np.abs(out / im - 1)[: 1024 // 2 * 20 // 180].max(), 0.06)                     # overhead

    def test_hue_and_light_stay(self):
        import sky
        im = self.clouds()
        out = sky.shape(im, 229.5, 12.8)
        r = out / im
        self.assertLess(np.abs(r[..., 0] / r[..., 2] - 1).max(), 1e-3)
        h, w = im.shape[:2]
        k = 30 * w // 360
        for y in range(0, h // 2, k):
            for x in range(0, w - k + 1, k):
                a, b = im[y: y + k, x: x + k].mean(), out[y: y + k, x: x + k].mean()
                self.assertLess(abs(b / a - 1), 0.04, (x, y))

    def test_the_sky_we_have(self):
        from world import WORK
        import json
        f = os.path.join(WORK, "sky", "sky.npy")
        if not os.path.exists(f):
            self.skipTest("no sky built")
        im = np.load(f)
        step = max(1, im.shape[1] // 1024)
        im = np.maximum(im[: im.shape[0] // step * step, : im.shape[1] // step * step].reshape(im.shape[0] // step, step, im.shape[1] // step, step, -1).mean((1, 3))[..., :3], 1e-4).astype(np.float32)
        az = json.load(open(os.path.join(WORK, "sky", "sky.json")))["azimuth"]
        toward, away = self.band(im, 20, 60, 14, 34, az), self.band(im, 100, 180, 14, 34, az)
        self.assertGreater(away, 0.80 * toward, (away, toward))                        # the photograph as it is: 0.72


class Traffic(unittest.TestCase):
    def test_outside_of_a_ledge_and_past_its_ends(self):
        import traffic
        plan = traffic.Plan((-10, -10), (10, 10))
        e = dict(kind="ledge", pts=[[-2, 0.4, 0], [2, 0.4, 0]], out=[0, 0, 1])
        traffic.lay(plan, [e], {}, np.random.default_rng(1))
        self.assertGreater(plan.at(0, 0.55), 0.5)          # in front of it
        self.assertGreater(plan.at(3.2, 0.6), 0.3)         # leaving it
        self.assertEqual(plan.at(0, -0.6), 0)              # not behind it
        self.assertEqual(plan.at(0, 5), 0)

    def test_rail_is_met_at_its_ends(self):
        import traffic
        plan = traffic.Plan((-10, -10), (10, 10))
        traffic.lay(plan, [dict(kind="rail", pts=[[-3, 0.4, 0], [3, 0.4, 0]], out=[0, 0, 0])], {}, np.random.default_rng(1))
        self.assertGreater(plan.at(4.0, 0), 0.3)
        self.assertGreater(plan.at(-4.0, 0), 0.3)
        self.assertEqual(plan.at(0, 0), 0)


class Depth(unittest.TestCase):
    def test_nearest_wins_and_glass_in_front_counts(self):
        sq = lambda z: np.array([[[0, 0, z], [8, 0, z], [8, 8, z]], [[0, 0, z], [8, 8, z], [0, 8, z]]], float)
        z = np.full((8, 8), 1.0)
        raster.zbuffer(np.vstack([sq(0.7), sq(0.4)]), 8, 8, z)
        self.assertTrue(np.allclose(z, 0.4))
        g = np.ones((8, 8))
        raster.through(sq(0.2), np.array([0.5, 0.5]), 8, 8, z, g)
        raster.through(sq(0.6), np.array([0.1, 0.1]), 8, 8, z, g)          # behind the first solid thing
        self.assertTrue(np.allclose(g, 0.5))

    def test_rays_agree_with_brute_force(self):
        import rays
        rays.test()

    def test_sun_map_of_a_room_with_one_window(self):
        import shafts
        try:
            d, _, _ = shafts.basis()
        except FileNotFoundError:
            self.skipTest("no sky built")
        # a wall in the way of the sun with a hole in it: the ray through the hole goes on to the far side
        c = np.array([0.0, 5.0, 0.0])
        _, u, v = shafts.basis()
        w = c + d * 4
        pane = lambda a0, a1, b0, b1: [[w + u * a0 + v * b0, w + u * a1 + v * b0, w + u * a1 + v * b1], [w + u * a0 + v * b0, w + u * a1 + v * b1, w + u * a0 + v * b1]]
        wall = np.array(pane(-30, -1, -30, 30) + pane(1, 30, -30, 30) + pane(-1, 1, 1, 30) + pane(-1, 1, -30, -1))
        far = [[c - d * 6 + u * 30 * a + v * 30 * b for a, b in q] for q in (((-1, -1), (1, -1), (1, 1)), ((-1, -1), (1, 1), (-1, 1)))]
        z, g, m = shafts.sunmap((c - 3, c + 3), np.vstack([wall, far]), np.array(pane(-1, 1, -1, 1)), [0.6, 0.6], texel=0.1)
        at = lambda p: (int((p @ np.array(m["v"]) - m["b0"]) / m["texel"]), int((p @ np.array(m["u"]) - m["a0"]) / m["texel"]))
        depth = lambda p: (-(p @ d) - m["t0"]) / (m["t1"] - m["t0"])
        self.assertLess(depth(c), z[at(c)])                                  # lit
        self.assertAlmostEqual(g[at(c)], 0.6, places=3)
        self.assertGreater(depth(c + u * 2.0), z[at(c + u * 2.0)])           # behind the wall
        # packed for the game: where the sun does not come in there is nothing, where it does the depth is kept (times the glass), so that averages of both are right
        q = shafts.pack(z, g, m)
        self.assertEqual(float(q[at(c + u * 2.0)][1]), 0.0)
        self.assertAlmostEqual(float(q[at(c)][0] / q[at(c)][1]), float(z[at(c)]), places=4)
        i, j = at(c)
        a = q[i - 12:i + 12, j - 12:j + 12].reshape(-1, 2).mean(0)           # over the edge of the hole: some of it lit, as deep as what is lit
        self.assertTrue(0.05 < a[1] < 0.6)
        self.assertAlmostEqual(float(a[0] / a[1]), float(z[at(c)]), delta=0.03)


class Meshes(unittest.TestCase):
    def volume(self, m):
        a = m.arrays()
        p = a["V"][a["T"]]
        self.assertGreater((np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]) * a["N"][a["T"]].mean(1)).sum(1).min(), -1e-9)      # normals agree with the winding
        return (p[:, 0] * np.cross(p[:, 1], p[:, 2])).sum() / 6

    def test_box(self):
        from meshkit import Mesh
        m = Mesh()
        m.box((1, 2, 3), (1, 0, 0), (0, 1, 0), (0, 0, 1), (2, 3, 4), "s")
        self.assertAlmostEqual(abs(self.volume(m)), 24, places=6)

    def test_lathe_is_radius_then_distance(self):
        from meshkit import Mesh
        m = Mesh()
        m.lathe((0, 0, 0), (0, 1, 0), [(0.0, 0.0), (0.5, 0.0), (0.5, 2.0), (0.0, 2.0)], "s", sides=96)
        a = m.arrays()
        self.assertAlmostEqual(np.ptp(a["V"][:, 1]), 2.0)
        self.assertAlmostEqual(np.ptp(a["V"][:, 0]), 1.0, places=3)
        self.assertAlmostEqual(abs(self.volume(m)), np.pi * 0.25 * 2, places=2)

    def test_lamps_are_shallow_things(self):
        """A bulkhead lamp hangs less than 16 cm below its ceiling: its profile was once written the wrong way round."""
        import json
        from world import WORK
        p = os.path.join(WORK, "geo", "lamps.json")
        if not os.path.exists(p):
            self.skipTest("not built")
        q = [l for l in json.load(open(p)) if "cone" not in l and "area" not in l]
        self.assertGreater(len(q), 0)
        z = np.load(os.path.join(WORK, "geo", "extra_dress.npz"), allow_pickle=True)
        g = z["V"][np.unique(z["T"][z["slot"] == list(z["slots"]).index("glow")])]
        for l in q:                                                           # the lamp's glass lies just above the point the bake lights from
            near = g[np.hypot(g[:, 0] - l["p"][0], g[:, 2] - l["p"][2]) < 0.2]
            near = near[np.abs(near[:, 1] - l["p"][1] - 0.1) < 0.4]
            self.assertGreater(len(near), 20)
            self.assertLess(np.ptp(near[:, 1]), 0.06)


    def test_no_stage_lights(self):
        """Bulbs are plain; only the panes through which day comes are cool, and those hang flush under the deck, clear of the bulbs."""
        import json
        from world import WORK
        p = os.path.join(WORK, "geo", "lamps.json")
        if not os.path.exists(p):
            self.skipTest("not built")
        L = json.load(open(p))
        self.assertEqual([l for l in L if "color" in l and "area" not in l], [])
        day = [l for l in L if "area" in l]
        self.assertGreaterEqual(len(day), 5)
        for l in day:
            c = np.array(l["color"])
            self.assertLess(np.ptp(c), 0.3)                                   # hardly a colour
            self.assertGreater(c[2], c[0])
            for q in L:
                if q is not l and q["room"] == l["room"]:
                    self.assertGreater(np.hypot(*(np.array(q["p"])[[0, 2]] - np.array(l["p"])[[0, 2]])), 1.8)
        z = np.load(os.path.join(WORK, "geo", "extra_dress.npz"), allow_pickle=True)
        g = z["V"][np.unique(z["T"][z["slot"] == list(z["slots"]).index("vault")])]
        for l in day:
            near = g[np.hypot(g[:, 0] - l["p"][0], g[:, 2] - l["p"][2]) < 1.6]
            self.assertGreaterEqual(len(near), 4)


class Refit(unittest.TestCase):
    def cone(self):
        """A quarter of a bank's round corner whose UV0 is folded flat."""
        from world import World
        w = World()
        a = np.linspace(0, np.pi / 2, 13)
        prof = [(0.4, 2.0), (2.4, 0.5), (3.0, 0.15), (3.6, 0.0)]
        V = np.array([[5 + r * np.cos(t), y, 7 + r * np.sin(t)] for r, y in prof for t in a])
        n = len(a)
        T = [[i * n + j, i * n + j + 1, i * n + n + j] for i in range(3) for j in range(n - 1)] + [[i * n + j + 1, i * n + n + j + 1, i * n + n + j] for i in range(3) for j in range(n - 1)]
        w.V, w.T = V, np.array(T)
        f = np.cross(V[w.T[:, 1]] - V[w.T[:, 0]], V[w.T[:, 2]] - V[w.T[:, 0]])
        if f[:, 1].sum() < 0:
            w.T = w.T[:, ::-1].copy()
        w.N = np.zeros_like(V)
        w.N[:, 1] = 1
        w.UV = np.column_stack([np.hypot(V[:, 0] - 5, V[:, 2] - 7), V[:, 1] * 0])
        w.slots, w.zones, w.meshes = ["brick_bank"], ["z"], ["m"]
        w.slot = np.zeros(len(w.T), int); w.zone = w.slot.copy(); w.mesh = w.slot.copy()
        return w

    def test_bricks_keep_their_length_round_a_corner(self):
        import refit
        w = self.cone()
        before = w.tri_area().sum()
        self.assertTrue((refit.stretch(w.V, w.T, w.UV)[1] < 0.2).all())
        self.assertGreater(refit.fit(w), 5)
        self.assertAlmostEqual(w.tri_area().sum(), before, 5)
        q = w.UV[w.T].copy()
        k = np.array([w.bands[b][1] for b in w.band])
        q[..., 0] *= k[:, None]
        V = w.V[w.T].reshape(-1, 3)
        s1, s2 = refit.stretch(V, np.arange(len(V)).reshape(-1, 3), q.reshape(-1, 2))
        A = w.tri_area()
        big = A > 1e-5
        self.assertGreater((A[big] * ((s2[big] > 0.72) & (s1[big] < 1.4))).sum() / A[big].sum(), 0.97)
        # and the map for the light stays in one piece without folds
        import charts
        self.assertEqual(int(charts.find(w).max()), 0)

    def corner(self, straight=3.0):
        """A bank that goes straight, round a corner and straight again, as the level sweeps it: u is metres along its lip, v metres down its face."""
        from world import World
        w = World()
        R = 4.0
        prof = np.array([(4.0, 2.0), (3.4, 1.6), (2.8, 1.2), (2.2, 0.8), (1.6, 0.4), (1.0, 0.1), (0.7, 0.0)])
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(prof, axis=0).T))])
        st = []
        for x in np.linspace(0, straight, 4)[:-1]:
            st.append((x, lambda r, x=x: (x - straight, -r)))
        for a in np.linspace(0, np.pi / 2, 25):
            st.append((straight + a * R, lambda r, a=a: (r * np.sin(a), -r * np.cos(a))))
        for x in np.linspace(0, straight, 4)[1:]:
            st.append((straight + R * np.pi / 2 + x, lambda r, x=x: (r, x)))
        V = np.array([[10 + f(r)[0], y, 10 + f(r)[1]] for u, f in st for r, y in prof])
        UV = np.array([[u, q] for u, _ in st for q in s])
        n = len(prof)
        T = [[i * n + j, i * n + j + 1, (i + 1) * n + j] for i in range(len(st) - 1) for j in range(n - 1)] + [[i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(len(st) - 1) for j in range(n - 1)]
        w.V, w.UV, w.T = V, UV, np.array(T)
        f = np.cross(V[w.T[:, 1]] - V[w.T[:, 0]], V[w.T[:, 2]] - V[w.T[:, 0]])
        if f[:, 1].sum() < 0:
            w.T = w.T[:, ::-1].copy()
        w.N = np.tile([0.0, 1.0, 0.0], (len(V), 1))
        w.slots, w.zones, w.meshes = ["brick_bank"], ["z"], ["m"]
        w.slot = np.zeros(len(w.T), int); w.zone = w.slot.copy(); w.mesh = w.slot.copy()
        return w

    @staticmethod
    def seen(w):
        """Brick length, course thickness, degrees and area per triangle, as the texture is laid in the end."""
        import courses
        import refit
        u = np.stack([refit.texture_u(w, w.band, w.UV[w.T[:, i], 0]) for i in range(3)], 1)
        q = np.stack([u, w.UV[w.T][..., 1]], 2).reshape(-1, 2)
        return courses.measure(w.V[w.T].reshape(-1, 3), np.arange(len(q)).reshape(-1, 3), q)

    def test_bricks_keep_their_length_where_a_bank_bends(self):
        import charts
        import refit
        w = self.corner()
        refit.fit(w)
        lu, lv, ang, A = self.seen(w)
        self.assertGreater(A[lu < 0.75].sum(), 2.0)                            # as the level gives it: down to a quarter of their length
        before, total = w.V.copy(), A.sum()
        self.assertGreater(refit.courses(w), 2.0)
        lu, lv, ang, A = self.seen(w)
        self.assertAlmostEqual(A.sum(), total, 5)
        self.assertGreater(A[(lu > 0.8) & (lu < 1.25)].sum() / A.sum(), 0.97)
        self.assertGreater(A[(lv > 0.97) & (lv < 1.03)].sum() / A.sum(), 0.97)
        self.assertEqual(int(charts.find(w).max()), 0)                         # the map for the light stays in one piece
        # on the straight parts a course goes on as it was: one length, only shifted
        c = w.V[w.T].mean(1)
        flat = (c[:, 0] < 9.9) & (c[:, 2] < 10)
        self.assertLess(np.abs(lu[flat] - 1).max(), 0.02)

    def test_a_pyramid_gets_level_courses(self):
        import refit
        w = self.corner()
        # one flat face whose picture is drawn out along its hips
        V = np.array([[0, 0, 0], [4, 0, 0], [3, 0.5, -1.2], [1, 0.5, -1.2]], float)
        w.V, w.T, w.N = V, np.array([[0, 1, 2], [0, 2, 3]]), np.tile([0.0, 1, 0], (4, 1))
        L = np.hypot(0.5, 1.2)
        w.UV = np.array([[0, L], [1.4, L], [2.4, 0], [1.0, 0]], float)
        w.slot = np.zeros(2, int); w.zone = w.slot.copy(); w.mesh = w.slot.copy()
        refit.fit(w)
        self.assertGreater(refit.courses(w), 1.0)
        lu, lv, ang, A = self.seen(w)
        self.assertLess(np.abs(lu - 1).max(), 0.02)
        self.assertLess(np.abs(lv - 1).max(), 0.02)
        self.assertLess(np.abs(ang - 90).max(), 1.0)
        q = w.UV[w.T]                                                          # level: the same height is the same v
        self.assertLess(np.abs(np.round(w.V[w.T][..., 1] * 2.6 - (L - q[..., 1]) / L * 1.3, 6)).max(), 0.03)

    def test_banks_in_measure_are_left_alone(self):
        import refit
        w = self.corner()
        keep = w.V[w.T][..., 0].max(1) < 10.001                                # only the straight part
        w.T = w.T[keep]
        for a in ("slot", "zone", "mesh"):
            setattr(w, a, getattr(w, a)[keep])
        refit.fit(w)
        T, UV = w.T.copy(), w.UV.copy()
        self.assertEqual(refit.courses(w), 0.0)
        self.assertTrue((w.T == T).all() and (w.UV == UV).all() and (w.band == 0).all())

    def test_sound_courses_are_left_alone(self):
        import refit
        w = self.cone()
        w.UV = np.column_stack([np.arctan2(w.V[:, 2] - 7, w.V[:, 0] - 5) * 2, w.V[:, 1] * 1.6])
        T, UV = w.T.copy(), w.UV.copy()
        refit.fit(w)
        self.assertTrue((w.T == T).all() and (w.UV == UV).all())


class Reads(unittest.TestCase):
    """Whether the rider can be told from what lies behind him is measured along his outline."""

    def scene(self, ground, top, low):
        bare = np.full((400, 640, 3), ground, np.uint8)
        him = bare.copy()
        him[120:220, 300:350] = top
        him[220:320, 300:350] = low
        return him, bare

    def test_a_light_shirt_reads_and_dark_trousers_on_dark_ground_do_not(self):
        import reads
        r = reads.measure(*self.scene(40, 200, 52))
        self.assertLess(r["low_diff"], 10)
        self.assertGreater(r["low_weak"], 0.5)
        self.assertGreater(r["diff"], 8)
        self.assertLess(r["weak"], 0.6)
        r = reads.measure(*self.scene(110, 200, 45))
        self.assertGreater(r["low_diff"], 20)
        self.assertLess(r["weak"], 0.05)

    def test_colour_counts_too(self):
        import reads
        him, bare = self.scene(60, 200, 60)
        him[220:320, 300:350] = (95, 60, 35)            # blue trousers as light as the ground
        r = reads.measure(him, bare)
        self.assertGreater(r["low_diff"], 15)


class Tubes(unittest.TestCase):
    """A pipe people ride in: round at one end, with a flat floor and upright sides at the other."""

    def pipe(self, L=6.0, rings=13):
        def section(k):
            # k 0: round; 1: flat floor 1.2 m wide, sides upright for 0.5 m. Always the same number of points, always from the middle of the floor
            r = 1.5
            fl, up = 0.6 * k, 0.5 * k
            q = [(-x, 0.0) for x in np.linspace(0, fl, 4)]
            a = np.linspace(0, np.pi / 2, 13)
            rx = r - fl
            q += [(-fl - rx * np.sin(t), r - r * np.cos(t)) for t in a[1:]]
            q += [(-r, r + up)]
            q += [(-r * np.cos(t), r + up + r * np.sin(t)) for t in np.linspace(0, np.pi / 2, 13)[1:]]
            left = np.array(q)
            right = left[::-1].copy()
            right[:, 0] *= -1
            return np.vstack([left, right[1:]])
        ref = section(1.0)
        v = -np.concatenate([[0], np.cumsum(np.hypot(*np.diff(ref, axis=0).T))])
        us = np.linspace(0, L, rings)
        V, UV, T = [], [], []
        n = len(ref)
        for u in us:
            for (x, y), q in zip(section(u / L), v):
                V.append((x, y, u)); UV.append((u, q))
        for i in range(rings - 1):
            for j in range(n - 1):
                A = i * n + j
                T += [[A, A + 1, A + n], [A + 1, A + n + 1, A + n]]
        return np.array(V), np.array(UV), np.array(T)

    def test_the_cut_moves_to_the_crown_and_nothing_jumps(self):
        import refit
        w = Unroll.world(self, [self.pipe()], slot="steel_rivet")
        # as the level gives it: the two ends of the girth meet in the floor, ten metres apart in the picture
        floor = (np.abs(w.V[:, 0]) < 1e-6) & (w.V[:, 1] < 0.01)
        self.assertGreater(np.ptp(w.UV[floor, 1]), 9.0)
        before = w.tri_area().sum()
        self.assertGreater(refit.tubes(w), 20.0)
        self.assertAlmostEqual(w.tri_area().sum(), before, 5)
        k = np.unique(w.T[w.tri_area() > 1e-9])
        pos = np.round(w.V[k] * 1000).astype(np.int64)
        _, inv = np.unique(pos, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        lo, hi = np.full(inv.max() + 1, np.inf), np.full(inv.max() + 1, -np.inf)
        np.minimum.at(lo, inv, w.UV[k, 1]); np.maximum.at(hi, inv, w.UV[k, 1])
        crown = np.zeros(inv.max() + 1, bool)
        crown[inv[np.abs(w.V[k, 0]) < 1e-6]] = True
        self.assertLess((hi - lo)[~crown].max(), 1e-4)
        floor = k[(np.abs(w.V[k, 0]) < 1e-6) & (w.V[k, 1] < 0.01)]
        self.assertLess(np.abs(w.UV[floor, 1]).max(), 1e-6)
        ok = w.tri_area() > 1e-6
        s1, s2 = refit.stretch(w.V, w.T[ok], w.UV)
        self.assertLess(s1.max(), 1.25)
        self.assertGreater(s2.min(), 0.8)

    def test_other_slots_are_left_alone(self):
        import refit
        w = Unroll.world(self, [self.pipe()], slot="conc_smooth")
        before = w.UV.copy()
        self.assertEqual(refit.tubes(w), 0.0)
        self.assertTrue(np.array_equal(before, w.UV))


class Heal(unittest.TestCase):
    """Slivers: a round in steps of which every one is a piece of its own in UV0, too narrow for a lightmap texel."""

    def strips(self, gap=0.004, deg=2.0, n=12, width=0.005, mirror=()):
        """A wall 1 m high, then n strips `width` wide, each turned by `deg`; every strip's UV0 starts `gap` beyond where the last one ended."""
        V, UV, T = [], [], []
        p, a, v = np.array([0.0, 1.0]), -np.pi / 2, 0.0
        for k in range(n + 1):
            L = 1.0 if k == 0 else width
            q = p + L * np.array([np.cos(a), np.sin(a)])
            base = len(V)
            for (x, y), vv in ((p, 0.0), (q, L)):
                for z in (0.0, 0.5):
                    V.append((x, y, z))
                    UV.append((z, v - vv if k in mirror else v + vv))
            T += [[base, base + 1, base + 2], [base + 1, base + 3, base + 2]]
            v += L + gap
            p, a = q, a + np.radians(deg)
        return np.array(V), np.array(UV), np.array(T)

    def test_slivers_join_the_wall_they_run_into(self):
        import refit
        w = Unroll.world(self, [self.strips()])
        self.assertEqual(int(charts.find(w).max()), 12)
        self.assertEqual(refit.heal(w), 12)
        self.assertEqual(int(charts.find(w).max()), 0)
        s1, s2 = refit.stretch(w.V, w.T, w.UV)
        self.assertLess(s1.max(), 1.01)
        self.assertGreater(s2.min(), 0.99)

    def test_what_turns_a_corner_or_lies_the_other_way_round_does_not(self):
        import refit
        w = Unroll.world(self, [self.strips(deg=40.0, n=2)])
        self.assertEqual(refit.heal(w), 0)
        w = Unroll.world(self, [self.strips(n=2, mirror=(1, 2))])
        self.assertEqual(refit.heal(w), 0)

    def test_broad_pieces_stay_where_they_are(self):
        import refit
        w = Unroll.world(self, [self.strips(width=0.5, n=3)])
        before = w.UV.copy()
        self.assertEqual(refit.heal(w), 0)
        self.assertTrue(np.array_equal(before, w.UV))


class Unroll(unittest.TestCase):
    def wall(self, squeeze, at=0.0):
        """A wall that runs into a floor through a quarter round, 2 m long; its height takes `squeeze` metres of UV0 a metre."""
        t = np.linspace(0, np.pi / 2, 9)
        prof = np.array([(0.0, y) for y in np.linspace(2.0, 0.62, 8)] + [(0.6 - 0.6 * np.cos(a), 0.6 - 0.6 * np.sin(a)) for a in t])
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(prof, axis=0).T))])
        z = np.linspace(0, 2, 9)
        V = np.array([[x + at, y, q] for x, y in prof for q in z])
        UV = np.array([[q, squeeze * k] for k in s for q in z])
        n = len(z)
        T = []
        for i in range(len(prof) - 1):
            for j in range(n - 1):
                T += [[i * n + j, i * n + j + 1, i * n + n + j], [i * n + j + 1, i * n + n + j + 1, i * n + n + j]]
        return V, UV, np.array(T)

    def world(self, parts, slot="conc_smooth"):
        from world import World
        w = World()
        V, UV, T = [], [], []
        for v, u, t in parts:
            T.append(t + sum(len(x) for x in V))
            V.append(v); UV.append(u)
        w.V, w.UV, w.T = np.vstack(V), np.vstack(UV), np.vstack(T)
        w.N = np.zeros_like(w.V)
        w.N[:, 0] = 1
        w.slots, w.zones, w.meshes = [slot], ["z"], ["m"]
        w.slot = np.zeros(len(w.T), int); w.zone = w.slot.copy(); w.mesh = w.slot.copy()
        return w

    def test_a_squeezed_wall_gets_its_metres_back(self):
        import refit
        w = self.world([self.wall(10.0)])
        before = w.tri_area().sum()
        self.assertGreater(refit.unroll(w), 3.0)
        self.assertAlmostEqual(w.tri_area().sum(), before, 5)
        s1, s2 = refit.stretch(w.V, w.T, w.UV)
        self.assertLess(s1.max(), 1.08)
        self.assertGreater(s2.min(), 0.92)
        # still one piece, and up in the picture is up in the world
        self.assertEqual(int(charts.find(w).max()), 0)
        k = np.unique(w.T)
        self.assertGreater(np.corrcoef(w.UV[k, 1], w.V[k, 1])[0, 1], 0.9)

    def test_a_drawn_out_wall_too(self):
        import refit
        w = self.world([self.wall(0.05)])
        self.assertGreater(refit.unroll(w), 3.0)
        s1, s2 = refit.stretch(w.V, w.T, w.UV)
        self.assertLess(s1.max(), 1.08)
        self.assertGreater(s2.min(), 0.92)

    def test_a_sound_wall_is_left_alone_and_so_is_masonry(self):
        import refit
        w = self.world([self.wall(1.0)])
        u = w.UV.copy()
        self.assertEqual(refit.unroll(w), 0.0)
        self.assertTrue((w.UV == u).all())
        w = self.world([self.wall(10.0)], "brick_bank")
        self.assertEqual(refit.unroll(w), 0.0)


class Flare(unittest.TestCase):
    """The foot of a pier: flat side, rounded corner, flat side, all flared towards the floor, in one piece of UV0 whose u is measured at the lip."""

    def pier(self, r0=0.35, R=1.3):
        a = np.linspace(0, np.pi / 2 * 0.92, 25)
        d, y = R - R * np.cos(a), 1.5 - R * np.sin(a)
        d, y = np.concatenate([[0.0, 0.0], d[1:]]), np.concatenate([[1.6, 1.5], y[1:]])
        s = np.concatenate([[0], np.cumsum(np.hypot(np.diff(d), np.diff(y)))])
        u = np.concatenate([np.linspace(0, 1, 5), 1 + r0 * np.linspace(0, np.pi / 2, 25)[1:], 1 + r0 * np.pi / 2 + np.linspace(0, 1, 5)[1:]])
        V, UV = [], []
        for di, yi, si in zip(d, y, s):
            for q in u:
                if q <= 1:
                    V.append((-di, yi, q))                                                       # faces -x
                elif q <= 1 + r0 * np.pi / 2:
                    f = (q - 1) / r0
                    V.append((r0 - (r0 + di) * np.cos(f), yi, 1 + (r0 + di) * np.sin(f)))          # turns to +z
                else:
                    V.append((r0 + q - 1 - r0 * np.pi / 2, yi, 1 + r0 + di))
                UV.append((q, -si))
        n = len(u)
        T = []
        for i in range(len(s) - 1):
            for j in range(n - 1):
                k = i * n + j
                T += [[k, k + n, k + 1], [k + 1, k + n, k + n + 1]]
        return np.array(V), np.array(UV), np.array(T), n - 1

    def test_the_corner_is_laid_anew_in_whole_columns(self):
        import refit
        V, UV, T, cols = self.pier()
        w = Unroll.world(self, [(V, UV, T)])
        old = w.UV[w.T].copy()
        s1, _ = refit.stretch(w.V, w.T, w.UV)
        self.assertGreater(s1.max(), 4.0)                                                        # the picture is drawn out at the foot
        self.assertGreater(refit.unroll(w), 2.0)
        new = w.UV[w.T]
        changed = (np.abs(new - old).max((1, 2)) > 1e-4).reshape(-1, cols, 2)
        # no square is cut along its diagonal, and what is laid anew is so from the lip to the floor
        self.assertTrue((changed[..., 0] == changed[..., 1]).all())
        self.assertTrue((changed.all((0, 2)) == changed.any((0, 2))).all())
        c = changed.any((0, 2))
        self.assertTrue(c[4:-4].all())
        self.assertFalse(c[:3].any() or c[-3:].any())
        k = np.repeat(np.tile(c, len(changed)), 2)
        s1, s2 = refit.stretch(w.V, w.T, w.UV)
        A = w.tri_area()
        self.assertGreater(np.average((s1[k] < 1.6) & (s2[k] > 0.6), weights=A[k]), 0.9)
        # it goes on from one of the flat sides without a step
        first, last = np.flatnonzero(c)[[0, -1]]
        step = []
        for j, o in ((first, first - 1), (last, last + 1)):
            e = new.reshape(len(changed), cols, 2, 3, 2)
            p = w.V[w.T].reshape(len(changed), cols, 2, 3, 3)
            at = {tuple(x): y for x, y in zip(p[:, o].reshape(-1, 3).round(4), e[:, o].reshape(-1, 2))}
            step.append(max(np.abs(y - at[tuple(x)]).max() for x, y in zip(p[:, j].reshape(-1, 3).round(4), e[:, j].reshape(-1, 2)) if tuple(x) in at))
        self.assertLess(min(step), 0.01)
        # and it is not laid back to front
        area = lambda q: ((q[:, 1, 0] - q[:, 0, 0]) * (q[:, 2, 1] - q[:, 0, 1]) - (q[:, 1, 1] - q[:, 0, 1]) * (q[:, 2, 0] - q[:, 0, 0]))
        self.assertTrue((np.sign(area(new)) == np.sign(area(old))).all())


class Bevels(unittest.TestCase):
    def test_a_finely_cut_round_corner_is_no_bevel(self):
        import geometry
        # the top row of a round corner under a flat top: tall narrow faces
        f = np.linspace(0, np.pi / 2, 25)
        ring = lambda y, r: np.column_stack([r * np.cos(f), np.full(25, y), r * np.sin(f)])
        V = np.vstack([ring(1.0, 0.35), ring(0.94, 0.35), [[0, 1.0, 0]]])
        T = [[25 + j, j, j + 1] for j in range(24)] + [[25 + j, j + 1, 26 + j] for j in range(24)] + [[50, j + 1, j] for j in range(24)]
        w = Unroll.world(self, [(V, V[:, [0, 2]], np.array(T))])
        self.assertFalse(geometry.bevels(w, np.ones(len(T), bool)).any())

    def test_a_narrow_strip_along_an_edge_is_one(self):
        import geometry
        z = np.linspace(0, 1, 5)
        row = lambda x, y: np.column_stack([np.full(5, x), np.full(5, y), z])
        V = np.vstack([row(0, 0), row(0, 0.985), row(0.015, 1.0), row(1, 1.0)])            # a wall, a strip at 45 degrees, a top; the outside is -x and +y
        T = []
        for i in range(3):
            for j in range(4):
                k = i * 5 + j
                T += [[k, k + 1, k + 5], [k + 1, k + 6, k + 5]]
        T = np.array(T)
        w = Unroll.world(self, [(V, V[:, [2, 1]], T)])
        n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        self.assertTrue((n[:8, 0] < 0).all() and (n[16:, 1] > 0).all())
        self.assertEqual(geometry.bevels(w, np.ones(len(T), bool)).tolist(), [False] * 8 + [True] * 8 + [False] * 8)


class Doubled(unittest.TestCase):
    def quad(self, x0, x1, z0, z1, y=0.0):
        return [[x0, y, z0], [x0, y, z1], [x1, y, z1], [x1, y, z0]]

    def test_what_lies_wholly_in_another_goes_and_nothing_else(self):
        import doubled
        V = np.array(self.quad(0, 4, 0, 4) + self.quad(1, 2, 1, 2) + self.quad(3, 6, 1, 2) + self.quad(1, 2, 1, 2, 0.01) + self.quad(1, 2, 2, 3)[::-1], float)
        T = np.array([[4 * k + a for a in q] for k in range(5) for q in ((0, 1, 2), (0, 2, 3))])
        d, low = doubled.find(V, T)
        self.assertEqual(d.tolist(), [False, False, True, True, False, False, False, False, False, False])    # only the patch inside; not the half outside, the raised one, the one that faces down
        self.assertTrue(low[4:6].any())                                        # the one half outside is sunk
        self.assertFalse(low[6:].any())

    def test_sinking_goes_back_along_the_normal(self):
        import doubled
        from world import World
        w = World()
        w.V = np.array(self.quad(0, 1, 0, 1), float); w.T = np.array([[0, 1, 2], [0, 2, 3]]); w.N = w.V * 0; w.UV = w.V[:, [0, 2]]
        doubled.sink(w, np.array([1]))
        self.assertTrue(np.allclose(w.V[w.T[1]][:, 1], -0.002) or np.allclose(w.V[w.T[1]][:, 1], 0.002))
        self.assertTrue(np.allclose(w.V[w.T[0]][:, 1], 0))

    def test_of_two_the_same_one_stays(self):
        import doubled
        V = np.array(self.quad(0, 1, 0, 1) * 2, float)
        T = np.array([[0, 1, 2], [0, 2, 3], [4, 5, 6], [4, 6, 7]])
        d, low = doubled.find(V, T)
        self.assertEqual(int(low.sum()), 0)
        self.assertEqual(int(d.sum()), 2)
        self.assertAlmostEqual(sum(0.5 for k in d if not k), 1.0)


class Leaves(unittest.TestCase):
    def test_a_leaf_under_a_floor_is_buried(self):
        import leaves
        V = np.array([[0, 0, 0], [0, 0, 4], [4, 0, 4], [4, 0, 0], [0, -0.15, 0], [0, -0.15, 4], [4, -0.15, 4], [4, -0.15, 0]], float)
        T = np.array([[0, 1, 2], [0, 2, 3], [4, 5, 6], [4, 6, 7]])
        P = np.array([[1.0, 0, 1.2], [1.0, -0.15, 1.2], [3.2, 0.0, 2.0]])
        N = np.array([[0, 1.0, 0]] * 3)
        self.assertEqual(leaves.buried(P, N, V, T).tolist(), [False, True, False])


class Pruned(unittest.TestCase):
    @staticmethod
    def beam(a, b, w):
        """A square beam from a to b, w thick: its vertices and triangles."""
        a, b = np.array(a, float), np.array(b, float)
        u = (b - a) / np.linalg.norm(b - a)
        x = np.cross(u, [0.3, 0.2, 0.9])
        x *= w / 2 / np.linalg.norm(x)
        y = np.cross(u, x)
        ring = [x + y, y - x, -x - y, x - y]
        V = np.array([p + r for p in (a, b) for r in ring])
        T = [t for k in range(4) for t in ((k, (k + 1) % 4, 4 + (k + 1) % 4), (k, 4 + (k + 1) % 4, 4 + k))] + [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7)]
        return V, np.array(T)

    def test_a_bough_that_hangs_low_goes_with_its_twigs_and_leaves(self):
        import foliage
        V, T, n, parts = [], [], 0, []
        for a, b, w in (((0, 0, 0), (0, 8, 0), 0.5), ((0.1, 1.6, 0), (1.5, 8, 0), 0.4),        # the stem and a great bough that forks low
                        ((0, 4.4, 0.1), (0, 4.2, 3.0), 0.15), ((0, 4.25, 2.0), (0, 5.8, 2.4), 0.04),  # a bough that hangs low, a twig that stands up from it
                        ((0, 6.2, 0), (-3, 6.8, 0), 0.15), ((-2, 6.6, 0), (-2, 6.2, 1.0), 0.04)):     # a high bough and its twig
            v, t = self.beam(a, b, w)
            V.append(v)
            T.append(t + n)
            n += len(v)
        tree = dict(V=np.vstack(V), N=np.zeros((n, 3)), UV=np.zeros((n, 2)), T=np.vstack(T))
        card = lambda c: dict(V=np.array([c, c, c], float) + np.eye(3) * 0.1, c=np.array(c, float))
        leaves = [card((0, 4.4, 2.9)), card((0.1, 5.8, 2.5)), card((-2.6, 6.5, 0.1)), card((0, 4.9, 0.5)), card((1.2, 6.5, 0.2))]
        out, left = foliage.prune(tree, leaves, 5.0)
        self.assertEqual([round(float(c["c"][1]), 1) for c in left], [6.5, 4.9, 6.5])
        self.assertEqual(len(out["T"]), 4 * 12)
        self.assertGreater(out["V"][out["T"]].reshape(-1, 3)[:, 1].min(), -0.3)
        z = out["V"][out["T"]].reshape(-1, 3)[:, 2]
        self.assertLess(z.max(), 1.2)                                         # neither the bough nor the twig on it
        self.assertEqual(int(out["T"].max()) + 1, len(out["V"]))


class Masks(unittest.TestCase):
    def test_a_wall_that_runs_into_a_curve_has_no_foot(self):
        import masks
        n = 40
        y = np.repeat(np.linspace(4.0, 0.0, n)[:, None], 3, 1).astype(np.float32)
        ok = np.ones((n, 3), bool)
        soft = np.zeros((n, 3), bool)
        ok[30:] = False                                                       # below texel 30 the wall has become a curve
        soft[30:, 0] = True                                                   # ... in the first column only
        top, bot = np.zeros((n, 3), np.float32), np.zeros((n, 3), np.float32)
        masks.runs(y, ok, soft, top, bot)
        self.assertTrue((y[:30, 0] - bot[:30, 0] > 50).all())
        self.assertAlmostEqual(float(bot[5, 1]), float(y[29, 1]), places=5)
        self.assertAlmostEqual(float(top[5, 1]), 4.0, places=5)


    def test_a_join_in_one_surface_is_not_an_arris(self):
        import masks
        from scipy.spatial import cKDTree
        P = np.array([[0.0, 0, 0], [0.05, 0.001, 0], [1.0, 0, 0], [1.02, -0.03, 0]])
        N = np.array([[0.0, 1, 0], [0.05, 0.998, 0], [0.0, 1, 0], [1.0, 0, 0]])
        C = np.array([1, 2, 1, 3])
        f = masks.flush(cKDTree(P), N, C, P, N, C, 0.05)
        self.assertEqual(f.tolist(), [True, True, False, False])

    def test_the_floor_under_a_ramp_is_no_floor(self):
        import light
        o = np.ones((12, 12), np.float32)
        o[:5] = 0.02                                                          # under the ramp
        o[5] = 0.25                                                           # half under it
        o[9, :2] = 0.25                                                       # a corner between three walls
        c = light.covered(o, np.ones((12, 12), bool))
        self.assertTrue(c[:6].all())
        self.assertFalse(c[6:].any())


    def test_the_bake_is_kept_in_half_floats_and_read_in_whole_ones(self):
        import tempfile
        import light
        with tempfile.TemporaryDirectory() as d:
            np.save(os.path.join(d, "A_2.npy"), np.full((4, 4, 3), 0.125, np.float16))
            a = light.load(d, "A", 2)
            self.assertEqual(a.dtype, np.float32)
            self.assertTrue((a == 0.125).all())
            self.assertIsNone(light.load(d, "L", 2))

    def test_the_floor_in_a_hollow_post_is_no_floor_either(self):
        import light
        v = np.zeros((14, 14), np.float32)                                    # share of rays that meet the back of a face
        v[3:8, 3:8] = 1.0                                                     # in the post
        v[3:8, 8] = 0.45                                                      # half in it
        v[8, 3:8] = 0.08                                                      # outside, at its foot
        v[12, 2] = 0.45                                                       # sees a thin roof from below
        c = light.inside(v, np.ones((14, 14), bool))
        self.assertTrue(c[3:8, 3:9].all())
        self.assertFalse(c[8].any() or c[12].any() or c[:2].any())


class Light(unittest.TestCase):
    LOOK = dict(shade_ref=0.22, shade_lift=0.34, shade_max=3.0)

    def test_lift_only_touches_shade_and_keeps_its_order_and_colour(self):
        import light
        e = np.array([[v, v * 0.8, v * 0.6] for v in (0.0, 0.002, 0.01, 0.05, 0.2, 0.22, 1.0, 5.0)], np.float32)
        o = light.lift(e, self.LOOK)
        y = o @ np.array([0.2, 0.7, 0.1])
        self.assertTrue((np.diff(y) > 0).all())
        self.assertTrue(np.allclose(o[-2:], e[-2:]))
        self.assertTrue((o <= e * 3.0 + 1e-6).all())
        self.assertTrue(np.allclose(o[2] / o[2, 0], e[2] / e[2, 0]))


class Probes(unittest.TestCase):
    """What the shaders make of a probe (art_sh in ambient.gdshaderinc; probes.sh is the same in Python)."""
    N = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)

    def coeff(self, f):
        f = np.asarray(f, float)
        return f.mean(), np.array([(f[2 * k] - f[2 * k + 1]) * 0.5 for k in range(3)])

    def test_nobody_goes_black_beside_a_lamp(self):
        import probes
        f = [0.508, 0.081, 0.493, 0.089, 0.484, 0.055]            # measured in the undercroft, two metres from a lamp
        l0, l1 = self.coeff(f)
        self.assertLess(l0 - np.linalg.norm(l1), 0.0)               # the straight line says less than nothing on the dark side
        e = probes.sh(l0, l1, self.N)
        self.assertLess(np.abs(e - f).max(), 0.06)
        q = np.random.default_rng(1).normal(size=(500, 3))
        self.assertGreater(probes.sh(l0, l1, q / np.linalg.norm(q, axis=1)[:, None]).min(), 0.1 * l0)

    def test_open_shade_stays_what_it_was(self):
        import probes
        l0, l1 = self.coeff([0.30, 0.26, 0.38, 0.20, 0.33, 0.24])
        self.assertTrue(np.allclose(probes.sh(l0, l1, self.N), l0 + self.N @ l1, atol=1e-9))
        self.assertTrue(np.allclose(probes.sh(0.2, np.zeros(3), self.N), 0.2))

    def test_one_light_alone(self):
        import probes
        e = probes.sh(0.25, np.array([0, 0.5, 0]), self.N)
        self.assertGreater(e[2], 0.8)
        self.assertGreaterEqual(e.min(), 0.0)


class Seams(unittest.TestCase):
    def page(self, n, x0, level, chart):
        """A flat floor n texels square, one chart, one level of light."""
        j, i = np.mgrid[0:n, 0:n].astype(float)
        P = np.dstack([x0 + (i + 0.5) * 0.1, np.zeros((n, n)), (j + 0.5) * 0.1])
        N = np.zeros((n, n, 3)); N[..., 1] = 1
        v = np.full((n, n, 1), level, np.float32)
        return dict(P=P, N=N, chart=np.full((n, n), chart), valid=np.ones((n, n), bool), raw=v.copy(), out=v.copy())

    def test_two_charts_that_touch_agree_at_the_seam_and_keep_their_light_inside(self):
        import light
        a, b = self.page(20, 0.0, 1.0, 0), self.page(20, 2.0, 2.0, 0)
        a["chart"][:, -1:] = 0
        light.stitch([a, b], 0.1)
        edge = abs(a["out"][10, -1, 0] - b["out"][10, 0, 0])
        self.assertLess(edge, 0.55)                                           # was 1.0
        self.assertAlmostEqual(float(a["out"][10, 10, 0]), 1.0, places=5)
        self.assertTrue((np.diff(np.concatenate([a["out"][10, :, 0], b["out"][10, :, 0]])) > -1e-5).all())

    def test_a_wall_takes_nothing_from_the_floor(self):
        import light
        a, b = self.page(20, 0.0, 1.0, 0), self.page(20, 2.0, 5.0, 0)
        b["P"] = np.dstack([np.full((20, 20), 2.0), b["P"][..., 0] - 2.0, b["P"][..., 2]])
        b["N"][:] = (-1, 0, 0)
        light.stitch([a, b], 0.1)
        self.assertTrue(np.allclose(a["out"], 1.0, atol=1e-4))

    def test_a_small_chart_takes_the_average_of_its_samples(self):
        import light
        a = self.page(8, 0.0, 1.0, 0)
        rng = np.random.default_rng(2)
        a["raw"] = rng.choice([0.0, 2.0], (8, 8, 1)).astype(np.float32)       # noisy samples, mean 1
        a["out"] = np.full((8, 8, 1), 7.0, np.float32)                        # what the denoiser made of them
        light.stitch([a], 0.1)
        self.assertLess(abs(float(a["out"][4, 4, 0]) - 1.0), 0.45)
        self.assertLess(a["out"].std(), 0.45)


class Fights(unittest.TestCase):
    """Two faces in one plane, and drawn texels that are black."""

    def two(self, dy, turn=False, shift=0.0):
        q = np.array([[0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1]], float)
        V = np.vstack([q, q * [0.5, 1, 0.5] + [0.2 + shift, dy, 0.2]])
        t = np.array([[0, 2, 1], [0, 3, 2], [4, 6, 5], [4, 7, 6]])
        if turn:
            t[2:] = t[2:][:, ::-1]
        return V, t

    def test_a_face_in_the_plane_of_another_is_found(self):
        import zfight
        for dy in (0.0, 0.0005, 0.0019, -0.0019):
            r = zfight.pairs(*self.two(dy), tol=0.002)
            self.assertAlmostEqual(sum(q["area"] for q in r), 0.25, delta=0.03, msg=str(dy))
            self.assertLess(abs(r[0]["gap"] - abs(dy)), 2e-4)

    def test_what_lies_apart_or_back_to_back_or_side_by_side_is_not(self):
        import zfight
        self.assertEqual(zfight.pairs(*self.two(0.004), tol=0.002), [])
        self.assertEqual(zfight.pairs(*self.two(0.0, turn=True), tol=0.002), [])
        self.assertEqual(zfight.pairs(*self.two(0.0, shift=0.8), tol=0.002), [])

    def test_what_is_left_of_two_in_one_plane_is_sunk(self):
        import doubled
        import zfight
        w = World()
        w.V, w.T = self.two(0.0)
        w.N, w.UV = np.zeros_like(w.V), np.zeros((len(w.V), 2))
        low = zfight.leftover(w.V, w.T)
        self.assertEqual(sorted(low.tolist()), [2, 3])                          # the small face goes down, the big one stays
        doubled.sink(w, low)
        self.assertEqual(zfight.pairs(w.V, w.T, tol=0.0018), [])

    def test_added_things_do_not_lie_in_the_level(self):
        import zfight
        V, T = self.two(0.0)
        level = dict(V=V[:4], T=T[:2])
        for by in (-0.002, 0.0015):                                             # a block's face goes back behind the wall, a film comes off it
            n = np.array([[0, 1.0, 0]] * 4)
            e = dict(V=V[4:].copy(), T=T[2:] - 4, N=n, UV=np.zeros((4, 2)), COL=np.zeros((4, 4)), slot=np.zeros(2, int), slots=np.array(["x"]))
            k = zfight.settle(e, level, by)
            self.assertEqual(k, 2)
            self.assertEqual(len(e["V"]), len(e["N"]))
            np.testing.assert_allclose(e["V"][e["T"].ravel()][:, 1], by, atol=1e-9)
            self.assertEqual(len(e["slot"]), 2)

    def test_black_texels_under_things_are_nobodys_light(self):
        import light
        raw = np.full((24, 24, 9), 0.5, np.float32)
        raw[8:12, 8:12] = 0.0
        chart = np.zeros((24, 24), np.int32)
        valid = np.ones((24, 24), bool)
        v = light.unlit(raw, chart, valid)
        self.assertTrue(v[8:12, 8:12].all())
        self.assertEqual(int(v.sum()), 16)
        # the whole of it, however wide: what is healed along its edge would only make the next texels in black beside lit ones
        raw = np.full((120, 120, 9), 0.5, np.float32)
        raw[20:100, 20:100] = 0.0
        chart, valid = np.zeros((120, 120), np.int32), np.ones((120, 120), bool)
        v = light.unlit(raw, chart, valid)
        self.assertTrue(v[20:100, 20:100].all())
        self.assertEqual(int(v.sum()), 80 * 80)
        # an island of it in the middle of texels that are known to be hidden
        raw = np.full((120, 120, 9), 0.5, np.float32)
        valid = np.ones((120, 120), bool)
        valid[20:100, 20:100] = False
        valid[50:70, 50:70] = True
        raw[50:70, 50:70] = 0.0
        v = light.unlit(raw, chart, valid)
        self.assertTrue(v[50:70, 50:70].all())
        self.assertEqual(int(v.sum()), 400)
        raw[50:70, 50:70] = 0.1                                                 # some light gets there: it stays
        self.assertFalse(light.unlit(raw, chart, valid).any())
        valid[:] = True
        # and no chart that is dark as a whole
        raw[:, 60:] = 0.0
        chart[:, 60:] = 1
        raw[:, :60] = 0.5
        self.assertFalse(light.unlit(raw, chart, valid).any())

    def test_only_what_is_near_is_asked(self):
        import zfight
        rng = np.random.default_rng(5)
        c = rng.uniform(-20, 20, (4000, 1, 3))
        p = c + rng.normal(0, 0.4, (4000, 3, 3))
        q = rng.uniform(-3, 3, (40, 1, 3)) + rng.normal(0, 0.3, (40, 3, 3))
        m = zfight.beside(p, q, 0.25)
        lo, hi, lo2, hi2 = p.min(1), p.max(1), q.min(1), q.max(1)
        touch = ((lo[:, None] <= hi2[None] + 0.01) & (hi[:, None] >= lo2[None] - 0.01)).all(2).any(1)
        self.assertFalse((touch & ~m).any())                                    # none is missed
        self.assertLess(m.sum(), 0.2 * len(p))                                  # and most are left out

    def test_what_is_hidden_takes_the_light_of_its_own_chart(self):
        import light
        im = np.zeros((20, 60, 1), np.float32)
        chart = np.full((20, 60), -1, np.int32)
        chart[2:18, 2:40] = 0
        chart[2:18, 44:58] = 1
        ok = chart >= 0
        im[chart == 0] = 1.0                                                    # chart 1 is dark as a whole
        ok[2:18, 20:40] = False                                                 # half of chart 0 lies under something, nearer to chart 1
        out = light.grow_fill(im, ok, chart=chart)
        np.testing.assert_allclose(out[2:18, 2:40], 1.0, atol=1e-5)
        np.testing.assert_allclose(out[2:18, 44:58], 0.0, atol=1e-5)

    def test_points_come_in_pieces_and_are_all_there(self):
        """All of them at once were more than four gigabytes (Nov 27 15:26: other programs' memory went out to swap)."""
        import zfight
        rng = np.random.default_rng(1)
        p = rng.uniform(0, 1, (4000, 1, 3)) * 40 + rng.uniform(-1.5, 1.5, (4000, 3, 3))
        A = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
        was, zfight.AT_ONCE = zfight.AT_ONCE, 60000
        try:
            n, area = 0, 0.0
            for P, I, W in zfight.pieces(p, A):
                self.assertLessEqual(len(P), 62000)
                n += len(P)
                area += W.sum()
            self.assertGreater(n, 200000)
            self.assertAlmostEqual(area, A.sum(), delta=1e-6 * A.sum())
        finally:
            zfight.AT_ONCE = was

    def test_a_black_texel_among_lit_ones_is_found_and_a_black_room_is_not(self):
        import zfight
        L = np.full((20, 20), 0.5, np.float32)
        chart = np.zeros((20, 20), np.int32)
        L[:, 10:] = 1e-4                                                        # a room without light: a chart of its own
        chart[:, 10:] = 1
        L[4:7, 3:6] = 1e-4
        b = zfight.black(L, chart)
        self.assertTrue(b[4:7, 3:6].all())
        self.assertEqual(int(b.sum()), 9)


class Tar(unittest.TestCase):
    def test_a_poured_crack_is_a_band_that_wanders_and_is_worn(self):
        import decals
        for seed in range(4):
            a = decals.tar_line(1024, 164, seed, 0.21, 2.3)
            self.assertEqual(a.shape, (1024, 164))
            self.assertTrue((a >= 0).all() and (a <= 1).all())
            self.assertEqual(float(a[:, [0, 1, -2, -1]].max()), 0.0)             # nothing is cut off at the sides of its cell
            self.assertLess(float(a[[0, -1]].max()), 0.05)                       # nor at the ends
            wide = (a > 0.4).sum(1)[60:-60]
            self.assertTrue(0.12 * 164 < wide.mean() < 0.32 * 164, wide.mean())
            self.assertGreater(wide.std() / wide.mean(), 0.08)                   # uneven
            mid = np.array([np.average(np.arange(164), weights=r + 1e-6) for r in a[60:-60]])
            self.assertGreater(np.ptp(mid), 0.05 * 164)                          # it wanders
            core = a[(a > 0.1)]
            self.assertGreater(float(core.std()), 0.12)                          # worn in places, not one flat tone


class Built(unittest.TestCase):
    """Rules about what was built (skipped when nothing is)."""

    def setUp(self):
        import json
        from world import LEVEL, WORK
        self.geo = os.path.join(WORK, "geo")
        if not os.path.exists(os.path.join(self.geo, "world.npz")) or not os.path.exists(os.path.join(LEVEL, "col.bin")):
            self.skipTest("not built")

    def test_nothing_solid_stands_proud_near_where_people_ride(self):
        """Within 4 m of rideable ground nothing added stands more than 5 cm off the level's collision (soft plants excepted)."""
        import proud
        lines = []
        for f, slots, p, off, d, n in proud.find(self.geo):
            if f == "extra_outside.npz":
                continue                                                      # (drawn after the game's own level, which is newer than the art's copy: test_outside.py holds it to 2 cm)
            for sl, x, o in zip(slots, p, off):
                if f == "extra_trees.npz" and (sl in ("needles", "foliage") or x[1] > self.foot(x) + 2.9):
                    continue                                                  # crowns
                lines.append("%s %s %s %.2f" % (f, sl, np.round(x, 2).tolist(), o))
        self.assertEqual(lines[:12], [], "%d points" % len(lines))

    def test_the_gates_have_their_iron(self):
        """Bars and rivets on the sluice gates, which one rides over, 2 cm proud at most; what lifts them hangs at least 4 m over the ground before them."""
        import json
        d = json.load(open(os.path.join(self.geo, "dress.json")))["notes"]
        self.assertGreater(d.get("rivets on the gates", 0), 250)
        self.assertGreaterEqual(d.get("hoists over the gates", 0), 4)
        z = np.load(os.path.join(self.geo, "extra_dress.npz"), allow_pickle=True)
        V = z["V"]
        k = (V[:, 0] > 46) & (V[:, 0] < 66) & (V[:, 2] > -52.25) & (V[:, 2] < -49.5) & (V[:, 1] > 5.02)
        low = V[k & (V[:, 1] < 8.95)]
        self.assertGreater(len(low), 2000)
        self.assertLess(low[:, 2].max() + 52.2, 0.035)
        self.assertGreater(V[k][:, 2].max() + 52.2, 1.2)

    def test_lamps_that_wait_have_rings_and_no_glass(self):
        import lamps
        z = np.load(os.path.join(self.geo, "extra_dress.npz"), allow_pickle=True)
        S = list(z["slots"])
        for x, zz in lamps.AHEAD:
            near = np.hypot(z["V"][:, 0] - x, z["V"][:, 2] - zz) < 0.2
            t = near[z["T"]].all(1)
            self.assertGreater((t & (z["slot"] == S.index("steel_dark"))).sum(), 60)
            self.assertEqual((t & (z["slot"] == S.index("glow"))).sum(), 0)

    def placed(self, name):
        """4 x 3 (rows: the model's x, y, z axes and its place) of every instance of a placed model."""
        import json
        f = os.path.join(self.geo, "props_models.json")
        if not os.path.exists(f):
            self.skipTest("not built")
        q = [x for g in json.load(open(f))["groups"] if g["name"] == name for x in g["xforms"]]
        x = np.array(q).reshape(-1, 12)
        return [(np.array(r[:9]).reshape(3, 3), np.array(r[9:])) for r in x]

    def test_lamp_posts_are_drawn_where_they_are_solid(self):
        import json
        lamps = json.load(open(os.path.join(self.geo, "world.json")))["info"]["lamps"]
        z = np.load(os.path.join(self.geo, "lod", "street_lamp_iron.npz"))
        V = np.vstack([z[k] for k in z.files if k.endswith("|V") and k.split("|")[1] == "0"])
        foot = V[V[:, 1] < 0.3]
        mid = (foot.min(0) + foot.max(0)) / 2
        mid[1] = 0.0
        drawn = np.array([p + B @ mid for B, p in self.placed("street_lamp_iron")])
        self.assertEqual(len(drawn), len(lamps))
        for l in lamps:
            self.assertLess(np.hypot(drawn[:, 0] - l["pos"][0], drawn[:, 2] - l["pos"][2]).min(), 0.02)

    def test_trees_are_drawn_where_they_are_solid(self):
        """Up to 2.9 m over its foot a plaza tree's bark as it is drawn near by lies within 3 cm of what is solid, and what is solid within 3 cm of that."""
        import json
        import geometry
        import proud
        from foliage import yaw
        col, tri = geometry.collision()
        solid = np.vstack([tri[a:a + n] for o in col["objects"] if o["name"] == "Tree" for a, n in o["ranges"]])
        z = np.load(os.path.join(self.geo, "trees.npz"))
        place = [q for q in json.load(open(os.path.join(self.geo, "trees.json"))) if q.get("near")]
        self.assertEqual(len(place), 6)
        stem = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "level", "trunk.json")))
        hid = np.array(stem["V"])[stem["inside"]]                             # middles of the lids inside the wood
        worst, back = [], []
        for q in place:
            V = (z["%d_0_bark_V" % q["v"]] * q["s"]) @ yaw(q["a"]).T + np.array(q["p"])
            D = V[z["%d_0_bark_T" % q["v"]]]
            D = D[D[:, :, 1].min(1) < q["p"][1] + 3.5]
            near = min(np.split(solid, len(place)), key=lambda b: np.linalg.norm(b.reshape(-1, 3)[b.reshape(-1, 3)[:, 1].argmin()] - q["p"]))     # its own, one after the other in there
            p = np.unique(D.reshape(-1, 3).round(4), axis=0)
            worst.append(proud.distance(p[(p[:, 1] < q["p"][1] + 2.9) & (p[:, 1] > q["p"][1] + 0.2)], near).max())    # (its foot is 0.2 m under the floor, and since n14 nothing of what is solid is: scenery.unburied)
            s = np.unique(near.reshape(-1, 3).round(4), axis=0)
            h = (hid * ([-1, 1, 1] if q["v"] == 1 else [1, 1, 1]) * q["s"]) @ yaw(q["a"]).T + np.array(q["p"])      # (the second model is the first in a mirror)
            s = s[np.linalg.norm(s[:, None] - h[None], axis=2).min(1) > 0.002]
            back.append(proud.distance(s[(s[:, 1] < q["p"][1] + 2.9) & (s[:, 1] > q["p"][1] + 0.1)], D).max())
        self.assertLess(max(worst), 0.03, (np.round(worst, 3).tolist(), np.round(back, 3).tolist()))
        self.assertLess(max(back), 0.03, np.round(back, 3).tolist())

    def test_nothing_grows_in_the_air_over_the_river(self):
        from land import Land
        land = Land()
        p = np.array([p for _, p in self.placed("shrub_02")])
        g = land.h(p[:, 0], p[:, 2])
        self.assertGreater(g.min(), land.y + 1.5)
        self.assertLess((p[:, 1] - g).max(), 6.0)                              # its foot is behind the wall it looks over

    def test_the_far_land_keeps_behind_the_walls(self):
        z = np.load(os.path.join(self.geo, "skin_land.npz"), allow_pickle=True)
        from land import Land
        land = Land()
        V = z["V"][np.unique(z["T"])]
        inside = (V[:, 0] > land.lo[0] + 0.02) & (V[:, 0] < land.hi[0] - 0.02) & (V[:, 2] > land.lo[2] + 0.5) & (V[:, 2] < land.hi[2] - 0.7)
        self.assertEqual(int(inside.sum()), 0)

    def test_the_bake_tells_inside_from_outside(self):
        """Floors run on under what stands on them, walls into the ground: several per cent of all texels and probes lie inside something."""
        import json
        from world import WORK
        for f in ("light.json", "vol.json"):
            self.assertGreater(json.load(open(os.path.join(WORK, "light", f))).get("inside", 0.0), 0.03, f)

    def foot(self, x):
        """Height of the nearest tree's foot."""
        import json
        t = json.load(open(os.path.join(self.geo, "trees.json")))
        return min(t, key=lambda q: np.hypot(q["p"][0] - x[0], q["p"][2] - x[2]))["p"][1]


class Contact(unittest.TestCase):
    """The shade a man lies in: the sums of the world's shader against rays (contact.py)."""

    @classmethod
    def setUpClass(cls):
        import contact
        cls.c = contact
        cls.poses = json.load(open(os.path.join(HERE, "poses.json")))

    def test_a_tube_keeps_off_what_rays_say(self):
        c = self.c
        rng = np.random.default_rng(4)
        P = np.stack([rng.uniform(-0.6, 0.6, 40), np.zeros(40), rng.uniform(-0.6, 0.6, 40)], 1)
        N = np.tile([0.0, 1.0, 0.0], (40, 1))
        H = c.rays(4000)
        for _ in range(6):
            a = np.array([rng.uniform(-0.3, 0.3), rng.uniform(0.12, 0.5), rng.uniform(-0.3, 0.3)])
            b = a + np.array([rng.uniform(-0.4, 0.4), rng.uniform(-0.05, 0.3), rng.uniform(-0.4, 0.4)])
            b[1] = max(b[1], 0.12)
            R = 0.06
            got = c.tube(P, N, a, b, R)
            d = (b - a) / np.linalg.norm(b - a)
            for i in range(len(P)):
                q = P[i] - a
                A = 1 - (H @ d) ** 2
                B = H @ q - (H @ d) * (q @ d)
                C = q @ q - (q @ d) ** 2 - R * R
                h = B * B - A * C
                t = np.where(h >= 0, (-B - np.sqrt(np.maximum(h, 0))) / np.maximum(A, 1e-9), -1)
                y = q @ d + t * (H @ d)
                true = ((t > 0) & (y > 0) & (y < np.linalg.norm(b - a))).mean()
                self.assertLess(abs(min(true, c.CAP) - got[i]), 0.06, (a, b, P[i]))

    def test_the_ground_beside_him_is_as_dark_as_rays_say(self):
        c = self.c
        for name, B in self.poses.items():
            G = c.grid(B, B["ground"], step=0.15)
            N = np.tile([0.0, 1.0, 0.0], (len(G), 1))
            t = c.truth(G, N, B, 500)
            new = float(np.sqrt(((c.new(G, N, B) - t) ** 2).mean()))
            old = float(np.sqrt(((c.old(G, N, B) - t) ** 2).mean()))
            self.assertLess(new, 0.07, name)
            self.assertLess(new, old * 0.6, name)

    def test_hands_and_feet_on_the_ground_show_it(self):
        c = self.c
        for name, B in self.poses.items():
            P, what = c.spots(B, B["ground"])
            N = np.tile([0.0, 1.0, 0.0], (len(P), 1))
            if not len(P):
                continue
            t, n = c.truth(P, N, B, 900), c.new(P, N, B)
            for key in set(what):
                if key[1] > 0.06 or key[0] in ("Hips", "Head"):
                    continue
                m = [i for i, w in enumerate(what) if w == key]
                self.assertGreater(1 - n[m].mean(), 0.6 * (1 - t[m].mean()), (name, key))

    def test_his_soft_shadow_under_a_wide_light(self):
        """body_cast: against rays of a light as wide as a window or a strip of sky; from above, and from a side."""
        c = self.c
        for name, B in self.poses.items():
            G = c.grid(B, B["ground"], half=1.4, step=0.14)
            for d in ((0.0, 1.0, 0.0), (0.5, 0.8, 0.2), (-0.7, 0.55, -0.3)):
                t, got = c.truth_cast(G, d, B), c.cast(G, d, B)
                self.assertLess(float(np.sqrt(((got - t) ** 2).mean())), 0.16, (name, d))
                dark = t > 0.6
                if dark.sum() > 3:
                    self.assertGreater(got[dark].mean(), 0.42, (name, d))      # it is there
                self.assertLess(got[t < 0.01].mean(), 0.06, (name, d))         # and where he is not in the way it is not

    def test_no_smudge_on_a_wall(self):
        c = self.c
        for name, B in self.poses.items():
            h = np.array(B["Hips"], float)
            for dist in (0.25, 0.45):
                Y, Z = np.meshgrid(np.arange(B["ground"] + 0.1, B["ground"] + 1.8, 0.1), np.arange(-0.8, 0.81, 0.1))
                W = np.stack([np.full(Y.size, h[0] - dist), Y.ravel(), h[2] + Z.ravel()], 1)
                N = np.tile([1.0, 0.0, 0.0], (len(W), 1))
                self.assertLess(1 - c.new(W, N, B).min(), 0.46, (name, dist))

    def test_the_game_says_the_same(self):
        """follow.gd holds the same tubes as the sums here."""
        import re
        s = open(os.path.join(HERE, "..", "..", "game", "src", "art", "follow.gd")).read()
        got = [(a, b, float(r), float(m)) for a, b, r, m in re.findall(r'\["(\w+)", "(\w+)", ([\d.]+), ([\d.]+)\]', s)]
        self.assertEqual(got, [(a, b, r, m) for a, b, r, m in self.c.TUBES])
        balls = [float(x) for x in re.findall(r'\["Hips", "", ([\d.]+)\]', s) + re.findall(r'HANDS\[\d\]\[1\], ([\d.]+)\]', s)]
        self.assertEqual(balls, [r for _, r in self.c.BALLS])
        self.assertIn("const DECK := [%.2f, %.3f, %.3f]" % self.c.BOARD, s)


class Joints(unittest.TestCase):
    """The end of a block is a face, not a joint (critic, round 1, 144)."""

    @unittest.skipUnless(os.path.exists(os.path.join(WORK, "geo", "world.npz")), "no geometry built")
    def test_no_face_lies_in_a_joint(self):
        import joints
        g, info, part, A, _ = joints.measure()
        self.assertEqual(int((part > 0.5).sum()), 0)
        plain, A, _, _ = joints.painted(g, info, None)
        self.assertGreater(A[plain > 0.5].sum(), 1.0)                     # there are ends that fall on a joint: the shader has to see to it


if __name__ == "__main__":
    unittest.main()
