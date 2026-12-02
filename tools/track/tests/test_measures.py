#!/usr/bin/env python3
"""Tests for the statistics and the pose library (written before measures.py and poses.py).

  .venv/bin/python -I tools/track/tests/test_measures.py
"""
import json
import os
import sys
import unittest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import numpy as np


class TestSampling(unittest.TestCase):
    def setUp(self):
        import measures
        self.m = measures

    def test_between_frames(self):
        ns = [10, 11, 13, 14]                                      # 12 was a repeat and is gone
        A = dict(knee=np.array([100.0, 110.0, 120.0, 130.0]))
        self.assertAlmostEqual(self.m.sample(A, ns, 10.5)["knee"], 105.0)
        self.assertAlmostEqual(self.m.sample(A, ns, 12)["knee"], 115.0)

    def test_outside_is_dropped(self):
        A = dict(knee=np.array([100.0, 110.0]))
        self.assertIsNone(self.m.sample(A, [10, 11], 13))
        self.assertIsNone(self.m.sample(A, [10, 11], 8))
        self.assertAlmostEqual(self.m.sample(A, [10, 11], 9.6)["knee"], 100.0)      # half a frame outside is still the end frame

    def test_yaw_does_not_jump(self):
        """An angle that passes +-180 between two frames must not average to 0."""
        A = dict(shoulder_yaw=np.array([175.0, -175.0]))
        v = self.m.sample(A, [1, 2], 1.5)["shoulder_yaw"]
        self.assertGreater(abs(v), 174)

    def test_stats(self):
        s = self.m.stats({"a": 1.0, "b": 3.0, "c": None})
        self.assertEqual((s["mean"], s["min"], s["max"], s["n"]), (2.0, 1.0, 3.0, 2))
        self.assertIsNone(self.m.stats({"a": None}))

    def test_skip(self):
        """Measures named as unreliable for a segment are left out, by prefix."""
        row = dict(knee_l=1, trunk_fwd=2, trunk_along=3)
        self.assertEqual(sorted(self.m.without(row, ["trunk"])), ["knee_l"])
        self.assertEqual(sorted(self.m.without(row, ["trunk_al"])), ["knee_l", "trunk_fwd"])

    def test_skip_in_one_move(self):
        """A measure may be unreliable in one move of a segment and fine in the others."""
        ann = dict(unsure=["head"], unsure_in=dict(fifty_fifty=["board_yaw"]))
        self.assertEqual(sorted(self.m.unsure_for(ann, "fifty_fifty")), ["board_yaw", "head"])
        self.assertEqual(self.m.unsure_for(ann, "landing"), ["head"])
        self.assertEqual(self.m.unsure_for({}, "landing"), [])
        ann = dict(unsure_in={"crouch:pop": ["hip_yaw"]})                       # or only at one event of it
        self.assertEqual(self.m.unsure_for(ann, "crouch", "pop"), ["hip_yaw"])
        self.assertEqual(self.m.unsure_for(ann, "crouch", "crouch_low"), [])

    def test_arms_not_seen_are_left_out(self):
        """Elbow and hand of a side do not count at an event whose picture, or either picture round it, does not show them."""
        arms = dict(wrist_l=[dict(frames=[10, 12])], elbow_l=[], wrist_r=[], elbow_r=[dict(frames=[20, 20])])
        ns = [8, 10, 12, 14, 16, 18, 20]
        self.assertEqual(self.m.unseen(arms, ns, 11), ["elbow_l", "hand_l"])
        self.assertEqual(self.m.unseen(arms, ns, 13), ["elbow_l", "hand_l"])
        self.assertEqual(self.m.unseen(arms, ns, 14), [])
        self.assertEqual(self.m.unseen(arms, ns, 19.5), ["elbow_r", "hand_r"])
        self.assertEqual(self.m.unseen(arms, ns, 7.8), [])
        self.assertEqual(self.m.unseen(arms, ns, 20.4), ["elbow_r", "hand_r"])

    def test_turns(self):
        """How long a flip or a spin takes, whichever way it goes."""
        k = self.m.turning({10: 0, 14: -180, 20: -360}, lambda v: v / 10)
        self.assertAlmostEqual(k["rotation_seconds"], 1.0)
        self.assertAlmostEqual(k["mean_turns_per_second"], 1.0)
        self.assertAlmostEqual(k["half_turn_share_of_time"], 0.4)
        h = self.m.turning({10: 0, 14: 180, 20: 360}, lambda v: v / 10)
        self.assertEqual(h["half_turn_share_of_time"], k["half_turn_share_of_time"])
        self.assertEqual(h["degrees"], 360)
        half = self.m.turning({10: 0, 15: 180}, lambda v: v / 10)
        self.assertAlmostEqual(half["mean_turns_per_second"], 1.0)
        self.assertAlmostEqual(half["half_turn_share_of_time"], 0.5)         # of its own way

    def test_fit_gravity(self):
        """The time scale of a clip from a fall: 1.0 when the clip is at true speed, 0.5 when it runs at half speed."""
        t = np.arange(12) / 24.0
        y = 2.0 * t - 0.5 * 9.81 * t ** 2
        self.assertAlmostEqual(self.m.gravity(t, y), 9.81, places=3)
        self.assertAlmostEqual(self.m.gravity(t * 2, y), 9.81 / 4, places=3)


class TestIndexText(unittest.TestCase):
    """How the index names a place in a film, or in a row of photographs; and the share of guesses of an arm."""

    def test_where(self):
        import index
        self.assertEqual(index.where(dict(file="refs/clips/real/x.webm", start=1.0, end=2.5, frame_start=24, frame_end=60)), "real/x.webm 1.00-2.50")
        self.assertEqual(index.where(dict(file="refs/clips/open/tokyo-burst-oda-run", start=None, end=None, frame_start=2956, frame_end=2965)), "open/tokyo-burst-oda-run photographs 2956-2965")

    def test_arm_words(self):
        import index
        share = dict(elbow_l=0.02, wrist_l=0.5, elbow_r=0, wrist_r=0.1)
        self.assertEqual(index.arm_words(share), "front wrist 50 %, back wrist 10 %")
        self.assertEqual(index.arm_words(dict(elbow_l=0, wrist_l=0, elbow_r=0, wrist_r=0)), "seen")
        self.assertEqual(index.arm_words(dict(elbow_l=0.4, wrist_l=0.4, elbow_r=0.2, wrist_r=0.0)), "front arm 40 %, back elbow 20 %")


class TestThin(unittest.TestCase):
    """What the index says is thinly covered comes from the list of moves, study cuts not counted."""

    def test_few_and_armless(self):
        import index
        def c(seg, grade="B", op=True, **arms):
            return dict(segment=seg, cut_grade=grade, open=op, arms=arms)
        t = index.thin(dict(one=[c("a")], two=[c("a"), c("s", op=False), c("b", "C")], three=[c("a"), c("b", "A"), c("d")], none=[c("s", op=False)],
                            hid=[c("a", wrist_l=.8), c("b", wrist_r=.6), c("e", wrist_r=1.0)], half=[c("a", wrist_l=.8), c("b", wrist_r=.2), c("e")]))
        self.assertEqual(t["few"], ["one (`a`)", "two (`a`, `b`)"])
        self.assertEqual(t["best"], ["three (`b`)"])
        self.assertEqual(t["arms"], ["hid"])
        self.assertEqual(t["none"], ["none"])
        self.assertEqual(t["poor"], [])

    def test_only_poor_ones(self):
        import index
        t = index.thin(dict(m=[dict(segment="a", cut_grade="C", open=True, arms={})]))
        self.assertEqual(t["poor"], ["m"])


class TestFiles(unittest.TestCase):
    """What has been written to research/track."""
    def setUp(self):
        import segio
        self.out = segio.OUT

    def test_segments(self):
        import glob
        names = [p for p in glob.glob(os.path.join(self.out, "*.json")) if os.path.basename(p) not in ("poses.json", "measures_real.json", "moves.json", "burst_clock.json", "open_sources.json", "lens.json")]      # records, not segments
        self.assertGreater(len(names), 25)
        for p in names:
            r = json.load(open(p))
            for k in ("fps", "frames", "events", "source", "mirrored", "grade"):
                self.assertIn(k, r, p)
            t = [f["t"] for f in r["frames"]]
            self.assertTrue(np.allclose(np.diff(t), 1 / r["fps"], atol=2e-3), p)
            for e, v in r["events"].items():
                self.assertTrue(-0.4 < v["t"] < t[-1] + 0.4, (p, e))
            J = r["frames"][0]["joints"]
            for j in ("pelvis", "chest", "neck", "head", "shoulder_l", "elbow_r", "wrist_l", "hip_r", "knee_l", "ankle_r", "heel_l", "toe_r"):
                self.assertIn(j, J, p)

    def test_frames_carry_angles_and_confidence(self):
        """Each frame lists a confidence per joint (0 to 1) and the angles, and the angles agree with the joints beside them."""
        import glob
        for p in glob.glob(os.path.join(self.out, "*.json")):
            r = json.load(open(p))
            if "frames" not in r:
                continue
            for f in r["frames"][::7]:
                self.assertEqual(sorted(f["joint_conf"]), sorted(f["joints"]), p)
                self.assertTrue(all(0 <= v <= 1 for v in f["joint_conf"].values()), p)
                J = {k: np.array(v) for k, v in f["joints"].items()}
                for side in "lr":
                    u, v = J["hip_" + side] - J["knee_" + side], J["ankle_" + side] - J["knee_" + side]
                    want = np.degrees(np.arccos(u @ v / np.linalg.norm(u) / np.linalg.norm(v)))
                    self.assertAlmostEqual(f["angles"]["knee_" + side], want, delta=0.5, msg=p)
                self.assertIn("trunk_fwd", f["angles"])
                b = f["board"]
                if b is not None:                                  # hip height is straight up, or (on a wall) along the deck's normal: nothing else
                    ax = np.subtract(b["nose"], b["tail"])
                    ax /= np.linalg.norm(ax)
                    n0 = np.array([0, 1.0, 0]) - ax[1] * ax
                    n0 /= np.linalg.norm(n0)
                    q = np.radians(b["roll"])
                    nr = np.cos(q) * n0 + np.sin(q) * np.cross(ax, n0)
                    d = [abs(f["angles"]["hip_height"] - J["pelvis"] @ u / 0.946) for u in (np.array([0, 1.0, 0]), nr)]
                    self.assertLess(min(d), 0.005, (p, f["n"]))

    def test_bones_are_constant(self):
        import glob
        import skeleton as sk
        for p in glob.glob(os.path.join(self.out, "*.json")):
            r = json.load(open(p))
            if "frames" not in r:
                continue
            for a, b, want in (("hip_l", "knee_l", sk.THIGH), ("knee_r", "ankle_r", sk.SHANK), ("shoulder_l", "elbow_l", sk.UARM), ("elbow_r", "wrist_r", sk.FARM)):
                d = [np.linalg.norm(np.subtract(f["joints"][a], f["joints"][b])) for f in r["frames"]]
                self.assertLess(np.abs(np.array(d) - want).max(), 0.004, (p, a, b))

    def test_poses(self):
        import skeleton as sk
        p = json.load(open(os.path.join(self.out, "poses.json")))
        P = p["poses"]
        self.assertGreaterEqual(len(P), 60)
        for need in ("ride_relaxed", "push_plant", "push_extend", "push_recover", "crouch_low", "pop_extend", "ollie_mid45", "ollie_level_apex", "land_touch", "land_low", "rollaway",
                     "flick_peak", "flip_float", "catch_high", "fifty_fifty", "boardslide", "manual", "carve_heelside", "pump_low", "air_grab", "drop_in", "bail_reach", "get_up_push"):
            self.assertIn(need, P)
        seen = {}
        for n, q in P.items():
            self.assertIn(q["grade"], "ABC")
            self.assertTrue(q["source"]["file"] and q["source"]["frame"])
            d = np.linalg.norm(np.subtract(q["joints"]["hip_l"], q["joints"]["knee_l"]))
            self.assertLess(abs(d - sk.THIGH), 0.004, n)
            # the pose is exactly one frame of a published segment, and never better graded than it
            seg = q["source"]["segment"]
            r = seen.setdefault(seg, json.load(open(os.path.join(self.out, seg + ".json"))))
            f = [f for f in r["frames"] if f["n"] == q["source"]["frame"]]
            self.assertEqual(len(f), 1, n)
            self.assertEqual(f[0]["joints"], q["joints"], n)
            self.assertGreaterEqual(q["grade"], r["grade"], n)              # "A" < "B" < "C"
            self.assertEqual(q["mirrored"], r["mirrored"], n)
            if q["board"] is not None and all(q["foot_contact"].values()) and not q.get("feet_side_by_side"):
                a = np.subtract(q["board"]["nose"], q["board"]["tail"])
                a /= np.linalg.norm(a)
                fr, bk = [(np.array(q["joints"]["heel_" + s]) + q["joints"]["toe_" + s]) / 2 for s in "lr"]
                self.assertGreater((fr - bk) @ a, 0.08, n)                   # the left foot leads
        self.assertEqual(len({(q["source"]["segment"], q["source"]["frame"]) for q in P.values()}), len(P))      # no pose twice


    def test_moves(self):
        """moves.json cuts the segments up by move: every cut lies inside its segment and its events inside the cut."""
        m = json.load(open(os.path.join(self.out, "moves.json")))["moves"]
        for need in ("push", "carve", "crouch", "ollie", "landing", "kickflip", "fifty_fifty", "boardslide", "manual", "drop_in", "grab", "bail", "get_up"):
            self.assertTrue(m.get(need), need)
        for mv, cuts in m.items():
            for c in cuts:
                r = json.load(open(os.path.join(self.out, c["segment"] + ".json")))
                t = [f["t"] for f in r["frames"]]
                self.assertTrue(t[0] - 1e-6 <= c["t0"] < c["t1"] <= t[-1] + 1e-6, (mv, c["segment"]))
                self.assertEqual(c["grade"], r["grade"])
                self.assertIs(c["open"], r["source"]["open_licence"], (mv, c["segment"]))             # so that study-only cuts can be filtered out
                self.assertIn("arms", c)                                                              # where a hand is a guess inside the cut
                self.assertIn(c["cut_grade"], "ABC")                                                  # of the cut alone, when it is better or worse than its segment
                if c["open"]:
                    self.assertTrue(c["credit"]["author"] and c["credit"]["licence"] and c["credit"]["page"], (mv, c["segment"]))
                else:
                    self.assertIsNone(c["credit"], (mv, c["segment"]))
                self.assertEqual(len([x for x in t if c["t0"] - 1e-6 <= x <= c["t1"] + 1e-6]), c["frames"], (mv, c["segment"]))
                for e, te in c["events"].items():
                    self.assertTrue(-0.03 <= te <= c["t1"] - c["t0"] + 0.03, (mv, c["segment"], e))
                    self.assertAlmostEqual(te + c["t0"], r["events"][e]["t"], delta=2e-3, msg=(mv, c["segment"], e))

    def test_index(self):
        """INDEX.md names every file that is here, and everything that was thrown out."""
        import glob
        from annot import ANN
        s = open(os.path.join(self.out, "INDEX.md")).read()
        for p in glob.glob(os.path.join(self.out, "*.json")):
            self.assertIn(os.path.basename(p)[:-5], s)
        for n, a in ANN.items():
            if a.get("grade") == "reject":
                self.assertIn(n, s)
        for w in ("mirrored", "Hz", "missing", "joint_conf", "get_models.sh", "work/track/check"):
            self.assertIn(w, s)


if __name__ == "__main__":
    unittest.main()
