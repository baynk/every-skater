#!/usr/bin/env python3
"""Tests for the world frame, mirroring, retargeting and angle measures (written before export.py).

  .venv/bin/python -I tools/track/tests/test_export.py
"""
import os
import sys
import unittest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import numpy as np
import skeleton as sk
from test_fit import grabbing, synth


class TestWorld(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        import export
        cls.ex = export
        cls.d = synth(T=40)

    def test_axes(self):
        """Camera axes in, skater axes out: X along the board when rolling, Y up, chest of a regular rider towards +Z."""
        d = self.d
        T = len(d["t"])
        W = self.ex.to_world(d["Xc"], d["g"], np.arange(T) < 20, static=True)
        ax = W["X"][:, sk.J["nose_b"]] - W["X"][:, sk.J["tail_b"]]
        a = ax[:20].mean(0) / np.linalg.norm(ax[:20].mean(0))
        self.assertGreater(a[0], 0.999)
        # same shape as the truth (up to the origin)
        a = W["X"] - W["X"][:, [sk.J["pelvis"]]]
        b = d["X"] - d["X"][:, [sk.J["pelvis"]]]
        self.assertLess(np.abs(a - b).max(), 0.01)

    def test_mirror(self):
        X = self.d["X"][:5]
        M = self.ex.mirror(X)
        self.assertTrue(np.allclose(self.ex.mirror(M), X))
        self.assertTrue(np.allclose(M[:, sk.J["lkne"]], X[:, sk.J["rkne"]] * [1, 1, -1]))

    def test_retarget_lengths(self):
        """Any person in, exact standard bone lengths out, toes where they were."""
        X = self.d["X"][:12].copy()
        mult = {g: 1.0 for g in sk.GROUPS}
        mult.update(thigh=0.92, shank=1.04, uarm=0.9, trunk=1.03)
        Y = sk_scaled(X, mult)
        R = self.ex.retarget(Y, mult)
        L = sk.bone_lengths(R)
        keep = [i for i in sk.RIGID if sk.GROUP[i] != "board"]
        self.assertLess(np.abs(L[:, keep] - sk.LEN[keep]).max(), 1e-3)
        for s in "lr":
            self.assertLess(np.abs(R[:, sk.J[s + "toe"]] - Y[:, sk.J[s + "toe"]]).max(), 1e-6)

    def test_retarget_identity(self):
        X = self.d["X"][:12]
        R = self.ex.retarget(X, {g: 1.0 for g in sk.GROUPS})
        idx = [sk.J[n] for n in ("pelvis", "lkne", "rkne", "lwri", "rwri", "neck", "lank")]
        self.assertLess(np.abs(R[:, idx] - X[:, idx]).max(), 0.02)


def sk_scaled(X, mult):
    """Rebuild a pose with scaled segments, keeping directions, from the pelvis outwards (feet included)."""
    Y = X.copy()
    J = sk.J
    ch = [("pelvis", "lhip", "hips"), ("pelvis", "rhip", "hips"), ("lhip", "lkne", "thigh"), ("rhip", "rkne", "thigh"), ("lkne", "lank", "shank"), ("rkne", "rank", "shank"),
          ("lank", "lheel", "foot"), ("rank", "rheel", "foot"), ("lank", "ltoe", "foot"), ("rank", "rtoe", "foot"),
          ("pelvis", "spine", "trunk"), ("spine", "neck", "trunk"), ("neck", "lsho", "shoulders"), ("neck", "rsho", "shoulders"), ("lsho", "lelb", "uarm"), ("rsho", "relb", "uarm"),
          ("lelb", "lwri", "farm"), ("relb", "rwri", "farm"), ("lwri", "lhand", "hand"), ("rwri", "rhand", "hand"), ("neck", "head", "headlen"), ("head", "headtop", "headlen"),
          ("head", "nose", "headlen"), ("head", "lear", "headlen"), ("head", "rear", "headlen")]
    for a, b, g in ch:
        Y[:, J[b]] = Y[:, J[a]] + (X[:, J[b]] - X[:, J[a]]) * mult[g]
    return Y


class TestRegrip(unittest.TestCase):
    """A hand that holds the board keeps its place on it when the body is brought to the standard size; nothing else is upset."""

    def setUp(self):
        import export
        X = grabbing(np.arange(30) / 24.0)
        mult = {g: 1.0 for g in sk.GROUPS}
        mult.update(trunk=1.14, uarm=1.03, farm=1.06, hand=1.14, shank=0.91)
        self.X = sk_scaled(X, mult)                       # a long trunk: on the standard body the hand comes off the board
        self.R = export.retarget(self.X, mult)
        self.hold = np.zeros((30, 2), bool)
        self.hold[12:17, 1] = True
        self.Y = export.regrip(self.R, self.X, self.hold)

    def gap(self, Y):
        return np.linalg.norm(Y[:, sk.J["rhand"]] - self.X[:, sk.J["rhand"]], axis=1)

    def test_hand_stays(self):
        self.assertGreater(self.gap(self.R)[12:17].min(), 0.04, "the hand does not come off: the test proves nothing")
        self.assertLess(self.gap(self.Y)[12:17].max(), 0.02)

    def test_lengths_and_feet(self):
        L = sk.bone_lengths(self.Y)
        keep = [i for i in sk.RIGID if sk.GROUP[i] != "board"]
        self.assertLess(np.abs(L[:, keep] - sk.LEN[keep]).max(), 1e-3)
        low = [sk.J[s + q] for s in "lr" for q in ("hip", "kne", "ank", "heel", "toe")] + [sk.J["pelvis"], sk.J["nose_b"], sk.J["tail_b"]]
        self.assertLess(np.abs(self.Y[:, low] - self.R[:, low]).max(), 1e-9)

    def test_eased_in_and_out(self):
        self.assertLess(np.abs(self.Y[:6] - self.R[:6]).max(), 1e-9)
        self.assertLess(np.abs(self.Y[23:] - self.R[23:]).max(), 1e-9)
        moved = np.linalg.norm(self.Y - self.R, axis=2).max(1)
        self.assertLess(np.abs(np.diff(moved)).max(), 0.6 * moved.max())


class TestAngles(unittest.TestCase):
    def setUp(self):
        import export
        self.ex = export
        P = np.zeros((1, sk.NJ, 3))
        J = sk.J
        P[0, J["nose_b"]], P[0, J["tail_b"]] = [.4, sk.DROP, 0], [-.4, sk.DROP, 0]        # tips curve up above the deck
        P[0, J["pelvis"]] = [0, .7, 0]
        P[0, J["lhip"]], P[0, J["rhip"]] = [.09, .7, 0], [-.09, .7, 0]
        P[0, J["neck"]] = [0, .7 + .5, 0]
        P[0, J["lsho"]], P[0, J["rsho"]] = [.17, 1.2, 0], [-.17, 1.2, 0]
        for s, x in (("l", .2), ("r", -.2)):
            P[0, J[s + "kne"]] = [x, .35, .2]
            P[0, J[s + "ank"]] = [x, .085, 0]
            P[0, J[s + "elb"]] = [.17 * np.sign(x), .9, 0]           # straight down from the shoulder
            P[0, J[s + "wri"]] = [.17 * np.sign(x), .65, 0]
        P[0, J["head"]], P[0, J["nose"]], P[0, J["headtop"]] = [0, 1.4, 0], [.1, 1.4, 0], [0, 1.53, 0]
        P[0, J["lear"]], P[0, J["rear"]] = [0, 1.4, -.075], [0, 1.4, .075]
        self.P = P

    def test_zero(self):
        m = self.ex.angles(self.P)
        self.assertAlmostEqual(m["trunk_lean"][0], 0, delta=.5)
        self.assertAlmostEqual(m["shoulder_yaw"][0], 0, delta=.5)
        self.assertAlmostEqual(m["head_yaw"][0], 0, delta=.5)
        self.assertAlmostEqual(m["head_pitch"][0], 0, delta=.5)
        self.assertAlmostEqual(m["hip_height"][0], .7 / (sk.ANK_H + sk.SHANK + sk.THIGH), delta=.01)
        self.assertAlmostEqual(m["elbow_l"][0], 180, delta=1)

    def test_open_shoulders(self):
        """Left shoulder back (towards the heels, -Z), chest turning to face travel, counts positive."""
        P = self.P.copy()
        a = np.radians(30)
        P[0, sk.J["lsho"]] = [.17 * np.cos(a), 1.2, -.17 * np.sin(a)]
        P[0, sk.J["rsho"]] = [-.17 * np.cos(a), 1.2, .17 * np.sin(a)]
        self.assertAlmostEqual(self.ex.angles(P)["shoulder_yaw"][0], 30, delta=.5)

    def test_lean_and_pitch(self):
        P = self.P.copy()
        P[0, sk.J["neck"]] = [0, .7 + .5 * np.cos(.5), .5 * np.sin(.5)]
        m = self.ex.angles(P)
        self.assertAlmostEqual(m["trunk_lean"][0], np.degrees(.5), delta=.5)
        self.assertAlmostEqual(m["trunk_fwd"][0], np.degrees(.5), delta=.5)
        P[0, sk.J["nose_b"]], P[0, sk.J["tail_b"]] = [.4 * np.cos(.6), .4 * np.sin(.6), 0], [-.4 * np.cos(.6), -.4 * np.sin(.6), 0]
        self.assertAlmostEqual(self.ex.angles(P)["board_pitch"][0], np.degrees(.6), delta=.5)


class TestTiltedDeck(unittest.TestCase):
    """On a wall the deck's normal is not vertical: heights are measured along it and the board's roll is reported."""

    def test_height_and_roll(self):
        import export as ex
        X = synth(T=8)["X"]
        r = np.radians(35)
        R = np.array([[1, 0, 0], [0, np.cos(r), -np.sin(r)], [0, np.sin(r), np.cos(r)]])        # tips the normal towards +Z
        Y = X @ R.T
        nrm = np.tile(R @ np.array([0, 1.0, 0]), (8, 1))
        A0 = ex.angles(X - ex.deck(X)[2][:, None])
        A1 = ex.angles(Y - ex.deck(Y, 1.0, nrm)[2][:, None], 1.0, nrm, np.ones(8))
        self.assertLess(np.abs(A0["hip_height"] - A1["hip_height"]).max(), 0.01)
        self.assertLess(np.abs(A1["board_roll"] - 35).max(), 1.0)
        self.assertLess(np.abs(A0["board_roll"]).max(), 1.0)

    def test_no_board_origin(self):
        import export as ex
        X = synth(T=8)["X"] + [3.0, 2.0, 1.0]
        o = ex.body_origin(X)
        Y = X - o[:, None]
        self.assertLess(np.abs(Y[:, sk.J["pelvis"], [0, 2]]).max(), 1e-9)
        self.assertLess(abs(Y[:, sk.BODY, 1].min()), 0.03)


class TestUnswap(unittest.TestCase):
    def test_short_swaps_only(self):
        """A short left/right swap is undone; a long stretch is left as the detectors gave it."""
        import fuse
        from pose2d import J as PJ, JI
        T = 60
        xy = np.zeros((T, len(PJ), 2))
        for a, b in fuse.SWAPS:
            xy[:, JI[a]] = [0, 0]
            xy[:, JI[b]] = [60, 0]
        cf = np.ones((T, len(PJ)))
        sw = xy.copy()
        L = [JI[a] for a, _ in fuse.SWAPS]
        R = [JI[b] for _, b in fuse.SWAPS]
        for t in list(range(10, 14)) + list(range(30, 55)):
            sw[t, L + R] = sw[t, R + L]
        fuse.unswap(sw, cf.copy(), np.full(T, 100.0), fuse.SWAPS)
        self.assertTrue(np.allclose(sw[10:14], xy[10:14]))
        self.assertFalse(np.allclose(sw[30:55], xy[30:55]))


class TestArms(unittest.TestCase):
    """Style reads from the arms, so each segment says where a hand or elbow is a guess."""

    def test_ranges(self):
        import export as ex
        t = np.arange(10) / 10
        c = dict(wrist_l=[.9] * 10, wrist_r=[.9, .9, .1, .1, .1, .9, .9, .1, .9, .9], elbow_l=[.9] * 10, elbow_r=[.9] * 10)
        fr = [dict(t=float(t[i]), n=100 + i, joint_conf={k: v[i] for k, v in c.items()}) for i in range(10)]
        a = ex.arms(fr, [])
        self.assertEqual(a["wrist_l"], [])
        self.assertEqual([(r["t0"], r["t1"], r["frames"]) for r in a["wrist_r"]], [(0.2, 0.4, [102, 104]), (0.7, 0.7, [107, 107])])
        self.assertAlmostEqual(a["share_guessed"]["wrist_r"], 0.4)
        self.assertEqual(a["share_guessed"]["wrist_l"], 0)

    def test_joints_ignored_by_hand_are_guesses(self):
        import export as ex
        fr = [dict(t=i / 10, n=i, joint_conf=dict(wrist_l=.9, wrist_r=.9, elbow_l=.9, elbow_r=.9)) for i in range(5)]
        a = ex.arms(fr, [("wrist_l", (1, 2))])
        self.assertEqual([r["frames"] for r in a["wrist_l"]], [[1, 2]])


class TestHandsOnBoard(unittest.TestCase):
    """The record says which hand holds which edge and when; hands are named as exported (left = front)."""

    def test_names_and_times(self):
        import export
        ann = dict(grip=[("r", "heel", (119, 122))])
        ns, ts = [117, 118, 119, 120, 121, 122, 123], [0.0, .04, .08, .12, .16, .20, .24]
        want = dict(edge="heel", t0=0.08, t1=0.20, frames=[119, 122])
        self.assertEqual(export.grips(ns, ts, ann, False), [dict(hand="hand_r", **want)])
        self.assertEqual(export.grips(ns, ts, ann, True), [dict(hand="hand_l", **want)])
        self.assertEqual(export.grips(ns, ts, {}, True), [])
        self.assertTrue((export.holds(ns, ann, True)[:, 0] == np.array([0, 0, 1, 1, 1, 1, 0], bool)).all())
        self.assertFalse(export.holds(ns, ann, True)[:, 1].any())


class TestGuesses(unittest.TestCase):
    """Arms found hidden by eye: named as filmed in the annotations, as exported (front arm = left) in the file."""

    def test_names_follow_the_mirroring(self):
        import export as ex
        ann = dict(ignore=[("lwri", (1, 2)), ("lank", (1, 9))], guess=[("rwri", (4, 5)), ("relb", (4, 4))])
        self.assertEqual(ex.hidden(ann, False), [("wrist_l", (1, 2)), ("wrist_r", (4, 5)), ("elbow_r", (4, 4))])
        self.assertEqual(ex.hidden(ann, True), [("wrist_r", (1, 2)), ("wrist_l", (4, 5)), ("elbow_l", (4, 4))])
        self.assertEqual(ex.hidden({}, True), [])


class TestView(unittest.TestCase):
    """How the camera sees the rider follows from the direction of travel: 0 = to the right of the picture, 90 = at the camera."""

    def test_sides(self):
        import export as ex
        self.assertEqual(ex.view_of([0, 10], "regular", "static"), "side on, toe side, static camera")
        self.assertEqual(ex.view_of([180, 185], "regular", "pan"), "side on, heel side, moving camera")
        self.assertEqual(ex.view_of([180, 175], "goofy", "pan"), "side on, toe side, moving camera")

    def test_front_and_behind(self):
        import export as ex
        self.assertEqual(ex.view_of([90], "regular", "pan"), "from ahead, moving camera")
        self.assertEqual(ex.view_of([-88], "goofy", "pan"), "from behind, moving camera")
        self.assertEqual(ex.view_of([272], "goofy", "still"), "from behind, photographs ten a second")
        self.assertEqual(ex.view_of([45], "regular", "still"), "three quarter from ahead, toe side, photographs ten a second")

    def test_change(self):
        import export as ex
        self.assertEqual(ex.view_of([0, 45, 90], "regular", "pan"), "side on, toe side, then three quarter from ahead, toe side, then from ahead, moving camera")
        self.assertEqual(ex.view_of([0, 0, 45, 45, 0], "regular", "pan"), "side on, toe side, then three quarter from ahead, toe side, then side on, toe side, moving camera")


class TestBoardTurn(unittest.TestCase):
    """Turns of the board read off the film. `spin_deg` is written as ridden (+ = anticlockwise from above) and has the sign of the exported, left-foot-forward rider in the file.
    `flip` is written by the trick: a kickflip runs 0 to -360 whoever rides it."""

    ANN = dict(spin_deg={10: 0, 20: 180}, flip={10: 0, 20: -360})

    def test_as_ridden(self):
        import export as ex
        self.assertEqual(ex.board_turn(self.ANN, 15, False), dict(flip=-180, spin=90))
        self.assertEqual(ex.board_turn(self.ANN, 30, False), dict(flip=-360, spin=180))

    def test_mirrored_rider_spins_the_other_way(self):
        import export as ex
        self.assertEqual(ex.board_turn(self.ANN, 15, True), dict(flip=-180, spin=-90))

    def test_nothing_read(self):
        import export as ex
        self.assertEqual(ex.board_turn({}, 15, True), {})

    def test_backside_shove_its_turn_clockwise(self):
        """Every backside shove-it in the annotations turns clockwise once its rider stands left foot forward, the frontside one anticlockwise."""
        import export as ex
        from annot import ANN
        for name, sign in (("shoveit_c", -1), ("gos_tre", -1), ("gos_heel", -1), ("gos_3shove", -1), ("gos_rev", -1), ("gos_slip", -1), ("man_vkf", -1), ("man_kf", -1), ("man_sketchy", -1), ("man_side", -1), ("dp_manual", 1)):
            a = ANN[name]
            self.assertGreater(sign * ex.board_turn(a, max(a["spin_deg"]), a["stance"] == "goofy")["spin"], 90, name)


class TestCredit(unittest.TestCase):
    """Who must be named for an openly licensed clip; nothing for a clip that is for study only."""

    def test_names(self):
        import open_sources as q
        c = q.credit("tricks/commons-kickflip.ogv")
        self.assertEqual((c["author"], c["licence"], c["page"]), ("Medvedev", "CC BY-SA 3.0", "https://commons.wikimedia.org/wiki/File:Kickflip.ogv"))
        c = q.credit("real/commons-tokyo-2023-a.webm")
        self.assertEqual((c["author"], c["licence"]), ("RuinDig/Yuki Uchida", "CC BY 4.0"))
        c = q.credit("open/game-of-skate/game-of-skate.mpg")
        self.assertEqual((c["author"], c["licence"], c["page"]), ("Dan Callahan", "CC BY-SA 2.5", "https://archive.org/details/DanCallahanAGameofSKATE"))
        c = q.credit("open/tokyo-burst-russell-run")
        self.assertEqual((c["author"], c["licence"]), ("RuinDig/Yuki Uchida", "CC BY 4.0"))

    def test_study_only(self):
        import open_sources as q
        self.assertIsNone(q.credit("real/raw-mayhem-2021.mp4"))

    def test_licence_words(self):
        import open_sources as q
        self.assertEqual(q.words("creativecommons.org/publicdomain/zero/1.0/"), "CC0")
        self.assertEqual(q.words("http://creativecommons.org/licenses/by/3.0/"), "CC BY 3.0")
        self.assertEqual(q.words("creativecommons.org/licenses/by-sa/2.5/"), "CC BY-SA 2.5")
        self.assertEqual(q.words("creativecommons.org/licenses/publicdomain/"), "Public domain (CC dedication)")
        self.assertEqual(q.words("CC BY-SA 3.0 nl"), "CC BY-SA 3.0 nl")

    def test_every_open_segment_has_one(self):
        import open_sources as q
        from annot import ANN
        from segs import SEGS
        for n in ANN:
            if SEGS[n]["open"]:
                c = q.credit(SEGS[n]["file"])
                self.assertTrue(c and c["author"] and c["licence"] and c["page"].startswith("https://"), n)


class TestPersonScale(unittest.TestCase):
    """The board gives the rider's real height only where it was seen and is an ordinary one of about 0.80 m."""

    def test_ordinary_board(self):
        import export as ex
        p = ex.person_scale(1.06, {})
        self.assertEqual(p["normalised_height"], 1.78)
        self.assertEqual(p["normalised_over_real"], 1.06)
        self.assertAlmostEqual(p["real_height_if_board_is_0_80"], 1.68, delta=0.005)

    def test_longboard_or_no_board(self):
        import export as ex
        for ann in (dict(noscale="a longboard"), dict(noboard=True)):
            p = ex.person_scale(1.45, ann)
            self.assertEqual(p["normalised_height"], 1.78)
            self.assertIsNone(p["normalised_over_real"])
            self.assertIsNone(p["real_height_if_board_is_0_80"])
            self.assertTrue(p["why_none"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
