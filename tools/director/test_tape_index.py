#!/usr/bin/env python3
"""Tests of tape_index.py (nothing is started): python3 tools/director/test_tape_index.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tape_index as t


def sec(zone="Forecourt", light="sun", doing="rolls", v=6.0, high=0.0):
    return {"zone": zone, "pos": [0, 0, 0], "light": light, "light_part": 1.0, "into_sun": 0.0, "v": v, "v_most": v + 1, "high": high, "doing": doing}


def trick(t0, t1, name, what="", on="", is_=(), kind="air"):
    return {"t0": t0, "t1": t1, "name": name, "full": 100, "what": what, "on": on, "is": list(is_), "kind": kind, "line": 1}


def row(name="one", n=40, tricks=(), secs=None, airs=(), grinds=(), fell=()):
    return {"tape": name, "file": "/x/%s.json" % name, "seconds": 120.0, "said": 1, "total": 1, "falls": len(fell), "fell": list(fell), "ticks": n * 120, "sec": secs or [sec() for _ in range(n)], "tricks": list(tricks),
            "airs": list(airs), "grinds": list(grinds), "keys": False}


R = row(tricks=[trick(3.0, 3.6, "Kickflip", "Upper Eight", "stairs", ("flip", "stairs")), trick(8.0, 9.5, "Backside Smith Grind", "Gauge Rail", "rail", ("grind", "rail"), "grind"),
                trick(20.0, 21.4, "Backside 540 Indy", "Basin East Wall", "quarter", ("grab", "spin", "quarter"))],
        airs=[[21.4, 1.4, 3.0, 0.0, 2, 1.0, True, 2.0, 0.5]], grinds=[[9.5, 1.5, 7.0, "smith", 0.0, 9.0, 1.5]])


class Text(unittest.TestCase):
    def test_every_second_has_its_line(self):
        L = t.lines(R)
        self.assertEqual(len([q for q in L if q[:4].strip().isdigit()]), 40)
        three = next(q for q in L if q.startswith("   3 "))
        self.assertIn("Forecourt", three)
        self.assertIn("sun", three)
        self.assertIn("Kickflip", three)
        self.assertIn("Upper Eight", three)
        self.assertIn("stairs", three)

    def test_a_trick_that_goes_on_is_told(self):
        self.assertIn("Smith Grind (goes on)", next(q for q in t.lines(R) if q.startswith("   9 ")))


class Kinds(unittest.TestCase):
    def test_what_the_big_ones_are(self):
        k = t.kinds(R, R["tricks"][2])
        self.assertTrue({"big", "wall_air", "grab", "spin", "quarter"} <= k)
        self.assertFalse("big" in t.kinds(R, R["tricks"][0]))

    def test_a_drop_and_a_long_one(self):
        r = row(tricks=[trick(1.0, 2.1, "Ollie", "Off the Sill", "gap", ("ollie", "gap"))], airs=[[2.1, 1.1, 0.5, 2.4, 2, 1.0, False, 7.0, 0.0]])
        self.assertTrue({"big", "drop", "far"} <= t.kinds(r, r["tricks"][0]))


class Find(unittest.TestCase):
    def ask(self, rows, *words):
        return t.find(rows, t.asked(list(words)))

    def test_a_grind_on_a_rail_after_a_flip_down_stairs(self):
        got = self.ask([R], "--has", "grind+rail", "--has", "flip+stairs")
        self.assertTrue(got)
        for w in got:
            self.assertLessEqual(w["start"], 3.0)
            self.assertGreaterEqual(w["start"] + 10.0, 9.5)

    def test_both_kinds_have_to_be_of_one_trick(self):
        self.assertEqual(self.ask([R], "--has", "flip+rail"), [])

    def test_what_is_not_wanted(self):
        self.assertEqual(self.ask([R], "--has", "flip", "--not", "grind+rail"), [])
        got = self.ask([R], "--has", "flip", "--not", "grind+rail", "--secs", "5")
        self.assertTrue(got)
        for w in got:
            # (nor the beginning of one)
            self.assertLessEqual(w["start"] + 5.0, 8.1)

    def test_light_and_place(self):
        dark = row("dark", tricks=R["tricks"], secs=[sec("Turbine hall", "roof") for _ in range(40)], airs=R["airs"], grinds=R["grinds"])
        self.assertEqual({w["tape"] for w in self.ask([R, dark], "--has", "grind", "--light", "roof")}, {"dark"})
        self.assertEqual({w["tape"] for w in self.ask([R, dark], "--has", "grind", "--zone", "Forecourt")}, {"one"})

    def test_how_many_tricks(self):
        self.assertTrue(all(w["tricks"] == 2 for w in self.ask([R], "--tricks", "2:2")))
        self.assertEqual(self.ask([R], "--tricks", "4:9"), [])

    def test_a_fall_is_only_there_when_it_is_asked_for(self):
        f = row("fell", tricks=R["tricks"], fell=[[5.0, "Hit the wall"]], airs=R["airs"], grinds=R["grinds"])
        self.assertFalse([w for w in self.ask([f], "--has", "flip+stairs") if w["start"] <= 5.0 <= w["start"] + 10.0])
        self.assertTrue(self.ask([f], "--has", "flip+stairs", "--fall", "yes"))

    def test_the_order_is_not_one_of_taste(self):
        # (what fits equally well comes in an order that is drawn from its name, the same every time, whatever it pays)
        many = [row("t%02d" % i, tricks=[trick(5.0, 5.5, "Kickflip", "", "", ("flip",))]) for i in range(8)]
        one = [(w["tape"], w["start"]) for w in self.ask(many, "--has", "flip")]
        for i, r in enumerate(many):
            r["tricks"][0]["full"] = 10 + 90 * i
        self.assertEqual(one, [(w["tape"], w["start"]) for w in self.ask(many, "--has", "flip")])
        self.assertNotEqual([q[0] for q in one], sorted(q[0] for q in one))

    def test_no_two_that_overlap(self):
        got = self.ask([R], "--has", "flip")
        for i, a in enumerate(got):
            for b in got[:i]:
                self.assertFalse(a["tape"] == b["tape"] and abs(a["start"] - b["start"]) < 10.0)

    def test_what_is_used_is_not_given_again(self):
        got = self.ask([R], "--has", "flip")
        self.assertEqual(self.ask([R], "--has", "flip", "--used", "one:%.1f" % got[0]["start"]), [])

    def test_a_trick_that_is_cut_by_the_edge_costs(self):
        got = self.ask([R], "--has", "grind+rail")
        for w in got:
            self.assertEqual(w["cut"], 0)


class Chosen(unittest.TestCase):
    """What a picker has taken of theirs and what somebody else has matched of ours, as the files pairs_films.py draws from."""
    PICKS = {"pairs": [{"id": "p01", "what": "a rail in a line", "theirs": {"film": "refs/clips/games/x.mp4", "start": 30.0, "crop": [0, 0, 1280, 720]}, "hide": ["grind balance arc"]},
                       {"id": "p02", "what": "a big air", "theirs": {"film": "refs/clips/games/y.mp4", "start": 3.0}}]}

    def test_the_spec_and_the_moments(self):
        spec, moments = t.chosen([R], self.PICKS, {"p01": "one:2.5", "p02": "one:18"})
        self.assertEqual([m["tape"] for m in moments], ["/x/one.json", "/x/one.json"])
        self.assertEqual([m["start"] for m in moments], [2.5, 18.0])
        self.assertEqual(spec["pairs"][0]["hide"], ["grind balance arc"])
        self.assertEqual(t.chosen([R], {"pairs": [dict(self.PICKS["pairs"][0], via=[640, 360])]}, {"p01": "one:2.5"})[0]["pairs"][0]["via"], [640, 360])
        self.assertEqual(spec["pairs"][0]["theirs"], self.PICKS["pairs"][0]["theirs"])
        # (a film begins a tenth of a second before its tape)
        self.assertEqual(spec["pairs"][0]["ours"]["start"], 2.6)
        self.assertIn("Kickflip", " ".join(moments[0]["second_by_second"]))

    def test_one_that_is_missing_or_twice_is_refused(self):
        with self.assertRaises(SystemExit):
            t.chosen([R], self.PICKS, {"p01": "one:2.5"})
        with self.assertRaises(SystemExit):
            t.chosen([R], self.PICKS, {"p01": "one:2.5", "p02": "one:8.0"})
        with self.assertRaises(SystemExit):
            t.chosen([R], self.PICKS, {"p01": "one:2.5", "p02": "nothing:8.0"})

    def test_a_tape_that_is_too_short_for_it_is_refused(self):
        with self.assertRaises(SystemExit):
            t.chosen([R], self.PICKS, {"p01": "one:2.5", "p02": "one:34.0"})


class SameHere(unittest.TestCase):
    """Is what is told of a tape what was played? (On another game the score's rules may pay a little more; a fallen body may lie elsewhere, and from there it is another run.)"""

    def test_what_pays_a_little_more_is_the_same_run(self):
        self.assertTrue(t.same_here(dict(R, said=1000, total=1009, falls=0, downs=0)))
        self.assertFalse(t.same_here(dict(R, said=1000, total=700, falls=0, downs=0)))

    def test_what_does_not_say_what_it_pays_is_taken(self):
        self.assertTrue(t.same_here(dict(R, said=-1, total=700, falls=0, downs=0)))

    def test_another_number_of_falls_is_another_run(self):
        self.assertFalse(t.same_here(dict(R, said=1000, total=1000, falls=3, downs=1)))
        # (the last one he may not have got up from)
        self.assertTrue(t.same_here(dict(R, said=1000, total=1000, falls=2, downs=1)))
        # (a row from before, that does not say how often he got up)
        self.assertTrue(t.same_here(dict(R, said=1000, total=1000, falls=2)))

    def old(self, n=40, off_from=99):
        r = row(n=n)
        for k, q in enumerate(r["sec"]):
            q["pos"] = [k * 5.0 + (1.0 if k >= off_from else 0.0), 0.0, 0.0]
        return r

    def test_beside_the_list_of_another_game_the_way_decides(self):
        new = [dict(self.old(), said=1000, total=2000, falls=0, downs=0)]
        t.mark(new, [self.old()])
        self.assertIsNone(new[0]["same_to"])
        self.assertTrue(t.same_here(new[0]))

    def test_up_to_where_it_parts_it_is_what_was_played(self):
        new = [dict(self.old(off_from=25), said=1000, total=10, falls=2, downs=0, tricks=R["tricks"], airs=R["airs"], grinds=R["grinds"])]
        t.mark(new, [self.old()])
        self.assertEqual(new[0]["same_to"], 24)
        self.assertTrue(t.same_here(new[0]))
        got = t.find(new, t.asked(["--has", "flip+stairs"]))
        self.assertTrue(got)
        self.assertTrue(all(w["start"] + w["secs"] <= 24.0 for w in got))
        self.assertEqual(t.find(new, t.asked(["--has", "spin+quarter", "--secs", "10"])), [w for w in t.find(new, t.asked(["--has", "spin+quarter"])) if w["start"] + 10.0 <= 24.0])
        self.assertIn("up to second 24", "\n".join(t.lines(new[0])))

    def test_one_that_parts_before_ten_seconds_is_another_run(self):
        new = [dict(self.old(off_from=5), said=-1, total=10, falls=2, downs=0)]
        t.mark(new, [self.old()])
        self.assertFalse(t.same_here(new[0]))

    def test_what_is_not_in_the_old_list_is_judged_by_what_it_pays(self):
        new = [dict(self.old(), tape="two", file="/y/two.json", said=1000, total=10, falls=0, downs=0)]
        t.mark(new, [self.old()])
        self.assertNotIn("same_to", new[0])
        self.assertFalse(t.same_here(new[0]))

    def test_such_a_tape_is_not_found_in_and_its_page_says_so(self):
        o = dict(R, said=1000, total=700, falls=0, downs=0)
        self.assertEqual(t.find([o], t.asked(["--has", "flip+stairs"])), [])
        self.assertIn("ANOTHER RUN", "\n".join(t.lines(o)))
        p = dict(R, said=1000, total=1009, falls=0, downs=0)
        self.assertNotIn("ANOTHER RUN", "\n".join(t.lines(p)))
        self.assertIn("pays 1009 here", "\n".join(t.lines(p)))


class Neutral(unittest.TestCase):
    """The page of kinds: for every kind of moment the first ones in the drawn order."""

    def test_every_kind_has_its_place_also_when_there_is_none(self):
        L = t.neutral([R], 3)
        text = "\n".join(L)
        for title, _ in t.KINDS:
            self.assertIn(title, text)
        self.assertIn("one:", text)
        self.assertIn("none", text)

    def test_the_order_is_that_of_find(self):
        title, argv = next(k for k in t.KINDS if k[0].startswith("a grind on a rail"))
        got = t.find([R], t.asked(argv + ["--n", "3"]))
        self.assertIn("one:%.1f" % got[0]["start"], "\n".join(t.neutral([R], 3)))

    def test_every_kind_can_be_asked_for(self):
        for title, argv in t.KINDS:
            t.asked(argv)


class Tapes(unittest.TestCase):
    def test_no_two_have_one_name(self):
        taken = set()
        self.assertEqual(t.name_of("film", "film7_s1_0", taken), "film_film7")
        self.assertEqual(t.name_of("film", "film7_s2_0", taken), "film_film7_s2")
        self.assertEqual(t.name_of("player", "run_09", taken), "player_run_09")
        self.assertEqual(t.name_of(t.kind_of_file("person", "/x/person5/tapes/run_01.json"), "run_01", taken), "person5_run_01")
        self.assertEqual(t.kind_of_file("critic", "/x/tapes/run_01.json"), "critic")

    def test_a_found_line_as_a_tape_of_the_game(self):
        import base64
        import gzip
        raw = bytes([128, 128, 64] * 1300)
        line = {"tape": base64.b64encode(gzip.compress(raw)).decode(), "ticks": 1300, "secs": 8.0, "value": 5000, "key": "32>33>43", "start": {"pos": [1, 2, 3], "dir": [1.0, 0.0, 0.0], "speed": 5.5, "name": "run-up of x", "spawn": -1.0}}
        d = t.line_as_tape(line)
        self.assertEqual(base64.b64decode(d["tape"]), raw)
        self.assertEqual(d["at"], {"pos": [1, 2, 3], "dir": [1.0, 0.0, 0.0], "speed": 5.5})
        self.assertEqual(d["seconds"], 120.0)
        # (what a file of the game says of its points is not in it: nothing is compared)
        self.assertEqual(d["total"], -1)


if __name__ == "__main__":
    unittest.main()
