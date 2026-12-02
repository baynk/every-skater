"""Duplicate frames, true time and left/right leg rules. Run: .venv/bin/python -I tools/track/tests/test_time.py"""
import json
import os
import sys
import unittest
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import numpy as np
import timing
from pose2d import JI


class TestDuplicates(unittest.TestCase):
    def test_every_fifth_frame_repeated(self):
        ns = list(range(3600, 3660))
        diff = np.array([np.nan] + [0.05 if n % 5 == 4 else 3.0 + (n % 3) for n in ns[1:]])
        d = timing.find_dups(ns, diff)
        self.assertEqual(d, [n for n in ns[1:] if n % 5 == 4])

    def test_slow_passage_is_not_a_duplicate(self):
        ns = list(range(100))
        diff = np.array([np.nan] + [3.0] * 49 + [1.0] * 50)
        self.assertEqual(timing.find_dups(ns, diff), [])

    def test_lone_repeat_is_ignored(self):
        """One repeat in a clip is a glitch of the tracker's or of a cut, not a cadence: the clock must not change."""
        ns = list(range(100))
        diff = np.array([np.nan] + [3.0] * 99)
        diff[40] = 0.01
        self.assertEqual(timing.true_fps(30.0, ns, timing.find_dups(ns, diff)), 30.0)

    def test_true_rate(self):
        ns = list(range(3600, 3660))
        self.assertAlmostEqual(timing.true_fps(29.97, ns, [n for n in ns if n % 5 == 4]), 23.976, places=3)
        ns = list(range(30, 90))
        self.assertAlmostEqual(timing.true_fps(30.0, ns, [n for n in ns if n % 6 == 4]), 25.0, places=3)


class TestClock(unittest.TestCase):
    ns = [3600, 3601, 3602, 3603, 3605, 3606, 3607, 3608, 3610]

    def test_kept_frames_are_evenly_spaced(self):
        t = timing.seconds(self.ns, 24.0, self.ns)
        np.testing.assert_allclose(np.diff(t), 1 / 24.0, atol=1e-9)

    def test_between_frames(self):
        self.assertAlmostEqual(timing.seconds(self.ns, 24.0, 3604), 3.5 / 24)
        self.assertAlmostEqual(timing.seconds(self.ns, 24.0, 3606.5), 5.5 / 24)

    def test_outside(self):
        rate = 8 / 10                                             # true frames per video frame, on average
        self.assertAlmostEqual(timing.seconds(self.ns, 24.0, 3599), -rate / 24)
        self.assertAlmostEqual(timing.seconds(self.ns, 24.0, 3612), (8 + 2 * rate) / 24)

    def test_plain_clip(self):
        ns = list(range(10, 40))
        self.assertAlmostEqual(timing.seconds(ns, 24.0, 22.5), 12.5 / 24)
        self.assertAlmostEqual(timing.seconds(ns, 24.0, 8), -2 / 24)


class TestLegRules(unittest.TestCase):
    def arrays(self):
        xy = np.zeros((4, max(JI.values()) + 1, 2))
        cf = np.ones(xy.shape[:2])
        for s, x in (("l", 10.0), ("r", 50.0)):
            for k in ("kne", "ank", "heel", "bt", "st"):
                xy[:, JI[s + k]] = (x, 100.0)
        cf[:, JI["lkne"]] = 0.3
        return xy, cf

    def test_swaps_only_where_the_rule_is_broken(self):
        xy, cf = self.arrays()
        n = timing.leg_rules(xy, cf, [0, 1, 2, 3], [(1, 2, "R left of L")])
        self.assertEqual(n, 2)
        self.assertEqual(xy[0, JI["rank"], 0], 50)
        self.assertEqual(xy[1, JI["rank"], 0], 10)
        self.assertEqual(xy[2, JI["lkne"], 0], 50)
        self.assertEqual(cf[1, JI["rkne"]], 0.3)                 # confidences go with the points
        self.assertEqual(xy[3, JI["rank"], 0], 50)

    def test_tells_which_frames(self):
        xy, cf = self.arrays()
        got = []
        timing.leg_rules(xy, cf, [0, 1, 2, 3], [(1, 2, "R left of L")], got)
        self.assertEqual(got, [1, 2])

    def test_already_right(self):
        xy, cf = self.arrays()
        self.assertEqual(timing.leg_rules(xy, cf, [0, 1, 2, 3], [(0, 3, "R right of L")]), 0)

    def test_vertical_rule(self):
        xy, cf = self.arrays()
        xy[:, JI["rank"], 1] = 90                                 # right foot higher in the picture = further away
        self.assertEqual(timing.leg_rules(xy, cf, [0, 1, 2, 3], [(0, 3, "R below L")]), 4)


class TestSides(unittest.TestCase):
    """A rider facing the camera is sometimes taken for one seen from the back: shoulders with their arms, hips and ears each go to the side that was read off the picture."""

    def arrays(self):
        n = 3
        xy = np.zeros((n, len(JI), 2))
        cf = np.ones((n, len(JI)))
        for j, x in dict(lsho=80, rsho=20, lelb=95, relb=5, lwri=110, rwri=-10, lhip=70, rhip=30, lear=55, rear=45, lkne=75, rkne=25).items():
            xy[:, JI[j], 0] = x
        for a in ("sho", "elb", "wri"):                    # the second picture has its shoulders and arms on the wrong sides
            xy[1, [JI["l" + a], JI["r" + a]]] = xy[1, [JI["r" + a], JI["l" + a]]]
        xy[2, [JI["lhip"], JI["rhip"]]] = xy[2, [JI["rhip"], JI["lhip"]]]      # the third its hips
        cf[1, JI["lwri"]] = 0.2
        return xy, cf

    def test_each_part_by_itself(self):
        xy, cf = self.arrays()
        got = timing.side_rules(xy, cf, [5, 6, 7], [(5, 7, "R left of L")])
        self.assertEqual(got, dict(shoulders=[1], hips=[2], ears=[]))
        for i in range(3):
            self.assertEqual([xy[i, JI[j], 0] for j in ("lsho", "rsho", "lwri", "rwri", "lhip", "rhip", "lear", "lkne")], [80, 20, 110, -10, 70, 30, 55, 75])
        self.assertEqual(cf[1, JI["rwri"]], 0.2)           # confidences go with the points

    def test_only_in_its_range(self):
        xy, cf = self.arrays()
        self.assertEqual(timing.side_rules(xy, cf, [5, 6, 7], [(7, 9, "R left of L")]), dict(shoulders=[], hips=[2], ears=[]))
        self.assertEqual(timing.side_rules(xy, cf, [5, 6, 7], None), dict(shoulders=[], hips=[], ears=[]))


class TestBetween(unittest.TestCase):
    """Points read off every few pictures, filled in a straight line for the pictures between them."""

    def test_straight_line(self):
        from annot_open import between
        got = between({10: dict(lwri=(0, 100), lelb=(5, 5)), 14: dict(lwri=(40, 60))})
        self.assertEqual(sorted(got), [10, 11, 12, 13, 14])
        self.assertEqual(got[12], dict(lwri=(20, 80)))     # only what both ends have
        self.assertEqual(got[10], dict(lwri=(0, 100), lelb=(5, 5)))

    def test_not_over_a_long_gap(self):
        from annot_open import between
        self.assertEqual(sorted(between({10: dict(lwri=(0, 0)), 30: dict(lwri=(9, 9))}, most=8)), [10, 30])


class TestFrames(unittest.TestCase):
    def test_missing_frames_are_decoded_again(self):
        """The frame cache is thrown away to save disk; asking for a frame brings it back from the clip."""
        import tempfile
        import segio
        old = segio.WORK
        with tempfile.TemporaryDirectory() as t:
            segio.WORK = t
            try:
                im = segio.load_frame("ollie_c1", 25)
                self.assertIsNotNone(im)
                self.assertEqual(im.ndim, 3)
                self.assertTrue(os.path.exists(os.path.join(t, "ollie_c1", "f", "000025.jpg")))
            finally:
                segio.WORK = old


class TestFilmTime(unittest.TestCase):
    """A burst of photographs shown as a slide show: the place in the film is counted in film frames, the motion in real seconds."""

    def test_rates(self):
        import segio
        self.assertAlmostEqual(segio.fps("tok_a"), 10.0)
        self.assertAlmostEqual(segio.film_fps("tok_a"), 24.0, delta=0.01)
        self.assertAlmostEqual(segio.film_fps("ollie_c1"), segio.fps("ollie_c1"))

    def test_place(self):
        import segio
        self.assertAlmostEqual(segio.place("tok_a", 240)["start"], 10.0, delta=0.01)
        self.assertEqual(segio.place("nis_slam", 3822)["photo"], 3822)                # no film: which photograph
        self.assertNotIn("start", segio.place("nis_slam", 3822))

    def test_holds(self):
        """Seconds of film per 0.1 s of real time, for each clip."""
        import segio
        self.assertAlmostEqual(segio.slowdown("tok_a"), 29 / 2.4, delta=0.02)
        self.assertAlmostEqual(segio.slowdown("tok_c"), 10.0, delta=0.02)
        self.assertEqual(segio.slowdown("ollie_c1"), 1.0)


class TestSeeking(unittest.TestCase):
    """A frame number is the same picture wherever decoding starts (programme streams seek badly, and some films start late)."""
    def test_same_picture_from_two_starts(self):
        import segio
        from segs import SEGS
        seen = set()
        for name, s in SEGS.items():
            if "file" not in s or s.get("photos") or s.get("fields") or s["file"] in seen:
                continue
            p = os.path.join(segio.CLIPS, s["file"])
            if not os.path.isfile(p):
                continue
            seen.add(s["file"])
            v = segio.video(name)
            n = s["f"][0] + 3 if "f" in s else s["frames"][0]
            n = min(n, v.nframes - 1)
            a = {k: im for k, im in v.frames(n, n + 1)}
            b = {k: im for k, im in v.frames(max(0, n - 9), n + 1)}
            self.assertIn(n, a, s["file"])
            self.assertIn(n, b, s["file"])
            self.assertLess(float(np.abs(a[n].astype(float) - b[n].astype(float)).mean()), 1.0, (s["file"], n))


class TestPhotos(unittest.TestCase):
    def test_numbers_and_pictures(self):
        import segio
        ns = segio.frame_numbers("nis_slam")
        self.assertEqual(ns[:3], [3820, 3821, 3822])
        self.assertEqual(segio.fps("nis_slam"), 10.0)
        im = segio.load_frame("nis_slam", 3821)
        self.assertEqual(im.shape, (1440, 1920, 3))

    def test_focal_length(self):
        """Each photo carries its focal length; the camera's sensor is 6.17 mm wide and the photo 1920 pixels."""
        import segio
        f = segio.focal_px("rus_kf50", [5669, 5702])
        self.assertAlmostEqual(f[0], 31.23 / 6.17 * 1920, delta=20)
        self.assertAlmostEqual(segio.focal_px("rus_bank", [5614])[0], 26.12 / 6.17 * 1920, delta=20)
        self.assertEqual(len(f), 2)
        with self.assertRaises(KeyError):
            segio.focal_px("gos_tre", [528])

    def test_camera_takes_it_photo_by_photo(self):
        import build
        import segio
        ns = segio.frame_numbers("rus_tre")[:20]
        f, g = build.camera("rus_tre", ns, 1920, 1440, dict(f="exif", pitch=3))
        np.testing.assert_allclose(f, segio.focal_px("rus_tre", ns))
        f, g = build.camera("rus_tre", ns, 1920, 1440, dict(f={ns[0]: 8000, ns[10]: 9000}, pitch=3))
        self.assertAlmostEqual(f[5], 8500)
        self.assertAlmostEqual(f[19], 9000)
        np.testing.assert_allclose(g[:, 2], np.sin(np.radians(3)), atol=1e-9)
        f, g = build.camera("rus_tre", ns, 1920, 1440, dict(f="exif", pitch=3, roll_deg={ns[0]: 0, ns[10]: -4}))
        np.testing.assert_allclose(np.degrees(np.arctan2(-g[:, 0], g[:, 1]))[[0, 5, 19]], [0, -2, -4], atol=1e-6)


class TestBurstPace(unittest.TestCase):
    """Photographs of a burst are a tenth of a second apart: none of those used came late (research/track/burst_clock.json, written by burst.py)."""

    def test_no_photo_came_late(self):
        import segio
        j = json.load(open(os.path.join(segio.OUT, "burst_clock.json")))
        from annot import ANN
        self.assertGreater(len(j["pace"]), 15)
        for r in j["pace"]:
            a, b = ANN[r["segment"]]["use"]
            self.assertEqual([n for n in r["late_after"] if a <= n < b], [], r["segment"])

    def test_rate(self):
        import segio
        j = json.load(open(os.path.join(segio.OUT, "burst_clock.json")))
        self.assertLess(j["exif"]["all_low"], 10.0)
        self.assertGreater(j["exif"]["all_high"], 10.0)
        self.assertLess(j["exif"]["all_high"] - j["exif"]["all_low"], 0.5)
        self.assertLess(abs(j["free_fall_films"]["seconds_per_photo"] - 0.1), 2 * j["free_fall_films"]["standard_error"])


class TestPhoneClip(unittest.TestCase):
    def test_stands_upright(self):
        """A phone film kept on its side with a rotation flag comes out upright, and its rows belong together."""
        import segio
        from video import Video
        v = Video(os.path.join(segio.CLIPS, "open", "maner76-school", "maner76-school-MOV-0035.mp4"))
        self.assertEqual((v.w, v.h), (1080, 1920))
        im = v.frame(5)
        self.assertEqual(im.shape, (1920, 1080, 3))
        self.assertLess(np.abs(np.diff(im.astype(int), axis=0)).mean(), 15)


class TestFields(unittest.TestCase):
    def test_interlaced_film_gives_two_pictures_a_frame(self):
        import segio
        self.assertAlmostEqual(segio.fps("high_ollie"), 50.0)
        ns = segio.frame_numbers("high_ollie")
        a, b, c = (segio.load_frame("high_ollie", n).astype(int) for n in ns[60:63])
        self.assertEqual(a.shape, b.shape)
        self.assertGreater(a.shape[1], a.shape[0])
        self.assertGreater(np.abs(a - b).mean(), 0.3)                  # the second field is another moment
        self.assertGreater(np.abs(b - c).mean(), 0.3)
        self.assertAlmostEqual(segio.place("high_ollie", 950)["start"], 19.0, delta=0.05)      # 50 pictures a second


class TestOpen(unittest.TestCase):
    def test_open_directory_is_open(self):
        from segs import SEGS
        self.assertTrue(SEGS["nis_slam"]["open"])
        self.assertTrue(SEGS["high_ollie"]["open"])
        self.assertTrue(SEGS["ollie_c1"]["open"])
        self.assertFalse(SEGS["may_boardslide"]["open"])


class TestStillBoxes(unittest.TestCase):
    def test_each_photo_keeps_its_own_box(self):
        """Between photographs the camera jumps, so a neighbour's box says nothing; in film the widest of three neighbours is half followed."""
        import quick
        b = np.array([[100, 100, 200, 400], [900, 120, 1000, 420], [100, 100, 200, 400]], float)
        s = quick.widen(b, True)
        np.testing.assert_allclose(s[1], [900 - 18, 120 - 18, 1000 + 18, 420 + 18])
        f = quick.widen(b, False)
        self.assertLess(f[1, 0], 600)


if __name__ == "__main__":
    unittest.main()
