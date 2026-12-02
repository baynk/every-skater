"""mix.py with the look the light was made with gives that light; rooms take their own share of sky, bounced sun and lamps."""
import json
import os
import subprocess
import sys
import tempfile
import unittest

import numpy as np

from world import WORK

HERE = os.path.dirname(os.path.abspath(__file__))


ROOM = {"rooms": [{"name": "cellar", "lo": [0, -3, 0], "hi": [10, 2.2, 10], "sky": 2.0, "sun": 1.0, "lamp": 0.5},
                  {"name": "hall", "lo": [-5, -3, -20], "hi": [20, 12, 10], "sky": 1.6, "sun": 1.4, "lamp": 0.3}]}


class Rooms(unittest.TestCase):
    def k(self, p, n, look=ROOM):
        import light
        return light.rooms(np.array([p], np.float32), np.array([n], np.float32), look)[0]

    def test_no_rooms_no_change(self):
        np.testing.assert_allclose(self.k([1, 1, 1], [0, 1, 0], {}), [1, 1, 1])

    def test_inside_and_outside(self):
        np.testing.assert_allclose(self.k([5, 6, -10], [0, 1, 0]), [1.6, 1.4, 0.3], atol=1e-5)          # its air and floor
        np.testing.assert_allclose(self.k([20, 6, -10], [-1, 0, 0]), [1.6, 1.4, 0.3], atol=1e-5)        # the inner face of its wall
        np.testing.assert_allclose(self.k([20.4, 6, -10], [1, 0, 0]), [1, 1, 1], atol=1e-5)             # and the outer one
        np.testing.assert_allclose(self.k([25, 6, -10], [0, 1, 0]), [1, 1, 1], atol=1e-5)

    def test_the_first_named_wins(self):
        np.testing.assert_allclose(self.k([5, -0.5, 5], [0, 1, 0]), [2.0, 1.0, 0.5], atol=1e-5)         # in the cellar below the hall
        np.testing.assert_allclose(self.k([5, 2.2, 5], [0, -1, 0]), [2.0, 1.0, 0.5], atol=1e-5)         # its ceiling
        np.testing.assert_allclose(self.k([5, 2.5, 5], [0, 1, 0]), [1.6, 1.4, 0.3], atol=1e-5)          # the hall's floor over it

    def test_no_step_through_a_door(self):
        x = np.arange(15, 25, 0.05)
        import light
        P = np.stack([x, np.full_like(x, 2.5), np.full_like(x, -10)], 1).astype(np.float32)
        k = light.rooms(P, np.tile(np.array([[0, 1, 0]], np.float32), (len(x), 1)), ROOM)
        self.assertLess(np.abs(np.diff(k[:, 2])).max(), 0.06)

    def test_a_room_may_begin_softly_along_one_axis(self):
        import light
        room = {"rooms": [{"name": "bay", "lo": [0, 0, 0], "hi": [20, 2, 10], "soft": [4.0, 1.1, 1.1], "sky": 3.0, "sun": 1.0, "lamp": 1.0}]}
        x = np.array([-1.0, 0.0, 1.0, 2.0, 3.0, 10.0])
        P = np.column_stack([x, np.zeros(6), np.full(6, 5.0)]).astype(np.float32)
        k = light.rooms(P, np.tile(np.array([[0, 1, 0]], np.float32), (6, 1)), room)[:, 0]
        self.assertTrue((np.diff(k[:5]) > 0).all(), k)                          # it comes over four metres
        self.assertLess(np.diff(k).max() / 2.0, 0.95)
        self.assertAlmostEqual(float(k[-1]), 3.0, places=4)                     # and the floor in its middle has all of it

    def test_the_level_has_the_rooms_named(self):
        look = json.load(open(os.path.join(HERE, "look.json")))
        have = {g["name"]: g for g in json.load(open(os.path.join(WORK, "geo", "probes.json")))}
        for r in look.get("rooms", []):
            if "in" in r:                                                  # part of a room: it lies in it, and is named before it
                w = have[r["in"]]
                self.assertTrue((np.array(r["lo"]) >= np.array(w["lo"]) - 0.6).all() and (np.array(r["hi"]) <= np.array(w["hi"]) + 0.6).all(), r["name"])
                names = [q["name"] for q in look["rooms"]]
                self.assertLess(names.index(r["name"]), names.index(r["in"]))
                continue
            if r.get("yard"):                                              # out of doors: what the walls in the sun throw back; no part of a room, and only that light is another
                for q in have.values():
                    if q["name"] in [n["name"] for n in look["rooms"]]:
                        self.assertTrue((np.array(r["hi"]) <= np.array(q["lo"])).any() or (np.array(r["lo"]) >= np.array(q["hi"])).any(), "%s lies in %s" % (r["name"], q["name"]))
                self.assertEqual((r.get("sky", 1.0), r.get("lamp", 1.0)), (1.0, 1.0))
                self.assertLessEqual(r["sun"], 1.6)
                continue
            self.assertIn(r["name"], have)
            np.testing.assert_allclose(r["lo"] + r["hi"], have[r["name"]]["lo"] + have[r["name"]]["hi"], atol=0.6)


class Lamps(unittest.TestCase):
    def test_bulbs_of_one_colour(self):
        import light
        look = dict(sky_tint=[0, 0, 0], sky_gain=1.0, sun_color=[0, 0, 0], sun_energy=1.0, bounce_gain=1.0, lamp_color=[1.0, 1.0, 1.0], lamp_gain=1.0, shade_lift=0.0, shade_ref=0.25, shade_max=3.0)
        z = np.zeros((1, 1, 3), np.float32)
        red = np.array([[[0.9, 0.19, 0.08]]], np.float32)
        y = lambda c: float(c.reshape(3) @ [0.2, 0.7, 0.1])
        was = light.combine(z, z, red, look)
        np.testing.assert_allclose(was, red, atol=1e-6)                        # said nothing: as it was baked
        half = light.combine(z, z, red, dict(look, lamp_sat=0.3))
        none = light.combine(z, z, red, dict(look, lamp_sat=0.0))
        np.testing.assert_allclose(none, np.full((1, 1, 3), y(red)), atol=1e-6)
        self.assertAlmostEqual(y(half), y(red), places=5)                      # as bright, only paler
        self.assertLess(np.ptp(half), 0.31 * np.ptp(red))


class Hue(unittest.TestCase):
    def test_at_a_charts_border_light_keeps_its_own_hue(self):
        import light
        rng = np.random.default_rng(1)
        chart = np.full((24, 40), -1)
        chart[2:22, 2:20] = 0
        chart[2:22, 20:38] = 1
        ok = chart >= 0
        warm, cold = np.array([0.5, 0.4, 0.3]), np.array([0.3, 0.4, 0.6])
        raw = np.where((chart == 0)[..., None], warm, cold) * ok[..., None] * (1 + 0.1 * rng.normal(size=chart.shape))[..., None]
        out = np.where((chart == 0)[..., None], warm, cold) * ok[..., None]
        out[:, 18:22] = [0.45, 0.40, 0.45]                                     # what a filter that looks over the border makes of it
        y = out @ [0.2, 0.7, 0.1]
        got = light.own_hue(out.astype(np.float32), raw.astype(np.float32), chart, ok)
        np.testing.assert_allclose(got @ [0.2, 0.7, 0.1], y, rtol=1e-4)
        for c, want in ((0, warm), (1, cold)):
            q = got[chart == c]
            np.testing.assert_allclose(q / q.sum(1, keepdims=True), np.tile(want / want.sum(), (len(q), 1)), atol=0.01)


class Mix(unittest.TestCase):
    def test_the_same_look_gives_the_same_light(self):
        if not os.path.exists(os.path.join(WORK, "light", "ab_0.npz")) or not os.path.exists(os.path.join(WORK, "bake", "hi", "PA.npy")):
            self.skipTest("the bake's parts are not here")
        with tempfile.TemporaryDirectory(dir=WORK) as d:
            subprocess.run([sys.executable, "-W", "ignore", os.path.join(HERE, "mix.py"), d], check=True, capture_output=True)
            for f in ("lm_0.bin", "lm_3.bin", "vol.bin"):
                a, b = (np.fromfile(os.path.join(x, "light", f), np.float16).astype(np.float32) for x in (WORK, d))
                self.assertEqual(len(a), len(b))
                # (the parts are kept in half floats: a hair of rounding)
                self.assertLess(np.abs(a - b).max() / max(np.abs(a).max(), 1e-6), 2e-3, f)

    def test_darker_lamps_darken_the_hall_and_nothing_else(self):
        if not os.path.exists(os.path.join(WORK, "light", "ab_0.npz")) or not os.path.exists(os.path.join(WORK, "bake", "hi", "PA.npy")):
            self.skipTest("the bake's parts are not here")
        import light
        look = json.load(open(os.path.join(HERE, "look.json")))
        look["rooms"] = [{"name": "Turbine hall", "lo": [-4.0, 2.3, -20.0], "hi": [44.0, 17.6, 4.0], "sky": 1.0, "sun": 1.0, "lamp": 0.2}] + [r for r in look["rooms"] if r.get("yard")]      # (the yards are no rooms: out there all is as it is)
        with tempfile.TemporaryDirectory(dir=WORK) as d:
            json.dump(look, open(os.path.join(d, "look.json"), "w"))
            subprocess.run([sys.executable, "-W", "ignore", os.path.join(HERE, "mix.py"), d, "--look", os.path.join(d, "look.json")], check=True, capture_output=True)
            g, info = light.geo()
            n = [0, 0]
            for p in range(info["pages"]):
                a, b = (np.fromfile(os.path.join(x, "light", "lm_%d.bin" % p), np.float16).astype(np.float32).reshape(info.get("res", 2048), -1, 3) for x in (WORK, d))
                tx = light.texels(g, p, a.shape[0])
                y = tx["P"]
                hall = tx["ok"] & (y[..., 0] > 0) & (y[..., 0] < 40) & (y[..., 1] > 3) & (y[..., 1] < 8) & (y[..., 2] > -18) & (y[..., 2] < 2)
                out = tx["ok"] & ((y[..., 0] < -8) | (y[..., 0] > 48))
                if hall.any():
                    self.assertLess(b[hall].mean(), 0.75 * a[hall].mean())
                if out.any():
                    self.assertLess(np.abs(a[out] - b[out]).max(), 2e-2)
                n[0] += hall.sum()
                n[1] += out.sum()
            self.assertGreater(min(n), 10000)


if __name__ == "__main__":
    unittest.main()
