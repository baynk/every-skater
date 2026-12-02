"""Tests for tools/audio/listening_round2.py: which clips are heard and how they are counted (the model is tested in test_listen.py). Run:
  .venv/bin/python -I tools/audio/tests/test_listening_round2.py"""
import sys, unittest
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import listening_round2 as lr


class Clips(unittest.TestCase):
    def test_places_are_fixed(self):
        self.assertEqual(lr.starts(45.0, 10.0), [2.0, 24.0])
        self.assertEqual(lr.starts(30.0, 10.0), [2.0])
        self.assertEqual(lr.starts(11.0, 10.0), [])
        self.assertEqual(lr.starts(60.0, 10.0, [(36.6, "p01"), (55.0, "p02")]), [36.6])

    def test_names_do_not_tell_and_nothing_is_lost(self):
        clips = [{"name": "run %d" % i, "side": "ours" if i % 2 else "game"} for i in range(40)]
        b = lr.blind(clips)
        self.assertEqual(sorted(c["name"] for _, c in b), sorted(c["name"] for c in clips))
        self.assertEqual(len({h for h, _ in b}), 40)
        self.assertFalse(any("ours" in h or "run" in h for h, _ in b))
        self.assertNotEqual([c["name"] for _, c in b], [c["name"] for c in clips])
        self.assertEqual(b, lr.blind(clips))

    def test_moves_in_a_few_words(self):
        ev = [{"e": "pop", "frame": 120}, {"e": "flip", "frame": 121}, {"e": "land", "frame": 150}, {"e": "pop", "frame": 2000}]
        self.assertEqual(lr.told(ev, 1.0, 10.0), "1 pop, 1 flip, 1 land")
        self.assertEqual(lr.told(ev, 12.0, 10.0), "rolling")


class Kinds(unittest.TestCase):
    def test_grinds_by_what_they_are_on(self):
        ev = [{"e": "lock", "frame": 120, "surf": "steel", "kind": "rail", "type": "5050"}, {"e": "grind_end", "frame": 240},
              {"e": "lock", "frame": 400, "surf": "granite", "kind": "ledge", "type": "board"}, {"e": "grind_end", "frame": 520},
              {"e": "lock", "frame": 600, "surf": "concrete", "kind": "coping", "type": "5050"}, {"e": "grind_end", "frame": 700},
              {"e": "lock", "frame": 800, "surf": "steel", "kind": "coping", "type": "5050", "stall": True}]
        got = lr.kinds_of(ev, 20.0)
        self.assertEqual([k for k, _ in got], ["lock on metal", "grind, metal", "lock on stone", "slide, stone", "lock on metal", "grind, coping"])
        self.assertAlmostEqual(got[1][1], 2.75)

    def test_rolling_is_a_second_with_nothing_in_it(self):
        ev = [{"e": "land", "frame": 120, "surf": "brick"}, {"e": "push", "frame": 260}, {"e": "land", "frame": 300, "surf": "brick"}, {"e": "pop", "frame": 330}]
        self.assertEqual([k for k, _ in lr.kinds_of(ev, 20.0) if k.startswith("rolling")], ["rolling: brick"])


class Stats(unittest.TestCase):
    def test_middle_lowest_and_how_many(self):
        self.assertEqual(lr.stats([0.2, 0.9, 0.8]), {"n": 3, "median": 0.8, "lowest": 0.2, "under_half": 1, "over_08": 2})
        self.assertEqual(lr.stats([]), {"n": 0})


class Report(unittest.TestCase):
    def test_a_side_without_one_of_the_answers(self):
        import types
        rows = [{"id": "a", "side": "ours", "name": "run_12", "t": 2.0, "what": "1 pop", "lufs": -28.0, "p": [0.9, 0.0, 0.0, 0.1], "held": [0.8, 0.1, 0.0, 0.1]},
                {"id": "b", "side": "game", "name": "x @0 s", "t": None, "what": "", "lufs": None, "p": [0.1, 0.0, 0.0, 0.9], "held": [0.3, 0.6, 0.1]}]
        one = {"id": "c", "name": "run_12", "t": 2.0, "what": "", "lufs": None, "p": [0.9, 0.0, 0.0, 0.1], "held": [0.8, 0.1, 0.0, 0.1]}
        rows += [{**one, "side": "pop"}, {**one, "side": "pop / no music", "p": [0.7, 0.1, 0.1, 0.1]}]
        t = lr.report(rows, types.SimpleNamespace(before="", levels=""), ["fs:x"])
        self.assertIn("| pop | 1 | 0.90 | 100% | 0.70 | 100% | 0.80 |", t)
        self.assertIn("| game | x @0 s | 0.10 | 0.90 | 0.30 | - |", t)
        self.assertIn("| run_12 | 2 s | 1 pop | -28.0 | 0.90 | 0.80 |", t)


class Again(unittest.TestCase):
    def test_several_changes_one_after_the_other(self):
        import json, tempfile, types
        q = lambda side, name, t, p: {"id": "x", "side": side, "name": name, "t": t, "what": "", "lufs": -28.0, "p": [p, 0.0, 0.0, 1 - p], "held": [p, 0.0, 0.0, 1 - p]}
        rows = [q("ours", "run_12", 2.0, 0.6), q("ours, no music", "run_12", 2.0, 0.5)]
        with tempfile.TemporaryDirectory() as d:
            for n, v in (("a", 0.8), ("b", 0.9)):
                (Path(d) / (n + ".json")).write_text(json.dumps({"rows": [q("ours", "run_12", 2.0, v), q("ours, no music", "run_12", 2.0, v)]}))
            t = lr.report(rows, types.SimpleNamespace(before="", levels="", later=[str(Path(d) / "a.json"), str(Path(d) / "b.json")], later_what=["first change", "second change"]), [])
        self.assertLess(t.index("## Heard once more: first change"), t.index("## Heard once more: second change"))
        self.assertIn("as the sound is now, music on: 1 clips, middle 0.80", t)


class Paired(unittest.TestCase):
    def test_the_same_moments_before_and_now(self):
        q = lambda k, n, t, v, p: {"k": k, "n": n, "t": t, "v": v, "p": [p, 0.0, 0.0, 1 - p]}
        out = lr.paired([q("pop", "a", 1.0, "before", 0.4), q("pop", "a", 1.0, "now", 0.6), q("pop", "b", 2.0, "before", 0.8), q("pop", "b", 2.0, "now", 0.8)])
        self.assertTrue(any(l.startswith("| pop | 2 | 0.60 | 0.70 | +0.10 | +0.10 |") for l in out), out)


class Live(unittest.TestCase):
    def test_where_a_second_of_the_run_lies_in_a_live_recording(self):
        rng = np.random.default_rng(2)
        t = np.cumsum(rng.uniform(0.4, 2.5, 30))
        x = 0.003 * rng.standard_normal(int((t[-1] * 0.94 + 6) * lr.SR))
        for q in t * 0.94 + 2.6 + rng.uniform(-0.02, 0.02, len(t)):
            i = int(q * lr.SR)
            x[i:i + 2400] += 0.4 * rng.standard_normal(2400) * np.exp(-np.linspace(0, 6, 2400))
        share, a, b = lr.fitted(list(t), lr.hits(x))
        self.assertGreater(share, 0.6)
        self.assertAlmostEqual(a, 0.94, delta=0.006)
        self.assertAlmostEqual(b, 2.6, delta=0.15)

    def test_a_film_lies_where_it_is(self):
        self.assertEqual(lr.place_of(None, "x", [], False), (1.0, 0.0))

    def test_kinds_heard_again_stand_beside_the_first_answers(self):
        q = lambda side, p: {"id": "x", "side": side, "name": "run_12", "t": 1.0, "what": "", "lufs": None, "p": [p, 0.0, 0.0, 1 - p], "held": [p, 0.0, 0.0, 1 - p]}
        out = lr.later([q("rolling: smooth", 0.1), q("rolling: smooth / no music", 0.2)], [q("rolling: smooth", 0.7), q("rolling: smooth / no music", 0.9)], "x")
        row = next(l for l in out if l.startswith("| rolling: smooth"))
        self.assertIn("0.10 | 0.70 | 0.20 | 0.90", row)


class Later(unittest.TestCase):
    def test_some_runs_heard_again_stand_beside_the_first_answers(self):
        import types
        q = lambda side, name, t, p: {"id": "x", "side": side, "name": name, "t": t, "what": "", "lufs": -28.0, "p": [p, 0.0, 0.0, 1 - p], "held": [p, 0.0, 0.0, 1 - p]}
        rows = [q("ours", "run_12", 2.0, 0.6), q("ours, no music", "run_12", 2.0, 0.5), q("ours", "run_24", 2.0, 0.7), q("ours, no music", "run_24", 2.0, 0.9)]
        again = [q("ours", "run_12", 2.0, 0.8), q("ours, no music", "run_12", 2.0, 0.9)]
        out = lr.later(rows, again, "without the cruiser board")
        self.assertTrue(any("without the cruiser board" in l for l in out))
        row = next(l for l in out if l.startswith("| run_12"))
        self.assertIn("0.60 | 0.80 | 0.50 | 0.90", row)
        self.assertFalse(any(l.startswith("| run_24") for l in out))
        self.assertTrue(any(l.startswith("| middle") for l in out))
        self.assertTrue(any(l.startswith("| lowest") for l in out))

    def test_a_window_that_was_not_heard_at_first_is_not_hidden(self):
        q = lambda side, name, t, p: {"id": "x", "side": side, "name": name, "t": t, "what": "", "lufs": -28.0, "p": [p, 0.0, 0.0, 1 - p], "held": [p, 0.0, 0.0, 1 - p]}
        out = lr.later([q("ours", "run_12", 2.0, 0.6), q("ours, no music", "run_12", 2.0, 0.5)],
                       [q("ours", "run_12", 2.0, 0.8), q("ours, no music", "run_12", 2.0, 0.9), q("ours", "p05", 2.0, 0.4), q("ours, no music", "p05", 2.0, 0.3)], "x")
        self.assertIn("| p05 | 2 s | - | 0.40 | - | 0.30 |", out)
        self.assertIn("| middle of the 1 heard both times | | 0.60 | 0.80 | 0.50 | 0.90 |", out)
        self.assertIn("| all 2: middle, lowest, under 0.5 | | | 0.60, 0.40, 1 | | 0.60, 0.30, 1 |", out)


class Levels(unittest.TestCase):
    def test_real_before_and_now_stand_side_by_side(self):
        q = lambda m, n=9: {"n": n, "median": m, "p10": m - 2, "p90": m + 2}
        real = {"pop_over": q(18.8, 21), "land_top": q(30.5)}
        out = lr.levels(real, {"heard": {"pop_over": q(9.0)}, "loud": {"heard": {"lufs": -25.6, "peak_dbfs": -3.6}, "skate": {"lufs": -29.4, "peak_dbfs": -2.8}}},
                        {"heard": {"pop_over": q(17.1, 96), "land_top": q(23.4), "lock_over": {"n": 0}}, "loud": {"heard": {"lufs": -28.1, "peak_dbfs": -1.3}, "skate": {"lufs": -26.7, "peak_dbfs": 0.0}}})
        row = next(l for l in out if l.startswith("| a pop over the wheels"))
        self.assertIn("18.8 (16.8 to 20.8, 21)", row)
        self.assertIn("9.0 (7.0 to 11.0, 9)", row)
        self.assertIn("17.1 (15.1 to 19.1, 96)", row)
        top = next(l for l in out if "landing" in l and "4 to 11 kHz" in l)
        self.assertEqual(top.count("|"), 5)
        self.assertIn("| - |", top)
        self.assertFalse(any("a lock" in l for l in out))
        self.assertTrue(any("-28.1" in l and "-25.6" in l for l in out))

    def test_the_colour_of_the_wheels(self):
        q = lambda m, n=9: {"n": n, "median": m, "p10": m - 2, "p90": m + 2}
        out = lr.levels({"rollis_high": q(-11.2, 21)}, {"heard": {"pop_over": q(9.0)}}, {"heard": {"rollis_high": q(-11.5, 78), "rollis_top": q(-19.6, 78)}, "loud": {}})
        row = next(l for l in out if l.startswith("| the wheels, 1.2 to 4 kHz"))
        self.assertIn("-11.2 (-13.2 to -9.2, 21) | - | -11.5 (-13.5 to -9.5, 78)", row)
        self.assertTrue(any(l.startswith("| the wheels, 4 to 11 kHz") and "-19.6" in l for l in out))

    def test_without_a_before(self):
        out = lr.levels({}, None, {"heard": {"pop_over": {"n": 3, "median": 17.0, "p10": 15.0, "p90": 19.0}}, "loud": {}})
        self.assertTrue(any("17.0" in l for l in out))


if __name__ == "__main__":
    unittest.main()
