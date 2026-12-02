"""What every piece of the kit must be, written before the kit."""
import math
import os
import struct
import json
import tempfile
import unittest

import numpy as np

import geo
import kit
import mesh
import edgefind
import export


def facet_turn(P):
    """Largest angle in degrees between consecutive segments of a polyline."""
    d = np.diff(np.asarray(P, float), axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    c = np.clip((d[:-1] * d[1:]).sum(1), -1, 1)
    return math.degrees(np.arccos(c).max()) if len(c) else 0.0


def edge_counts(v, t):
    w, inv = mesh.weld(v)
    tt = inv[t]
    cnt = {}
    for a, b, c in tt:
        for e in ((a, b), (b, c), (c, a)):
            k = (min(e), max(e))
            cnt.setdefault(k, []).append(e)
    return cnt


def volume(v, t):
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    return float((a * np.cross(b, c)).sum() / 6.0)


class Paths(unittest.TestCase):
    def test_fillet_is_tangent_and_offsets_keep_radius(self):
        p = geo.path([(0, 0), (10, 0, 3), (10, 10)])
        self.assertLess(facet_turn(p.pts), geo.STEP + 0.05)
        c = np.array([7.0, 3.0])
        for d in (-1.0, 0.0, 1.5):
            q = p.offset(d)
            r = np.linalg.norm(q - c, axis=1)
            arc = [x for x, pt in zip(r, p.pts) if pt[0] > 7.001 and pt[1] < 2.999]
            self.assertGreater(len(arc), 10)
            self.assertLess(max(arc) - min(arc), 1e-9)
            self.assertAlmostEqual(arc[0], 3.0 - d, places=9)
        self.assertTrue(np.allclose(p.pts[0], (0, 0)) and np.allclose(p.pts[-1], (10, 10)))

    def test_mitre_keeps_distance(self):
        p = geo.path([(0, 0), (10, 0), (10, 10)])
        q = p.offset(2.0)
        self.assertTrue(np.allclose(q[1], (8, 2)))

    def test_closed_path_wraps(self):
        p = geo.path([(0, 0, 1), (10, 0, 1), (10, 6, 1), (0, 6, 1)], closed=True)
        self.assertAlmostEqual(p.L, 2 * (10 + 6) - 8 + 2 * math.pi, delta=0.01)
        self.assertTrue(p.closed)
        self.assertGreater(geo.area(p.pts), 0)


class Profiles(unittest.TestCase):
    def test_quarter(self):
        q = geo.prof_quarter(2.9, 84)
        self.assertTrue(np.allclose(q[0], (0, 0)))
        self.assertAlmostEqual(q[-1][1], 2.9 * (1 - math.cos(math.radians(84))), places=6)
        self.assertLess(facet_turn(q), 2.25)
        d = q[1] - q[0]
        self.assertLess(math.degrees(math.atan2(d[1], d[0])), 1.2)
        self.assertGreaterEqual(len(q) - 1, 38)

    def test_ramp_has_the_height_and_the_length_it_was_asked_for(self):
        for h, run, r in ((1.0, 4.9, 3.6), (1.0, 3.0, 1.5), (0.5, 6.0, 4.0)):
            p = geo.prof_ramp(h, run, r)
            self.assertAlmostEqual(p[-1][0], run, places=6)
            self.assertAlmostEqual(p[-1][1], h, places=6)
            a = np.degrees(np.arctan2(np.diff(p[:, 1]), np.diff(p[:, 0])))
            self.assertLess(a[0], 2.5)
            self.assertLess(a[-1], 2.5)
            self.assertLess(facet_turn(p), 2.5)
            self.assertTrue((np.diff(p[:, 0]) > 0).all())
        a = np.degrees(np.arctan2(*np.diff(geo.prof_ramp(1.0, 4.9, 3.6), axis=0).T[::-1]))
        self.assertLess(a.max(), 16.0)                        # can be pushed up

    def test_apron_bank_is_smooth_and_the_right_height(self):
        p = geo.prof_apron(2.4, 0.5, 4.5, 28.0, 2.5, 1.5)
        self.assertAlmostEqual(p[-1][1], 2.4, places=6)
        self.assertLess(facet_turn(p), 2.5)
        a = np.degrees(np.arctan2(np.diff(p[:, 1]), np.diff(p[:, 0])))
        self.assertAlmostEqual(a.max(), 28.0, places=1)
        gentle = p[:-1][a < 4.6]
        self.assertGreater(gentle[:, 1].max(), 0.4)           # the apron carries the first half metre

    def test_bank_is_smooth_and_the_right_height(self):
        b = geo.prof_bank(2.4, 30, rf=2.0, rc=1.2)
        self.assertAlmostEqual(b[-1][1], 2.4, places=6)
        self.assertLess(facet_turn(b), 2.25)
        s = np.diff(b, axis=0)
        ang = np.degrees(np.arctan2(s[:, 1], s[:, 0]))
        self.assertAlmostEqual(ang.max(), 30.0, places=4)
        self.assertLess(ang[0], 1.2)
        self.assertLess(ang[-1], 1.2)

    def test_resample_keeps_ends(self):
        b = geo.prof_bank(2.4, 30, rf=2.0, rc=0)
        r = geo.resample(b, 60)
        self.assertEqual(len(r), 60)
        self.assertTrue(np.allclose(r[0], b[0]) and np.allclose(r[-1], b[-1]))


class Blends(unittest.TestCase):
    """Profiles that turn into one another along a wall must stay as smooth as either of them."""

    def blend(self):
        R = 2.6 / (1 - math.cos(math.radians(84)))
        return geo.Blend(2.6, geo.quarter_pieces(R, 84), geo.bank_pieces(2.6, 32, 1.2, 1.0)), R

    def test_ends_are_the_exact_profiles(self):
        b, R = self.blend()
        q = b.prof((1, 0))
        self.assertTrue(np.allclose(q[0], 0.0))
        self.assertAlmostEqual(q[-1][1], 2.6, places=9)
        self.assertLess(np.abs(np.hypot(q[:, 0], q[:, 1] - R) - R).max(), 1e-6)
        self.assertAlmostEqual(q[-1][0], R * math.sin(math.radians(84)), places=6)
        k = b.prof((0, 1))
        e = geo.prof_bank(2.6, 32, 1.2, 1.0, step=0.05)
        self.assertAlmostEqual(k[-1][0], e[-1][0], delta=1e-3)
        self.assertLess(np.abs(np.interp(k[:, 0], e[:, 0], e[:, 1]) - k[:, 1]).max(), 1e-3)

    def test_every_blend_has_small_facets_the_same_height_and_a_flat_foot(self):
        b, _ = self.blend()
        for t in np.linspace(0, 1, 23):
            p = b.prof((1 - t, t))
            self.assertEqual(len(p), b.n)
            self.assertAlmostEqual(p[-1][1], 2.6, places=9)
            self.assertLess(facet_turn(np.column_stack([p, np.zeros(len(p))])), 2.3)
            d = p[1] - p[0]
            self.assertLess(math.degrees(math.atan2(d[1], d[0])), 1.3)

    def test_extra_straight_at_the_top(self):
        b = geo.Blend(3.2, geo.quarter_pieces(3.2, 84, h=3.2))
        p = b.prof((1,))
        self.assertAlmostEqual(p[-1][1], 3.2, places=9)
        d = p[-1] - p[-2]
        self.assertAlmostEqual(math.degrees(math.atan2(d[1], d[0])), 84.0, places=3)

    def test_a_wall_that_changes_is_smooth_everywhere(self):
        b, _ = self.blend()
        xs = geo.stations(0.0, 6.0, 84.0)
        self.assertTrue(abs(xs[0]) < 1e-12 and abs(xs[-1] - 6.0) < 1e-12)
        self.assertLess(len(xs), 90)
        w = kit.World()
        z = w.zone("t")
        prof = np.array([b.prof((1 - t, t)) for t in geo.smooth01(xs / 6.0)])
        z.sweep(geo.poly_path([(x, 0.0) for x in xs]), prof, "conc_smooth", lip=True)
        v, t, _ = z.col_soup()
        n = mesh.tri_normals(v, t)
        own = {}
        worst = 0.0
        for i, q in enumerate(t):
            for e in ((q[0], q[1]), (q[1], q[2]), (q[2], q[0])):
                k = (min(e), max(e))
                if k in own:
                    c = float(np.clip(n[own[k]] @ n[i], -1, 1))
                    worst = max(worst, math.degrees(math.acos(c)))
                else:
                    own[k] = i
        self.assertLess(worst, 2.5)


class Strips(unittest.TestCase):
    """Two walls cut at different heights are joined by a strip that uses the points of both."""

    def test_strip_joins_two_samplings_of_one_wall(self):
        q1 = geo.prof_quarter(2.0, 84, step=2.1)
        q2 = geo.prof_quarter(2.0, 84, step=3.3)
        w = kit.World()
        z = w.zone("t")
        z.sweep(geo.path([(0, 0), (4, 0)]), q1, "conc_smooth", lip=True)
        z.sweep(geo.path([(4.1, 0), (8, 0)]), q2, "conc_smooth", lip=True)
        W = q1[-1][0]
        a = np.column_stack([np.full(len(q1), 4.0), q1[:, 0] - W, q1[:, 1]])
        b = np.column_stack([np.full(len(q2), 4.1), q2[:, 0] - W, q2[:, 1]])
        z.zip_strip(a, b, "conc_smooth")
        v, t, _ = z.col_soup()
        cnt = edge_counts(v, t)
        # open edges only round the outside: nothing open inside the joint
        for (i, j), e in cnt.items():
            if len(e) == 1:
                w_, inv = mesh.weld(v)
                p, r = w_[i], w_[j]
                inside = 3.99 < p[0] < 4.11 and 3.99 < r[0] < 4.11 and 0.01 < p[2] < 1.78 and 0.01 < r[2] < 1.78
                self.assertFalse(inside, "open edge at %s" % (p,))
        n = mesh.tri_normals(v, t)
        self.assertGreater(n[:, 2].min(), 0.05)
        c = v[t].mean(1)
        k = (c[:, 0] > 4.0) & (c[:, 0] < 4.1)
        self.assertGreater(k.sum(), 60)
        # the strip lies on the same quarter pipe
        r = np.hypot(c[k][:, 1] + W, c[k][:, 2] - 2.0)
        self.assertLess(np.abs(r - 2.0).max(), 0.002)
        self.assertLess(np.abs(n[k][:, 0]).max(), 0.03)


class Sheets(unittest.TestCase):
    def test_sheet_with_hole(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(5.0)
        sh.area([(0, 0), (20, 0), (20, 10), (0, 10)], "conc_slab")
        sh.area([(0, 0), (20, 0), (20, 1), (0, 1)], "granite")
        hole = geo.circle(10, 5, 2, 48)
        sh.hole(hole)
        sh.build()
        v, t, s = z.col_soup()
        a = mesh.tri_area(v, t).sum()
        self.assertAlmostEqual(a, 200 - abs(geo.area(hole)), places=4)
        self.assertTrue(np.allclose(v[:, 2], 5.0))
        self.assertEqual(set(s), {"smooth", "granite"})
        c = v[t].mean(1)
        self.assertGreater(np.hypot(c[:, 0] - 10, c[:, 1] - 5).min(), 1.0)
        # every hole point is a vertex of the sheet, exactly
        vs = {(round(x, 9), round(y, 9)) for x, y, _ in v}
        for p in hole:
            self.assertIn((round(p[0], 9), round(p[1], 9)), vs)
        n = mesh.tri_normals(v, t)
        self.assertGreater(n[:, 2].min(), 0.999)


class Solids(unittest.TestCase):
    def test_prism_closed_and_bevel_inside(self):
        w = kit.World()
        z = w.zone("t")
        z.prism([(0, 0), (4, 0), (4, 1), (0, 1)], 0, 0.5, "granite", bottom=True, bevel=0.012, corner_r=0.015)
        v, t, _ = z.col_soup()
        self.assertTrue(all(len(x) == 2 for x in edge_counts(v, t).values()))
        self.assertAlmostEqual(volume(v, t), 2.0, places=6)
        vv, vt = z.vis_soup()
        self.assertLess(np.abs(volume(vv, vt) - 2.0), 0.02)
        self.assertLessEqual(vv[:, 2].max(), 0.5 + 1e-9)
        self.assertGreaterEqual(vv[:, 0].min(), -1e-9)

    def test_sloped_prism(self):
        w = kit.World()
        z = w.zone("t")
        z.prism([(0, 0), (4, 0), (4, 1), (0, 1)], 0, lambda x, y: 1.0 + 0.5 * x, "granite", bottom=True)
        v, t, _ = z.col_soup()
        self.assertAlmostEqual(volume(v, t), 4 * 1.0 + 0.5 * 8, places=6)

    def test_extrude_along_path_is_closed_with_outward_faces(self):
        w = kit.World()
        z = w.zone("t")
        z.extr([(0, 0, 0), (10, 0, 0), (10, 10, 2)], [(-0.2, -0.1), (0.2, -0.1), (0.2, 0.45), (-0.2, 0.45)], "granite")
        v, t, _ = z.col_soup()
        self.assertTrue(all(len(x) == 2 for x in edge_counts(v, t).values()))
        self.assertGreater(volume(v, t), 0)

    def test_stairs(self):
        w = kit.World()
        z = w.zone("t")
        z.stairs((0, 0, 2.4), (0, -1), 6.0, 8, 0.15, 0.34, "granite")
        v, t, _ = z.col_soup()
        n = mesh.tri_normals(v, t)
        tops = v[t[n[:, 2] > 0.99]].mean(1)[:, 2]
        self.assertEqual(len(set(np.round(tops, 3))), 8)          # the top tread and seven steps
        self.assertAlmostEqual(max(tops), 2.4, places=6)
        self.assertAlmostEqual(min(tops), 2.4 - 7 * 0.15, places=6)
        self.assertAlmostEqual(v[:, 1].min(), -7 * 0.34, places=6)
        # the picture's last riser stands on the floor: from above there is no slot between it and the floor that begins at the foot
        vv = z.vis_soup()[0]
        low = np.abs(vv[:, 2] - (2.4 - 8 * 0.15)) < 1e-6
        self.assertTrue(low.any())
        self.assertAlmostEqual(vv[low, 1].min(), -7 * 0.34, places=6)

    def test_nosings_show_from_above(self):
        """ref 05: a dark steel strip along every step, five centimetres of it on the tread."""
        w = kit.World()
        z = w.zone("t")
        z.stairs((0, 0, 2.4), (0, -1), 6.0, 8, 0.15, 0.34, "granite", nose_mat="steel_nosing")
        area = 0.0
        for q in z.vis:
            if "steel_nosing" not in q["mats"]:
                continue
            t = q["t"][q["tm"] == q["mats"].index("steel_nosing")]
            n = mesh.tri_normals(q["v"], t)
            a = mesh.tri_area(q["v"], t)
            area += a[n[:, 2] > 0.99].sum()
            self.assertLess(q["v"][t][:, :, 2].max(), 2.4 + 1e-6)          # flush: nothing sticks up out of the tread
        self.assertTrue(8 * 6.0 * 0.035 < area < 8 * 6.0 * 0.06, area)

    def test_tube_is_closed_round_and_straight(self):
        w = kit.World()
        z = w.zone("t")
        z.tube([(0, 0, 1), (5, 0, 1), (5, 5, 1)], 0.03, "steel_dark", sides=12)
        v, t, _ = z.col_soup()
        self.assertTrue(all(len(x) == 2 for x in edge_counts(v, t).values()))
        self.assertGreater(volume(v, t), 0)
        d = np.hypot(v[:, 1], v[:, 2] - 1)
        near = d[v[:, 0] < 0.5]
        self.assertLess(near.max(), 0.0301)

    def test_wall_with_arch(self):
        w = kit.World()
        z = w.zone("t")
        op = geo.arch_opening(5, 3.0, 0.0, 2.0)
        z.wall((0, 0), (10, 0), 0, 6, 0.6, "brick_wall", openings=[op])
        v, t, _ = z.col_soup()
        cnt = edge_counts(v, t)
        self.assertTrue(all(len(x) == 2 for x in cnt.values()))
        want = (10 * 6 - 3 * 2 - math.pi * 1.5 ** 2 / 2) * 0.6
        self.assertAlmostEqual(volume(v, t), want, delta=0.05)


class SheetOrder(unittest.TestCase):
    def test_clockwise_polygons_work_too(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area(geo.rect(0, 0, 10, 10)[::-1], "conc_slab")
        sh.hole(geo.circle(5, 5, 2.0, 24)[::-1])
        sh.build()
        v, t, _ = z.col_soup()
        self.assertAlmostEqual(mesh.tri_area(v, t).sum(), 100 - 24 * 0.5 * 4 * math.sin(2 * math.pi / 24), places=6)


class Sweeps(unittest.TestCase):
    def test_skirt_ring_is_watertight_and_faces_out(self):
        w = kit.World()
        z = w.zone("t")
        p = geo.path([(-1.5, -1.5, 0.4), (1.5, -1.5, 0.4), (1.5, 1.5, 0.4), (-1.5, 1.5, 0.4)], closed=True)
        prof = geo.prof_quarter(1.6, 86)
        g = z.sweep(p, prof, "conc_smooth", z0=0.0, lip=True)
        v, t, _ = z.col_soup()
        n = mesh.tri_normals(v, t)
        c = v[t].mean(1)
        out = (n[:, :2] * c[:, :2]).sum(1)
        self.assertGreater(out.min(), -1e-6)
        self.assertGreater(n[:, 2].min(), 0.0)
        cnt = edge_counts(v, t)
        open_edges = [k for k, x in cnt.items() if len(x) == 1]
        self.assertEqual(len(open_edges), 2 * len(p.pts))      # only the foot ring and the lip ring are open
        self.assertTrue(all(len(x) <= 2 for x in cnt.values()))
        # the foot is profile-width away from the lip
        self.assertAlmostEqual(np.abs(g.foot[:, 0]).max(), 1.5 + prof[-1][0], places=6)

    def test_bowl_lathe_is_tangent_to_the_floor(self):
        w = kit.World()
        z = w.zone("t")
        prof = geo.prof_quarter(1.7, 80)
        W = prof[-1][0]
        z.lathe((14, 9), [(4.8 - W + d, 1.05 + h) for d, h in prof], "conc_smooth", toward_axis=True)
        v, t, _ = z.col_soup()
        n = mesh.tri_normals(v, t)
        # the facets that touch the floor (the next ones up are part of the curve) turn less than 2.5 degrees
        low = v[t][:, :, 2].max(1) < 1.05 + 0.003
        self.assertGreater(low.sum(), 100)
        self.assertGreater(n[low][:, 2].min(), math.cos(math.radians(2.5)))
        c = v[t].mean(1) - np.array([14, 9, 0])
        self.assertLess((n[:, :2] * c[:, :2]).sum(1).max(), 1e-6)



class Extras(unittest.TestCase):
    def test_fair_keeps_facets_small_with_few_points(self):
        for prof in (geo.prof_bank(2.6, 30, 2.0, 1.5), geo.prof_quarter(2.9, 84), geo.prof_bank(2.6, 32, 1.5, 1.5)):
            p = geo.fair(prof, 48)
            self.assertEqual(len(p), 48)
            np.testing.assert_allclose(p[0], prof[0], atol=1e-9)
            np.testing.assert_allclose(p[-1], prof[-1], atol=1e-9)
            d = np.diff(p, axis=0)
            a = np.degrees(np.arctan2(d[:, 1], d[:, 0]))
            self.assertLess(np.abs(np.diff(a)).max(), 2.5)
            self.assertLess(np.linalg.norm(d, axis=1).max(), 0.6)

    def test_panel_normal_and_area(self):
        w = kit.World()
        z = w.zone("t")
        z.panel((1, 2, 3), (1, 0, 0), (0, 0, 1), [(0, 0), (4, 0), (4, 2), (0, 2)], "brick_wall", holes=[[(1, 0.5), (2, 0.5), (2, 1.5), (1, 1.5)]])
        v, t, _ = z.col_soup()
        self.assertAlmostEqual(mesh.tri_area(v, t).sum(), 7.0, places=6)
        n = mesh.tri_normals(v, t)
        np.testing.assert_allclose(n, np.tile((0, -1, 0), (len(t), 1)), atol=1e-9)     # U x V

    def test_planter_rim_is_closed_and_only_its_outside_grinds(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area(geo.rect(-20, -20, 20, 20), "conc_slab")
        sh.build()
        with z.spot("Planter"):
            z.planter(0, 0, 6, 2.4, 0.0, 0.45, "granite", soil="grass")
        es = [e for e in edgefind.find(w) if e.name == "Planter"]
        self.assertEqual(sorted(round(e.length(), 1) for e in es), [2.4, 2.4, 6.0, 6.0])
        v, _, _ = z.col_soup()
        self.assertAlmostEqual(v[:, 2].max(), 0.45)

    def test_coping_edge_lies_on_the_lip_and_tube_hugs_it(self):
        w = kit.World()
        z = w.zone("t")
        p = geo.path([(0, 0), (10, 0)])
        g = z.sweep(p, geo.prof_quarter(2.0, 84), "conc_smooth", lip=True)
        z.coping(g.lip, p.m, "steel_coping")
        e = z.edges[-1]
        self.assertEqual(e.kind, "coping")
        np.testing.assert_allclose(e.pts[:, 2], g.lip[0][2], atol=1e-9)
        self.assertLess(e.out[1], -0.99)                 # away from the deck, towards the transition
        # a hair on the deck's side: who rolls straight on past its end does not roll exactly along where deck and wall meet
        np.testing.assert_allclose((e.pts - g.lip) @ np.array([0.0, 1.0, 0.0]), kit.COPING_IN, atol=1e-9)
        self.assertTrue(0.001 <= kit.COPING_IN <= 0.004)
        v = z.vis[-1]["v"]
        d = np.hypot(v[:, 1], v[:, 2] - g.lip[0][2])
        out = v[(v[:, 2] > g.lip[0][2] + 1e-6)]
        self.assertLess(out[:, 2].max() - g.lip[0][2], 0.02)
        self.assertLess(d.max(), 0.1)

    def test_wall_bands(self):
        w = kit.World()
        z = w.zone("t")
        z.wall((0, 0), (6, 0), 0, 5, 0.5, "plaster", back_mat="brick_wall", bands=[(2.0, "tile_cream", "stone_wall")])
        p = z.vis[-1]
        c = p["v"][p["t"]].mean(1)
        n = mesh.tri_normals(p["v"], p["t"])
        front = n[:, 1] < -0.9
        for k in np.flatnonzero(front):
            self.assertEqual(p["mats"][p["tm"][k]], "tile_cream" if c[k][2] < 2 else "plaster")
        back = n[:, 1] > 0.9
        for k in np.flatnonzero(back):
            self.assertEqual(p["mats"][p["tm"][k]], "stone_wall" if c[k][2] < 2 else "brick_wall")

class TJunctions(unittest.TestCase):
    def test_split_removes_them(self):
        v = np.array([(0, 0, 0), (4, 0, 0), (0, 4, 0), (1, 0, 0), (2, -2, 0), (3, 0, 0)], float)
        t = np.array([(0, 1, 2), (3, 4, 5)])
        src, bary_v, nt = mesh.split_t_junctions(v, t)
        self.assertEqual(len(nt), 4)
        a0 = mesh.tri_area(v, t).sum()
        self.assertAlmostEqual(mesh.tri_area(bary_v, nt).sum(), a0, places=9)
        self.assertEqual(sorted(src.tolist()), [0, 0, 0, 1])


class Edges(unittest.TestCase):
    def world(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area([(-20, -20), (20, -20), (20, 20), (-20, 20)], "conc_slab")
        sh.build()
        return w, z

    def test_box_gives_four_edges_facing_out(self):
        w, z = self.world()
        with z.spot("Box"):
            z.prism([(0, 0), (4, 0), (4, 1.5), (0, 1.5)], -0.05, 0.42, "granite")
        es = [e for e in edgefind.find(w) if e.name == "Box"]
        self.assertEqual(len(es), 4)
        for e in es:
            self.assertAlmostEqual(e.pts[0][2], 0.42, places=4)
            mid = e.pts.mean(0)
            self.assertGreater(np.dot(e.out[:2], mid[:2] - np.array([2, 0.75])), 0)
            self.assertAlmostEqual(np.linalg.norm(e.out), 1.0, places=5)
        self.assertEqual(sorted(round(e.length(), 2) for e in es), [1.5, 1.5, 4.0, 4.0])

    def test_box_against_wall_loses_the_wall_side(self):
        w, z = self.world()
        with z.spot("Box"):
            z.prism([(0, 0), (4, 0), (4, 3.0), (0, 3.0)], -0.05, 0.42, "granite")
        z.prism([(-5, 3.0), (9, 3.0), (9, 3.5), (-5, 3.5)], -0.05, 4.0, "brick_wall")
        es = [e for e in edgefind.find(w) if e.name == "Box"]
        self.assertEqual(len(es), 3)
        self.assertEqual(max(round(e.length(), 2) for e in es), 4.0)

    def test_slab_edge_under_a_parapet_is_not_reported(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(2.6)
        sh.area([(0, 0), (10, 0), (10, 6), (0, 6)], "conc_slab")
        sh.build()
        sh = z.sheet(0.0)
        sh.area([(-10, -20), (20, -20), (20, 0), (-10, 0)], "conc_worn")
        sh.build()
        z.wall_strip([(0, 0), (10, 0)], 0.0, 2.6, "granite_ashlar", out=(0, -1))
        with z.spot("Parapet"):
            z.prism([(0, 0), (6, 0), (6, 0.4), (0, 0.4)], 2.55, 3.05, "granite")
        es = edgefind.find(w)
        slab = [e for e in es if abs(e.pts[0][2] - 2.6) < 0.01 and abs(e.pts[0][1]) < 0.01]
        self.assertEqual(len(slab), 1)                       # only the stretch without the parapet
        self.assertGreater(min(p[0] for p in slab[0].pts), 5.9)
        par = [e for e in es if e.name == "Parapet" and abs(e.pts[0][2] - 3.05) < 0.01]
        self.assertGreaterEqual(len(par), 2)

    def test_low_lip_and_steep_edge_are_not_reported(self):
        w, z = self.world()
        z.prism([(0, 0), (4, 0), (4, 1.5), (0, 1.5)], -0.05, 0.07, "granite")
        z.prism([(8, 0), (9, 0), (9, 1.5), (8, 1.5)], -0.05, lambda x, y: 0.4 + (x - 8) * 1.3, "granite")
        es = edgefind.find(w)
        self.assertFalse([e for e in es if e.pts[:, 2].max() < 0.1])
        for e in es:
            d = e.pts[-1] - e.pts[0]
            self.assertLess(abs(d[2]) / max(np.linalg.norm(d), 1e-9), math.sin(math.radians(45.5)))

    def test_rail_edge_lies_on_top_of_the_tube(self):
        """On top of the drawn tube, and of what the wheels can touch."""
        w, z = self.world()
        with z.spot("Rail"):
            z.rail([(0, 0, 0.36), (8, 0, 0.36)], 0.03, "steel_dark", top=True, ground=0.0)
        with z.spot("Bar"):
            z.bar([(0, 3, 0.32), (8, 3, 0.32)], 0.09, 0.10, "steel_brown", ground=0.0)
        found = edgefind.find(w)
        for nm, y, top in (("Rail", 0.0, 0.36), ("Bar", 3.0, 0.32)):
            es = [e for e in found if e.name == nm]
            self.assertEqual(len(es), 1)
            self.assertEqual(es[0].kind, "rail")
            self.assertAlmostEqual(es[0].pts[0][2], top, places=4)
            self.assertTrue(np.allclose(es[0].out, 0))
            v, t, _ = z.col_soup()
            here = np.abs(v[:, 1] - y) < 0.5
            self.assertAlmostEqual(v[here, 2].max(), top, places=3)
            vv = z.vis_soup()[0]
            here = np.abs(vv[:, 1] - y) < 0.5
            self.assertAlmostEqual(vv[here, 2].max(), top, places=3)

    def test_handrail_with_turned_down_ends_lies_on_its_tube(self):
        from mathutils import Vector
        w, z = self.world()
        with z.spot("Handrail"):
            z.rail([(0, 0, 1.6), (0.45, 0, 1.6), (3.3, 0, 0.5), (3.8, 0, 0.5)], 0.028, "steel_dark", ground=0.0, bend=0.2, ends=([(-0.06, 0, 1.0)], [(3.86, 0, -0.05)]))
        from mathutils.bvhtree import BVHTree
        col = edgefind.Col(w)
        vv, vt = z.vis_soup()[:2]
        drawn = BVHTree.FromPolygons([tuple(p) for p in np.asarray(vv).tolist()], [tuple(q) for q in np.asarray(vt).tolist()], all_triangles=True)
        es = [e for e in edgefind.find(w) if e.name == "Handrail"]
        self.assertEqual(len(es), 1)
        self.assertGreater(es[0].length(), 3.6)
        for a, b in zip(es[0].pts[:-1], es[0].pts[1:]):
            for f in np.linspace(0, 1, 9):
                p = Vector(a + (b - a) * f)
                self.assertLess(drawn.find_nearest(p, 0.5)[3], 0.005)
                self.assertLess(col.bvh.find_nearest(p, 0.5)[3], 0.005)

    def test_pad_edges_are_its_outside_only(self):
        for wd in (0.06, 0.08, 0.10, 0.25):
            w, z = self.world()
            with z.spot("Pad", "pad"):
                z.pad([(0, 0), (5, 0), (5, 4), (0, 4)], 0.0, 0.22, "steel_nosing", "conc_worn", w=wd)
            es = [e for e in edgefind.find(w) if e.name == "Pad"]
            self.assertEqual(sorted(round(e.length(), 2) for e in es), [4.0, 4.0, 5.0, 5.0])

    def test_a_kinked_hubba_is_one_edge_each_side(self):
        """30 degrees down and level again: less than the 38 degrees at which the simulation calls it a corner."""
        w, z = self.world()
        top = [(0.0, 2.45), (2.0, 2.45), (2.0 + 2.0 / math.tan(math.radians(30.0)), 0.45), (7.0, 0.45)]
        with z.spot("Hubba"):
            z.extrude_profile(top + [(7.0, -0.05), (0.0, -0.05)], (0.0, 0.0, 0.0), (1, 0), 0.4, "granite")
        long = [e for e in edgefind.find(w) if e.name == "Hubba" and e.length() > 1.0]
        self.assertEqual(len(long), 2)
        for e in long:
            self.assertAlmostEqual(e.length(), geo.polylen(np.array([(p[0], 0.0, p[1]) for p in top])), places=2)

    def test_edges_that_carry_on_in_another_obstacle_are_joined(self):
        w, z = self.world()
        for nm, x0, x1 in (("One", 0.0, 4.0), ("Two", 4.0, 9.0)):
            with z.spot(nm):
                z.prism([(x0, 0), (x1, 0), (x1, 1), (x0, 1)], -0.05, 0.42, "granite", noedge=True)
                z.edge([(x0, 0.0, 0.42), (x1, 0.0, 0.42)], "ledge", "granite", (0, -1, 0))
        with z.spot("Three"):
            z.prism([(9.0, 0), (10.0, 0), (10.0, 1), (9.0, 1)], -0.05, 0.42, "granite", noedge=True)
            z.edge([(9.0, 0.0, 0.42), (9.0, -3.0, 0.42)], "ledge", "granite", (-1, 0, 0))                # turns a right angle: nothing to ride on to
        es = [e for e in edgefind.find(w) if e.name in ("One", "Two", "Three")]
        ix = {e.name: i for i, e in enumerate(es)}
        j = export.joins(es)
        end = lambda e, x: 0 if abs(e.pts[0][0] - x) < 0.02 else 1
        a, b, c = es[ix["One"]], es[ix["Two"]], es[ix["Three"]]
        self.assertEqual(j[ix["One"]][end(a, 4.0)], [ix["Two"], end(b, 4.0)])
        self.assertEqual(j[ix["Two"]][end(b, 4.0)], [ix["One"], end(a, 4.0)])
        self.assertIsNone(j[ix["One"]][1 - end(a, 4.0)])
        self.assertIsNone(j[ix["Two"]][1 - end(b, 4.0)])
        self.assertEqual(j[ix["Three"]], [None, None])

    def ledge(self, z, name, x0, x1, y0=0.0, y1=0.6, h=0.42):
        with z.spot(name):
            z.prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], -0.05, h, "granite")

    def block(self, z, x, h=4.0):
        z.prism([(x, -3), (x + 0.5, -3), (x + 0.5, 3), (x, 3)], -0.05, h, "brick_wall", noedge=True)

    def spans(self, w, name, least=0.9):
        """(x from, x to) of the edges of a thing that run along x."""
        out = []
        for e in edgefind.find(w):
            if e.name == name and np.ptp(e.pts[:, 0]) > least:
                out.append((round(float(e.pts[:, 0].min()), 2), round(float(e.pts[:, 0].max()), 2)))
        return sorted(out)

    def test_an_edge_ends_a_metre_and_a_half_before_something_upright(self):
        for h in (4.0, 0.59):                               # a wall; a step of 17 cm
            w, z = self.world()
            self.ledge(z, "Ledge", 0.0, 6.0)
            self.block(z, 6.0, h)
            got = self.spans(w, "Ledge")
            self.assertEqual(len(got), 2)
            for a, b in got:
                self.assertEqual(a, 0.0)
                self.assertLessEqual(b, 6 - edgefind.CLEAR)
                self.assertGreater(b, 6 - edgefind.CLEAR - 0.15)
        self.assertGreaterEqual(edgefind.CLEAR, 1.5 + 0.35)         # the nose of the board is that far ahead of its middle

    def test_room_beyond_the_end_is_looked_for_where_the_board_goes(self):
        # 1.0 m further on: not enough; 2.1 m: enough; a low kerb beside which the board comes down: nothing
        for gap, h, end in ((1.0, 4.0, 7.0 - edgefind.CLEAR), (2.1, 4.0, 6.0), (1.0, 0.12, 6.0)):
            w, z = self.world()
            self.ledge(z, "Ledge", 0.0, 6.0)
            self.block(z, 6.0 + gap, h)
            for a, b in self.spans(w, "Ledge"):
                self.assertLessEqual(b, end)
                self.assertGreater(b, end - 0.12)
        # a wall along the edge, and a bank straight ahead, are not in the way
        w, z = self.world()
        self.ledge(z, "Ledge", 0.0, 6.0)
        z.prism([(-4, -0.8), (12, -0.8), (12, -0.4), (-4, -0.4)], -0.05, 3.0, "brick_wall", noedge=True)
        z.sweep(geo.path([(10.0, 3.0), (10.0, -3.0)]), geo.prof_bank(1.6, 30.0, 1.0, 1.0), "conc_smooth", z0=0.0, lip=True)
        self.assertEqual(self.spans(w, "Ledge"), [(0.0, 6.0), (0.0, 6.0)])

    def test_an_edge_too_short_between_two_walls_is_none(self):
        for x1, left in ((3.7, 0), (5.2, 2)):
            w, z = self.world()
            self.ledge(z, "Ledge", 0.0, x1)
            self.block(z, x1)
            self.block(z, -0.5)
            self.assertEqual(len([e for e in edgefind.find(w) if e.name == "Ledge"]), left)

    def test_an_edge_that_goes_on_in_another_keeps_its_end(self):
        w, z = self.world()
        self.ledge(z, "One", 0.0, 4.0)
        self.ledge(z, "Two", 4.0, 8.0)
        self.block(z, 8.0)
        self.assertEqual(self.spans(w, "One"), [(0.0, 4.0)] * 2)
        for a, b in self.spans(w, "Two"):
            self.assertEqual(a, 4.0)
            self.assertLessEqual(b, 8.0 - edgefind.CLEAR)
        # when there is not enough left of the other one, this one is as good as at the wall
        w, z = self.world()
        self.ledge(z, "One", 0.0, 4.0)
        self.ledge(z, "Two", 4.0, 5.2)
        self.block(z, 5.2)
        self.assertEqual(self.spans(w, "Two"), [])
        for a, b in self.spans(w, "One"):
            self.assertLessEqual(b, 5.2 - edgefind.CLEAR)
            self.assertGreater(b, 5.2 - edgefind.CLEAR - 0.15)

    def test_a_bar_across_an_edge_splits_it(self):
        w, z = self.world()
        self.ledge(z, "Ledge", 0.0, 10.0, 0.0, 1.0)
        with z.spot("Bar"):
            z.tube([(5.03, -2, 1.0), (5.03, 3, 1.0)], 0.028, "steel_dark")
        got = self.spans(w, "Ledge", 1.5)
        self.assertEqual(len(got), 4)
        for a, b in got:
            self.assertTrue(b <= 5.03 - 1.85 or a >= 5.03 + 1.85, (a, b))
            self.assertGreater(b - a, 2.9)

    def test_a_rail_ends_a_metre_and_a_half_before_a_wall(self):
        w, z = self.world()
        with z.spot("Rail"):
            z.rail([(0, 0, 0.36), (6, 0, 0.36)], 0.03, "steel_dark", ground=0.0)
        self.block(z, 6.0)
        es = [e for e in edgefind.find(w) if e.name == "Rail"]
        self.assertEqual(len(es), 1)
        self.assertAlmostEqual(min(p[0] for p in es[0].pts), 0.0, places=2)
        far = max(p[0] for p in es[0].pts)
        self.assertLessEqual(far, 6.0 - edgefind.CLEAR)
        self.assertGreater(far, 6.0 - edgefind.CLEAR - 0.15)

    def test_a_coping_that_bends_towards_a_wall_ends_where_there_is_room_straight_on(self):
        w, z = self.world()
        a = np.radians(np.linspace(0, 90, 43))
        lip = np.column_stack([5.0 + 2.0 * np.sin(a), 2.0 - 2.0 * np.cos(a), np.full(43, 0.5)])          # from (5, 0) heading east to (7, 2) heading north
        lip = np.vstack([[0.0, 0.0, 0.5], lip])
        with z.spot("Coping", "quarter"):
            z.edge(lip, "coping", "concrete", (0, -1, 0))
        z.prism([(4, 2), (12, 2), (12, 2.5), (4, 2.5)], -0.05, 3.0, "brick_wall", noedge=True)
        e = [e for e in edgefind.find(w) if e.name == "Coping"][0]
        p = e.pts[-1] if e.pts[-1][1] > e.pts[0][1] else e.pts[0]
        q = e.pts[-2] if e.pts[-1][1] > e.pts[0][1] else e.pts[1]
        d = geo.unit(p - q)
        self.assertGreaterEqual((2.0 - p[1]) / d[1], edgefind.CLEAR - 1e-3)
        corner = edgefind.WIDE * d[0] / d[1]                # the path is as wide as shoulders, and its left side meets the wall first
        self.assertLess((2.0 - p[1]) / d[1], edgefind.CLEAR + corner + 0.25)

    def test_a_found_edge_begins_where_the_one_given_by_hand_ends(self):
        w, z = self.world()
        with z.spot("Ledge"):
            z.prism([(0, 0), (8, 0), (8, 0.6), (0, 0.6)], -0.05, 0.42, "granite")
            z.edge([(0.0, 0.0, 0.42), (3.333, 0.0, 0.42)], "coping", "steel", (0, -1, 0))
        es = [e for e in edgefind.find(w) if e.name == "Ledge" and abs(e.pts[0][1]) < 0.01 and abs(e.pts[-1][1]) < 0.01]
        self.assertEqual(len(es), 2)
        a, b = sorted(es, key=lambda e: e.pts[:, 0].min())
        self.assertAlmostEqual(b.pts[:, 0].min(), 3.333, delta=0.02)
        self.assertGreaterEqual(b.pts[:, 0].min(), 3.333 - 1e-6)
        self.assertAlmostEqual(b.pts[:, 0].max(), 8.0, places=2)
        j = export.joins([a, b])
        self.assertTrue(any(q is not None for q in j[0]) and any(q is not None for q in j[1]))

    def test_something_a_little_lower_that_meets_a_wall_does_not_cut_its_edge(self):
        for h, n in ((0.45, 1), (0.48, 2), (0.50, 2)):                 # 5 cm lower: the wheels pass over it; 2 cm, or level: they do not
            w, z = self.world()
            with z.spot("Wall"):
                z.prism([(0, 0), (12, 0), (12, 0.4), (0, 0.4)], -0.05, 0.5, "granite")
            with z.spot("Cross"):
                z.prism([(6, -4), (6.4, -4), (6.4, 0), (6, 0)], -0.05, h, "granite", noedge=True)
            es = [e for e in edgefind.find(w) if e.name == "Wall" and np.allclose(e.pts[:, 1], 0.0, atol=0.01)]
            self.assertEqual(len(es), n, h)
            self.assertAlmostEqual(sum(e.length() for e in es), 12.0, delta=0.05 if n == 1 else 0.75)

    def test_a_pad_bound_in_steel_is_concrete_with_an_angle_let_into_its_edge(self):
        for h, wd in ((0.16, 0.08), (0.28, 0.08), (0.60, 0.08), (0.18, 0.10)):
            w, z = self.world()
            with z.spot("Pad", "pad"):
                z.pad([(0, 0), (5, 0), (5, 4), (0, 4)], 0.0, h, "steel_nosing", "conc_worn", w=wd)
            # solid as ever: steel to its sides and for the width of the rim on top
            v, t, sf = z.col_soup()
            n = mesh.tri_normals(v, t)
            c = v[t].mean(1)
            side = (np.abs(n[:, 2]) < 0.1) & (c[:, 2] > 0.0) & ((c[:, 0] < 0.001) | (c[:, 0] > 4.999) | (c[:, 1] < 0.001) | (c[:, 1] > 3.999))
            self.assertEqual({sf[i] for i in np.flatnonzero(side)}, {"steel"})
            self.assertAlmostEqual(v[:, 2].max(), h, places=9)
            # drawn: the sides are of the same stuff as the top up to a hand's breadth under the edge, and steel above that
            lo, hi, low_top = {}, {}, 0.0
            for p in z.vis:
                if p["group"] == 0:
                    continue
                q = p["v"][p["t"]]
                m = mesh.tri_normals(p["v"], p["t"])
                for i in np.flatnonzero((np.abs(m[:, 2]) < 0.1) & (q[:, :, 2].max(1) > 0.02)):
                    k = p["mats"][p["tm"][i]]
                    out = np.minimum.reduce([np.abs(q[i, :, 0]), np.abs(q[i, :, 0] - 5), np.abs(q[i, :, 1]), np.abs(q[i, :, 1] - 4)]).max()
                    if out < 0.012:                                              # on the outside, not hidden in it
                        lo[k] = min(lo.get(k, 9.0), float(q[i, :, 2].min()))
                        hi[k] = max(hi.get(k, -9.0), float(q[i, :, 2].max()))
            self.assertEqual(set(lo), {"steel_nosing", "conc_worn"}, (h, lo))
            self.assertLessEqual(lo["conc_worn"], 0.0)
            self.assertGreaterEqual(hi["conc_worn"], lo["steel_nosing"] - 1e-9)               # no slit between them
            self.assertGreaterEqual(lo["steel_nosing"], h - 0.075)
            self.assertAlmostEqual(max(p["v"][:, 2].max() for p in z.vis if p["group"]), h, delta=0.002)

    def test_a_pad_with_ramps_is_rolled_on_to_and_its_long_sides_are_ground_on(self):
        from mathutils import Vector
        w, z = self.world()
        with z.spot("Pad", "pad"):
            z.pad([(0, 0), (5, 0), (5, 4), (0, 4)], 0.0, 0.18, "steel_nosing", "conc_worn", w=0.10)
            z.approach((0, 4), (0, 0), 0.0, 0.18, "conc_worn")
            z.approach((5, 0), (5, 4), 0.0, 0.18, "conc_worn")
        col = edgefind.Col(w)
        for y in (0.05, 1.3, 2.0, 3.95):
            hs = []
            for x in np.arange(-1.6, 6.6, 0.02):
                h = col.ray((x + 0.0037, y, 2.0), (0, 0, -1), 5.0)
                hs.append(h[0].z)
                self.assertGreater(h[1].z, math.cos(math.radians(13.0)))                         # no slope over 12 degrees, no face looking down
            self.assertLess(np.abs(np.diff(hs)).max(), 0.02 * math.tan(math.radians(13.0)) + 1e-4)   # and no step
            self.assertAlmostEqual(max(hs), 0.18, places=5)
            self.assertAlmostEqual(hs[0], 0.0, places=5)
            self.assertAlmostEqual(hs[-1], 0.0, places=5)
        es = [e for e in edgefind.find(w) if e.name == "Pad"]
        self.assertEqual(sorted(tuple(np.round(e.out[:2])) for e in es if e.length() > 2.0), [(0.0, -1.0), (0.0, 1.0)])
        for e in es:
            self.assertGreater(abs(e.out[1]), 0.99)                                             # none across the way
        for e in [e for e in es if e.length() > 2.0]:
            self.assertGreaterEqual(e.length(), 4.9)

    def test_stairs_are_not_ground(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area([(-20, -20), (20, -20), (20, 20), (-20, 20)], "conc_slab")
        sh.build()
        with z.spot("Steps", "stairs"):
            z.stairs((0, 0, 1.2), (1, 0), 9.0, 8, 0.15, 0.34, "granite")
        self.assertEqual([e for e in edgefind.find(w) if e.name == "Steps"], [])

    def test_a_saddleback_has_nothing_to_grind_and_its_ridge_is_at_the_height_asked_for(self):
        w, z = self.world()
        with z.spot("Wall"):
            z.box(0.0, 0.0, 6.0, 0.4, -0.05, 0.5, "granite")
            z.saddleback((6.0, 0.2), (13.0, 0.2), 0.4, -0.05, 0.5, "granite")
        es = edgefind.find(w)
        self.assertEqual(sorted((round(float(e.pts[:, 0].min()), 2), round(float(e.pts[:, 0].max()), 2)) for e in es if e.length() > 1), [(0.0, 6.0), (0.0, 6.0)])
        v, t, _ = z.col_soup()
        here = v[:, 0] > 6.5
        self.assertAlmostEqual(v[here, 2].max(), 0.5, places=6)
        n = mesh.tri_normals(v, t)
        mid = v[t].mean(1)
        self.assertFalse(((n[:, 2] > 0.7) & (mid[:, 0] > 6.01) & (mid[:, 2] > 0.05)).any())
        # closed, and the same shape in the picture within a centimetre
        vv = z.vis_soup()[0]
        here = vv[:, 0] > 6.5
        self.assertAlmostEqual(vv[here, 2].max(), 0.5, delta=0.01)

    def test_a_tree_is_solid_where_it_is_drawn(self):
        """Trunk and great boughs of the model the art desk sets there (trunk.json, turned, scaled and mirrored as it will be): what is drawn of the
        stand-in is that too, up to 4 m the two lie in one another, and it is closed over the ground, turned outward and 0.2 m in the ground."""
        import scenery
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree
        for v, s, a in ((0, 0.66, 0.0), (1, 0.70, 2.0), (2, 0.585, 4.0)):
            w, z = self.world()
            scenery.tree(z, 2.0, 1.0, 0.5, v, s, a)
            t = w.meta["trees"][-1]
            self.assertEqual((t["v"], t["s"], t["a"]), (v, s, a))
            self.assertEqual([round(q, 9) for q in t["pos"]], [2.0, 0.3, -1.0])               # Godot's axes, 0.2 m in the ground
            col = [p for p in z.col if p["name"] == "Tree"]
            V, T = mesh.weld(np.vstack([p["v"][p["t"]].reshape(-1, 3) for p in col]))
            T = T.reshape(-1, 3)
            self.assertAlmostEqual(V[:, 2].min(), 0.3, delta=0.01)
            self.assertGreater(V[:, 2].max(), 4.4)                                              # 3.9 m over the ground, whoever is in the air there
            self.assertTrue(all(p["noedge"] for p in col))
            for e in edge_counts(V, T).values():                                                # closed, but for the bottom that nobody sees, under the floor
                self.assertTrue(len(e) == 2 and e[0] == e[1][::-1] or len(e) == 1 and V[list(e[0]), 2].max() < 0.5)
            self.assertGreater(volume(V, T), 0.1)
            # at 1 m over the ground it is as thick as drawn, 16 to 25 cm from its middle at this size
            c = V[T]
            hit = []
            tree = BVHTree.FromPolygons([tuple(q) for q in V.tolist()], [tuple(q) for q in T.tolist()], all_triangles=True)
            for k in range(24):
                d = (math.cos(k * math.pi / 12), math.sin(k * math.pi / 12), 0.0)
                h = tree.ray_cast(Vector((2.0 + 3 * d[0], 1.0 + 3 * d[1], 1.3)), Vector((-d[0], -d[1], 0.0)), 3.0)
                if h[0] is not None:
                    self.assertGreater(h[1].dot(Vector(d)), 0.0)                              # turned outward
                    hit.append(3.0 - h[3])
            self.assertGreater(len(hit), 20)
            self.assertTrue(0.10 * s / 0.66 < np.median(hit) < 0.26 * s / 0.66, np.median(hit))
            drawn = np.vstack([p["v"][p["t"]].reshape(-1, 3) for p in z.vis if p["mats"] == ["bark"]])
            for q in drawn[drawn[:, 2] < 4.3][::3]:
                self.assertLess(tree.find_nearest(Vector(q), 3.0)[3], 0.03)

    def test_collinear_pieces_merge(self):
        w, z = self.world()
        with z.spot("Long"):
            z.prism([(0, 0), (4, 0), (4, 1), (0, 1)], -0.05, 0.42, "granite")
            z.prism([(4, 0), (9, 0), (9, 1), (4, 1)], -0.05, 0.42, "granite")
        es = [e for e in edgefind.find(w) if e.name == "Long"]
        self.assertEqual(sorted(round(e.length(), 2) for e in es), [1.0, 1.0, 9.0, 9.0])



class Lamp(unittest.TestCase):
    # what is drawn (assets: street_lamp_iron at the size the art desk gives it, 4.25 / 4.6): least and most distance of its points from its axis
    DRAWN = [(0.0, 0.106, 0.106), (0.15, 0.067, 0.104), (0.25, 0.069, 0.089), (0.35, 0.076, 0.090), (0.46, 0.059, 0.077), (1.1, 0.062, 0.068), (1.4, 0.030, 0.089), (2.0, 0.020, 0.048)]

    def test_nothing_of_a_lamp_or_a_tree_lies_wholly_under_the_floor(self):
        import scenery
        for put in (lambda z: scenery.lamp(z, 3.0, 4.0, 1.0), lambda z: scenery.tree(z, 3.0, 4.0, 1.0, 1, 0.64, 0.7)):
            w = kit.World()
            z = w.zone("t")
            put(z)
            for p in z.vis + z.col:
                zz = np.asarray(p["v"], float)[:, 2][np.asarray(p["t"], int)]
                self.assertFalse((zz < 1.0 - 1e-3).all(1).any())
            for p in z.vis:
                self.assertEqual(len(p["t"]), len(p["uv"]))
                self.assertEqual(len(p["t"]), len(p["tm"]))
            for p in z.col:
                self.assertEqual(len(p["t"]), len(p["ts"]))
            V = np.vstack([np.asarray(p["v"], float)[np.asarray(p["t"], int)].reshape(-1, 3) for p in z.col])
            self.assertLess(V[:, 2].min(), 1.0)                    # no gap under it

    def test_a_lamp_post_is_as_thick_as_it_is_drawn(self):
        import scenery
        w = kit.World()
        z = w.zone("t")
        scenery.lamp(z, 3.0, 4.0, 1.0)
        V = np.vstack([np.asarray(p["v"], float)[np.asarray(p["t"], int)].reshape(-1, 3) for p in z.col])
        r = np.hypot(V[:, 0] - 3.0, V[:, 1] - 4.0)
        h = V[:, 2] - 1.0
        self.assertLess(h.min(), 0.0)                              # no gap under it
        for a, lo, hi in self.DRAWN:
            # the solid's radius at that height: the biggest of the pieces that reach over it
            at = []
            for p in z.col:
                q = np.asarray(p["v"], float)
                if q[:, 2].min() - 1.0 <= a <= q[:, 2].max() - 1.0:
                    at.append(np.hypot(q[:, 0] - 3.0, q[:, 1] - 4.0).max())
            self.assertTrue(at, a)
            self.assertLess(max(at) - hi, 0.045, "solid air at %.2f m" % a)
            self.assertLess(lo - max(at), 0.045, "ridden through at %.2f m" % a)


class SteelEdges(unittest.TestCase):
    """A steel angle let into the top edge of a ledge: its picture hugs the corner, its grind line is the corner, and it wins over the stone's own edge."""

    def world(self, bend):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area(geo.rect(-20, -20, 20, 20), "conc_slab")
        sh.build()
        path = geo.path([(-6, 0), (0, 0, 8.0), (6, 2.0 if bend else 0.0)], step=3.0)
        n = len(path.pts)
        top = np.column_stack([path.pts, np.full(n, 0.42)])
        with z.spot("Wall"):
            z.extr([tuple(p) for p in top], [(-0.25, -0.5), (0.25, -0.5), (0.25, 0.0), (-0.25, 0.0)], "granite")
            for d, side in ((0.25, -1), (-0.25, 1)):
                z.steel_edge(np.column_stack([path.offset(d), top[:, 2]]), side)
        return w, z, path

    def test_the_line_is_the_corner_and_the_stone_has_no_second_one(self):
        for bend in (False, True):
            w, z, path = self.world(bend)
            es = [e for e in edgefind.find(w) if e.name == "Wall"]
            long = [e for e in es if e.length() > 2.0]
            self.assertEqual(len(long), 2)
            self.assertEqual({e.surf for e in long}, {"steel"})
            for e in long:
                np.testing.assert_allclose(e.pts[:, 2], 0.42, atol=1e-9)
                mid = e.pts[len(e.pts) // 2]
                k = int(np.linalg.norm(path.pts - mid[:2], axis=1).argmin())
                o = e.outs[len(e.pts) // 2] if e.outs is not None else e.out
                self.assertGreater(float(o[:2] @ (mid[:2] - path.pts[k])), 0.2)          # away from the wall

    def test_its_picture_stays_within_a_centimetre_of_the_stone(self):
        w, z, path = self.world(True)
        strips = [p for p in z.vis if "steel_nosing" in p["mats"]]
        self.assertEqual(len(strips), 2)
        for p in strips:
            self.assertLess(p["v"][:, 2].max(), 0.42 + 0.0101)
            self.assertGreater(p["v"][:, 2].max(), 0.42 + 0.0035)                          # over the stone by more than what flickers
            d = np.array([np.linalg.norm(path.pts - q[:2], axis=1).min() for q in p["v"]])
            self.assertLess(d.max(), 0.25 + 0.02)
        self.assertFalse([p for p in z.col if "steel" in p["surfs"]])                      # a picture only: the stone is what is hit


class Slopes(unittest.TestCase):
    """The walls whose height or foot changes on the way (the Slip, the Overflow Sill) are as smooth as those that do not."""

    def worst(self, z, name):
        out = 0.0
        own = {}
        v, t = [], []
        b = 0
        for p in z.col:
            if p["name"] == name or name is None:
                v.append(p["v"])
                t.append(p["t"] + b)
                b += len(p["v"])
        v, t = np.vstack(v), np.vstack(t)
        v, inv = mesh.weld(v)
        t = inv[t]
        t = t[mesh.tri_area(v, t) > 1e-9]
        n = mesh.tri_normals(v, t)
        for i, q in enumerate(t):
            for e in ((q[0], q[1]), (q[1], q[2]), (q[2], q[0])):
                k = (min(e), max(e))
                if k in own:
                    out = max(out, math.degrees(math.acos(float(np.clip(n[own[k]] @ n[i], -1, 1)))))
                else:
                    own[k] = i
        return out

    def test_the_slip_turns_out_of_the_corner_without_a_kink(self):
        from zones import basin
        w = kit.World()
        z = w.zone("t")
        q = basin.Wall().slip(basin.STAIR_Y[0] - basin.HUB)
        self.assertGreaterEqual(len(q.p), 42)
        path = geo.Path(q.p, q.m)
        z.sweep(path, np.array(q.f), "granite", z0=0.0, lip=True)
        self.assertLess(self.worst(z, None), 2.6)
        self.assertAlmostEqual(q.p[0][0], 10.0)
        self.assertAlmostEqual(q.p[-1][0], basin.SLIP_X)
        self.assertAlmostEqual(q.p[-1][0] + q.f[-1][-1][0], 15.836, places=2)
        a = geo.lip_angles(np.array(q.f))
        self.assertAlmostEqual(a[-1], 0.0, delta=1.5)

    def test_round_the_slips_corner_the_ground_does_not_fall_away(self):
        """Whoever carves from the slip into the corner, or comes along the corner's foot, meets no bend smaller than a board can follow."""
        from zones import basin
        G = []
        for wall in basin.chains()[0][1:]:
            for p, m, f in zip(wall.p, wall.m, wall.f):
                f = np.asarray(f)
                w = f[-1, 0] - f[:, 0]
                G.append(np.column_stack([p[0] - m[0] * w, p[1] - m[1] * w, f[:, 1]]))
        for h in (0.2, 0.5, 0.8, 1.2, 1.6, 2.0, 2.3):                              # a contour of the wall: a line in plan
            c = np.array([[np.interp(h, g[:, 2], g[:, 0]), np.interp(h, g[:, 2], g[:, 1])] for g in G])
            d = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
            at = lambda t: np.column_stack([np.interp(t, d, c[:, 0]), np.interp(t, d, c[:, 1])])
            t, b = np.arange(0.5, d[-1] - 0.5, 0.05), 0.45                        # as long as a board is between its trucks
            u, v = at(t) - at(t - b / 2), at(t + b / 2) - at(t)
            k = np.arctan2(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0], (u * v).sum(1)) / (b / 2)
            self.assertLess(k.max(), 1 / 1.1, (h, "bulges", at(t)[k.argmax()]))
            self.assertGreater(k.min(), -1 / 1.0, (h, "hollow", at(t)[k.argmin()]))

    def test_the_sill_is_low_on_the_straight_and_at_full_height_past_the_corners(self):
        from zones import basin
        self.assertEqual(basin.sill_t((40.0, 40.0)), 1.0)
        for a in (0.0, 10.0, 20.0):
            r = math.radians(a)
            self.assertAlmostEqual(basin.sill_t((33.5 + 6.5 * math.cos(r), 35.5 - 6.5 * math.sin(r))), 1.0)
        for q in ((33.5, 51.0), (33.5, 29.0), (22.0, 49.0), (30.0, 51.0), (32.6, 29.0), (10.0, 40.0), (33.5 + 6.5 * math.cos(math.radians(50.0)), 44.5 + 6.5 * math.sin(math.radians(50.0))),
                  (33.5 + 6.5 * math.cos(math.radians(60.0)), 35.5 - 6.5 * math.sin(math.radians(60.0)))):
            self.assertAlmostEqual(basin.sill_t(q), 0.0, places=9)

    def test_behind_the_sill_is_a_trough_and_a_ramp_up_to_the_deck(self):
        from zones import basin
        u = basin.SILL_U
        self.assertAlmostEqual(u[u[:, 1] == 0.0][-1, 0], 1.2)                 # as far as the ramp it is flat
        self.assertAlmostEqual(u[-1, 0], 5.28, places=2)
        self.assertAlmostEqual(u[-1, 1], 0.8)
        self.assertEqual(u[0, 1], 0.0)
        self.assertLess(np.hypot(*np.diff(u, axis=0).T).max(), 0.4 + 1e-9)    # in lengths that bear the twist round the corners
        a = np.degrees(np.arctan2(np.diff(u[:, 1]), np.diff(u[:, 0])))
        self.assertLess(a.max(), 12.01)
        self.assertLess(np.abs(np.diff(a)).max(), 2.3)
        self.assertLess(40.0 + u[-1, 0], 46.6 - 1.3)


class Groups(unittest.TestCase):
    def test_plain_ground_is_group_zero_and_spots_are_not(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area(geo.rect(-20, -20, 20, 20), "conc_slab")
        sh.build()
        with z.spot("The Box", "ledge"):
            z.prism(geo.rect(0, 0, 4, 1.5), -0.05, 0.42, "granite")
        with z.named("Lamp post"):
            z.prism(geo.rect(8, 8, 8.2, 8.2), -0.05, 3.0, "iron", noedge=True)
        g = {p["name"]: p["group"] for p in z.col}
        self.assertEqual(g["Lamp post"], 0)
        self.assertGreater(g["The Box"], 0)
        self.assertEqual([p["group"] for p in z.col][0], 0)
        self.assertEqual([q for q in w.groups if q["name"] == "The Box"][0]["kind"], "ledge")

    def test_obstacles_keep_their_numbers(self):
        ids = {"plaza/Long ledge": 7, "plaza/Gone": 9}
        w = kit.World(ids)
        z, y = w.zone("plaza"), w.zone("basin")
        with z.spot("New ledge") as a, z.spot("Long ledge") as b, y.spot("Long ledge") as c:
            pass
        self.assertEqual(b, 7)                           # known by zone and name
        self.assertEqual(a, 10)                          # new ones come after all that ever were: 9 is never given again
        self.assertEqual(c, 11)                          # the same name in another zone is another obstacle
        with z.spot("New ledge") as d:
            pass
        self.assertEqual(d, a)
        self.assertEqual(w.ids, {"plaza/Long ledge": 7, "plaza/Gone": 9, "plaza/New ledge": 10, "basin/Long ledge": 11})
        self.assertEqual([g["id"] for g in w.groups], [10, 7, 11])

    def test_edges_on_plain_ground_still_get_a_group(self):
        w = kit.World()
        z = w.zone("t", "Test zone")
        z.prism(geo.rect(0, 0, 4, 1.5), -0.05, 0.42, "granite")
        sh = z.sheet(0.0)
        sh.area(geo.rect(-20, -20, 20, 20), "conc_slab")
        sh.build()
        es = edgefind.find(w)
        self.assertTrue(es)
        self.assertTrue(all(e.group > 0 for e in es))

    def test_deck_edge_over_an_obstacles_wall_belongs_to_the_obstacle(self):
        w = kit.World()
        z = w.zone("t", "Yard")
        s = z.sheet(0.0)
        s.area(geo.rect(-10, -10, 10, 10), "conc_slab")
        s.hole(geo.rect(-3, -3, 3, 0))
        s.build()
        f = z.sheet(-1.0)
        f.area(geo.rect(-3, -3, 3, 0), "conc_slab")
        f.build()
        with z.spot("Drop", "ledge"):
            z.wall_strip([(-3, 0), (3, 0)], -1.0, 0.0, "granite", out=(0, -1))
        es = edgefind.find(w)
        mine = [e for e in es if abs(e.pts[0][1]) < 1e-6 and abs(e.pts[-1][1]) < 1e-6]
        self.assertTrue(mine)
        self.assertEqual({e.name for e in mine}, {"Drop"})

    def test_loft_and_coping_split_into_sections(self):
        w = kit.World()
        z = w.zone("t")
        p = geo.path([(0, 0), (30, 0)], max_seg=1.0)
        secs = [(10, "West part", "quarter"), (30, "East part", "quarter")]
        g = z.sweep(p, geo.prof_quarter(2.0, 84), "conc_smooth", lip=True, parts=secs)
        z.coping(g.lip, p.m, parts=secs)
        self.assertEqual(len(z.col), 2)
        a, b = z.col
        self.assertNotEqual(a["group"], b["group"])
        self.assertLess(a["v"][a["t"]][:, :, 0].max(), 10.0 + 1e-6)
        self.assertGreater(b["v"][b["t"]][:, :, 0].min(), 10.0 - 1e-6)
        self.assertEqual([e.group for e in z.edges], [a["group"], b["group"]])
        self.assertAlmostEqual(z.edges[0].pts[-1][0], 10.0)
        self.assertAlmostEqual(z.edges[1].pts[0][0], 10.0)

    def test_a_spot_is_placed_on_its_own_part_of_a_long_wall(self):
        w = kit.World()
        z = w.zone("t")
        p = geo.path([(0, 0), (30, 0)], max_seg=1.0)
        z.sweep(p, geo.prof_quarter(2.0, 84), "conc_smooth", lip=True, parts=[(10, "West part", "quarter"), (30, "East part", "quarter")])
        m = export.meta(w, tempfile.mkdtemp(), [])
        at = {s["name"]: s["pos"] for s in m["spots"]}
        self.assertTrue(3.0 < at["West part"][0] < 7.0, at)
        self.assertTrue(17.0 < at["East part"][0] < 23.0, at)
        for s in m["spots"]:                         # and on the surface, not in the air in front of it
            q = np.vstack([c["v"][c["t"]].mean(1) for c in z.col if c["group"] == s["group"]])
            q = np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1)
            self.assertLess(np.linalg.norm(q - s["pos"], axis=1).min(), 0.01)

    def test_chunks_are_split_by_surface_and_group(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(0.0)
        sh.area(geo.rect(0, 0, 19, 19), "conc_slab")
        sh.build()
        with z.spot("A"):
            z.prism(geo.rect(1, 1, 2, 2), -0.05, 0.4, "granite")
        with z.spot("B"):
            z.prism(geo.rect(5, 1, 6, 2), -0.05, 0.4, "granite")
        d = tempfile.mkdtemp()
        export.collision(w, d)
        js = json.load(open(os.path.join(d, "col.json")))
        keys = {(c["surf"], c["group"]) for c in js["chunks"]}
        self.assertEqual(len(keys), 3)
        self.assertEqual(sum(c["count"] for c in js["chunks"]), js["tris"])
        m = export.meta(w, d, [])
        self.assertEqual(m["groups"]["1"]["name"], "A")

    def test_gaps_have_boxes_groups_or_both(self):
        w = kit.World()
        z = w.zone("t")
        with z.spot("Steps", "stairs") as n:
            z.prism(geo.rect(1, 1, 2, 2), -0.05, 0.4, "granite")
        with z.spot("Bank") as b:
            z.prism(geo.rect(5, 1, 6, 2), -0.05, 0.4, "granite")
        a = ((0, 1, 2), (3, 4, 5))
        w.gap("Plain", a, b)
        w.gap("Both", [n, a], [b, a], group=n)
        m = export.meta(w, tempfile.mkdtemp(), [])
        p, q = m["gaps"]
        self.assertEqual(p, {"name": "Plain", "from_box": [[0, 2, -4], [3, 5, -1]], "to_group": b})
        self.assertEqual(q, {"name": "Both", "from_group": n, "from_box": [[0, 2, -4], [3, 5, -1]], "to_group": b, "to_box": [[0, 2, -4], [3, 5, -1]], "group": n})
        # what it has to have gone over, and that it starts from a slope
        w.gap("Over", a, b, over=n)
        w.gap("Hip", n, b, steep=True)
        o, h = export.meta(w, tempfile.mkdtemp(), [])["gaps"][2:]
        self.assertEqual(o["over"], n)
        self.assertNotIn("steep", o)
        self.assertIs(h["steep"], True)
        self.assertNotIn("over", h)
        with self.assertRaises(ValueError):
            w.gap("Nothing", None, b)
            export.meta(w, tempfile.mkdtemp(), [])

    def test_areas_are_listed_once_and_tell_what_is_outside(self):
        P = [(0, 0), (4, 0), (4, 4), (0, 4)]
        out = export.outside({"a": P, "b": [(4, 0), (8, 0), (8, 4), (4, 4)]}, [("r", (9, 0, 0, 10, 1, 1))], [(1, 1, 0), (5, 1, 0), (9.5, 0.5, 0.5), (9.5, 0.5, 3.0), (20, 1, 0)])
        self.assertEqual(out, [3, 4])


class Trench(unittest.TestCase):
    def test_its_mouth_is_a_doorway_and_not_a_kerb(self):
        from zones import hall
        o = hall.trench_opening()
        right = o[o[:, 0] > hall.P2[0]]
        right = right[np.argsort(right[:, 1])]
        foot, top = right[0, 0], right[-1, 0]
        h = np.interp(foot + 0.15, right[:, 0], right[:, 1]) - right[0, 1]
        self.assertGreater(h, 0.14)                      # where it begins to rise it is a wall at once
        self.assertGreater(2 * (foot - hall.P2[0]), 5.0)     # and five metres are flat
        self.assertAlmostEqual(top - hall.P2[0], hall.TR_HALF + hall.wall_prof(hall.TR_TOP - hall.Z_UC)[-1, 0], places=6)

    def test_its_walls_turn_gently_into_it(self):
        from zones import hall
        P, M, top, rad, fy, al = hall.pit_two_path()
        k = len(hall.trench_cuts()) - 1
        self.assertAlmostEqual(rad[0], hall.TR_MOUTH_R)
        self.assertAlmostEqual(rad[k], hall.P2_R)
        z0 = hall.trench_z(P[:, 1])
        W = np.array([[P[i] + M[i] * d for d, _ in hall.wall_prof(top[i] - z0[i], rad[i])] for i in range(k + 1)])
        self.assertLess(np.ptp(W[:k + 1, -1, 0]), 0.16)                  # the top of the wall stays where it is, up to the fillet with the pit
        for h in (5, 15, 30):                            # along the trench no facet turns by more than 2.5 degrees
            d = np.diff(W[:, h], axis=0)
            a = np.degrees(np.unwrap(np.arctan2(d[:, 0], d[:, 1])))
            self.assertLess(np.abs(np.diff(a)).max(), 2.5)

    def test_its_walls_close_against_the_edge_of_the_floor_over_it(self):
        from zones import hall
        P, M, top, rad, fy, al = hall.pit_two_path()
        z0 = hall.trench_z(P[:, 1])
        n = 0
        for i in range(len(P)):
            if top[i] > hall.ZF - 1e-6:
                continue
            q = P[i] + M[i] * hall.wall_prof(top[i] - z0[i], rad[i])[-1, 0]
            self.assertGreater(np.hypot(*(q - np.array(hall.P2))), hall.PIT_R - 0.0005)      # it ends behind that edge: in front of it one could look in behind
            n += 1
        self.assertGreater(n, 100)


class Stage(unittest.TestCase):
    def test_it_grows_out_of_the_levee_bank(self):
        from zones import outfall
        p0, p1 = outfall.stage_prof(0.0), outfall.stage_prof(1.0)
        bank = outfall.BANK.prof((1, 0))
        self.assertAlmostEqual(p0[-1, 0], bank[-1, 0], delta=0.003)
        for h in (0.1, 0.6, 1.3, 2.0, 2.7):              # nothing of it stands out of the bank where it begins
            self.assertAlmostEqual(np.interp(h, p0[:, 1], p0[:, 0]), np.interp(h, bank[:, 1], bank[:, 0]), delta=0.006)
        n = outfall.STAGE_LIP
        self.assertEqual(len(p0), len(p1))
        self.assertAlmostEqual(p1[n, 1], outfall.STAGE_H)
        d = p1[n] - p1[n - 1]
        self.assertAlmostEqual(math.degrees(math.atan2(d[1], d[0])), outfall.STAGE_DEG, delta=1.5)
        self.assertAlmostEqual(p1[n + 1, 0] - p1[n, 0], outfall.STAGE_DECK)
        self.assertAlmostEqual(p1[n + 1, 1], p1[n, 1])
        self.assertAlmostEqual(p1[-1, 1], outfall.H)
        for p in (p0, p1, outfall.stage_prof(0.4)):      # the two curves themselves are smooth
            for q in (p[:n + 1], p[n + 1:]):
                a = np.degrees(np.arctan2(np.diff(q[:, 1]), np.diff(q[:, 0])))
                self.assertLess(np.abs(np.diff(a)).max(), 2.5)


class FishWeirs(unittest.TestCase):
    def test_every_pool_can_be_rolled_out_of_downstream(self):
        from zones import fishladder as f
        from layout import POOL_X0, POOL_X1
        for k in range(f.POOLS):
            y1, y0, zu, h = f.weir_place(k)
            xs = f.weir_xs(k)
            P = f.weir_points(k)
            self.assertAlmostEqual(y1 - y0, f.WEIR[-1][0])
            self.assertTrue(0.15 < h <= 0.28 + 1e-9)
            # level where the water goes through, and nowhere a step
            low = P[-1, :, 2] - zu
            self.assertLess(low.min(), 1e-6)
            self.assertAlmostEqual(low.max(), h, places=6)
            self.assertGreater(np.ptp(xs[low < 1e-6]), 1.25)
            self.assertLess(np.ptp(P[0, :, 2]), 1e-9)                         # the foot lies in the floor
            self.assertTrue(xs[0] < POOL_X0 + 0.2 < xs[-1] and xs[-1] > POOL_X1 - 0.2)
            for j in range(len(xs)):                                          # up it
                a = np.degrees(np.arctan2(np.diff(P[:, j, 2]), -np.diff(P[:, j, 1])))
                self.assertLess(a.max(), 20.0)
                self.assertLess(np.abs(np.diff(a)).max(), 2.5)
            for i in range(len(P)):                                           # and across it
                a = np.degrees(np.arctan2(np.diff(P[i, :, 2]), np.diff(P[i, :, 0])))
                self.assertLess(np.abs(np.diff(a)).max(), 2.5)
            # a grind along the side walls passes over it
            self.assertLess(zu + h, min(f.div_top(y0), f.div_top(y1)) - 0.079)


class Export(unittest.TestCase):
    def test_col_bin_and_glb(self):
        w = kit.World()
        z = w.zone("t")
        sh = z.sheet(1.0)
        sh.area([(0, 0), (30, 0), (30, 10), (0, 10)], "brick_paving")
        sh.build()
        with z.spot("Box"):
            z.prism([(0, 0), (4, 0), (4, 1.5), (0, 1.5)], 0.95, 1.42, "granite")
        d = tempfile.mkdtemp()
        export.collision(w, d)
        j = json.load(open(os.path.join(d, "col.json")))
        b = np.fromfile(os.path.join(d, "col.bin"), "<f4").reshape(-1, 3)
        self.assertEqual(len(b), j["tris"] * 3)
        self.assertEqual(set(j["surfaces"]), {"brick", "granite"})
        # Godot space is (x, z, -y): the sheet lies at height 1
        s, n = j["surfaces"]["brick"]
        self.assertTrue(np.allclose(b[s * 3:(s + n) * 3, 1], 1.0))
        self.assertLess(b[:, 2].min(), -9.0)
        names = {o["name"] for o in j["objects"]}
        self.assertIn("Box", names)
        tot = sum(c for o in j["objects"] for _, c in o["ranges"])
        self.assertEqual(tot, j["tris"])
        self.assertEqual(sum(c["count"] for c in j["chunks"]), j["tris"])
        export.visuals(w, d)
        g = open(os.path.join(d, "vis", "t.glb"), "rb").read()
        magic, ver, ln = struct.unpack("<4sII", g[:12])
        self.assertEqual((magic, ver, ln), (b"glTF", 2, len(g)))
        jl = struct.unpack("<I", g[12:16])[0]
        js = json.loads(g[20:20 + jl])
        self.assertEqual({m["name"] for m in js["materials"]}, {"brick_paving", "granite"})

    def test_what_is_drawn_has_no_pinholes_where_pieces_meet(self):
        w = kit.World()
        xs = np.linspace(0, 8, 41)
        a = w.zone("a").sheet(1.0)
        a.area([(0, 0), (8, 0), (8, 5), (0, 5)], "brick_paving")
        a.build()
        b = w.zone("b").sheet(1.0)
        b.area([(8, 0), (0, 0)] + [(x, -1.0 - 0.2 * math.sin(x)) for x in xs], "conc_slab")
        b.build()
        c = w.zone("c").sheet(1.0)
        c.area([(x, 5.0) for x in xs] + [(8, 6), (0, 6)], "granite")
        c.build()
        before = {z.name: export.flatten_vis(z) for z in w.zones.values()}
        fl = export.flatten(w)
        cut = lambda f: len(mesh.split_t_junctions(np.concatenate([q[0] for q in f.values()]).reshape(-1, 3), np.arange(3 * sum(len(q[0]) for q in f.values())).reshape(-1, 3))[2])
        self.assertGreater(cut(before), sum(len(f[0]) for f in before.values()) + 30)        # 39 corners of c lie on one border of a
        self.assertEqual(cut(fl), sum(len(f[0]) for f in fl.values()))
        for k, (Q, N, U, M, names) in fl.items():
            area = lambda q: 0.5 * np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1).sum()
            self.assertAlmostEqual(area(Q), area(before[k][0]), places=6)
            self.assertTrue(len(Q) == len(N) == len(U) == len(M))
            self.assertTrue(np.allclose(N, (0, 0, 1)))
            # the picture on them has not moved: what UV does on the old triangles it does on the new ones
            A = np.column_stack([before[k][0].reshape(-1, 3)[:, :2], np.ones(3 * len(before[k][0]))])
            f, res, _, _ = np.linalg.lstsq(A, before[k][2].reshape(-1, 2), rcond=None)
            self.assertTrue(np.allclose(np.column_stack([Q.reshape(-1, 3)[:, :2], np.ones(3 * len(Q))]) @ f, U.reshape(-1, 2), atol=1e-6))
        self.assertEqual(before["b"][4], fl["b"][4])
        d = tempfile.mkdtemp()
        st = export.visuals(w, d)
        self.assertEqual(st["a"]["tris"], len(fl["a"][0]))


class PropsTest(unittest.TestCase):
    """Things that stand about (zones/props.py)."""

    def test_drums_that_touch_are_solid_as_if_a_band_went_round_them(self):
        from zones import props
        groups = {}
        for q in props.things():
            if q["kind"] == "drums":
                groups.setdefault((q["zone"], q["named"]), []).append(q["at"][:2])
        self.assertEqual(sorted(len(g) for g in groups.values()), [3, 4])
        r = props.DRUM[0] / 2
        for g in groups.values():
            g = np.array(g)
            near = min(np.linalg.norm(a - b) for i, a in enumerate(g) for b in g[:i])
            self.assertLess(abs(near - 2 * r), 0.01)
            P = np.array(props.band(g, r))
            e = np.roll(P, -1, 0) - P
            turn = e[:, 0] * np.roll(e, -1, 0)[:, 1] - e[:, 1] * np.roll(e, -1, 0)[:, 0]
            self.assertTrue((turn > 0).all())                                  # convex, counter-clockwise
            n = np.stack([e[:, 1], -e[:, 0]], 1) / np.linalg.norm(e, axis=1)[:, None]
            for c in g:
                out = ((c[None] - P) * n).sum(1) + r                           # how far a drum stands out of it (its rounds are drawn with 24 sides)
                self.assertLess(out.max(), r * (1 - math.cos(math.pi / 24)) + 1e-4)
            area = 0.5 * abs((P[:, 0] * np.roll(P, -1, 0)[:, 1] - P[:, 1] * np.roll(P, -1, 0)[:, 0]).sum())
            self.assertLess(area, len(g) * (2 * r) ** 2)

    def test_nothing_stands_in_a_slot_at_the_boundary_wall(self):
        # a board fits in and a man does not: against it, or a metre and a half off it
        import layout
        from zones import props
        walls = [("y", 55.0, -0.2, layout.SP_X0), ("y", 50.0, layout.X_W, -36.0), ("x", layout.X_W, layout.LEVEE_S, 50.0), ("x", layout.X_E, layout.LEVEE_S, 53.4)]
        for q in props.things():
            w, _, d = q["size"]
            if q["yaw"] % 180 == 90:
                w, d = d, w
            (x, y, _) = q["at"]
            lo, hi = {"x": x - w / 2, "y": y - d / 2}, {"x": x + w / 2, "y": y + d / 2}
            for ax, at, a, b in walls:
                o = "y" if ax == "x" else "x"
                if hi[o] < a or lo[o] > b:
                    continue
                far = max(at - hi[ax], lo[ax] - at)
                self.assertTrue(abs(far) < 0.02 or far > 1.5 - 1e-6, (q["name"], ax, at, round(far, 2)))


if __name__ == "__main__":
    unittest.main()
