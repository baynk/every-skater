#!/usr/bin/env python3
"""tools/prove/first_page.py: one table that a stranger can read, out of the rows.   python3 tools/prove/test_first_page.py"""
import json
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import first_page  # noqa: E402


def surf(chunk, **more):
    r = {"chunk": chunk, "chunks": 20, "all_patches": 100, "all_borders": 10, "all_seams": 30, "all_sides": 4, "all_triangles": 1234, "all_objects": 7, "angles": [0.0, 45.0, -45.0, 70.0, -70.0], "speeds": [3.0, 8.0, 14.0],
         "patches": 5, "reached": 4, "borders": 1, "borders_buried": 0, "borders_untried": 0, "outside_runs": 2, "seams": 2, "seams_ridden": 2, "sides": 1, "sides_ridden": 1, "ticks": 1200, "secs": 10.0, "same_fps": [3, 0],
         "runs": {"air neutral any": 60, "air mash 30": 20, "air mash 120": 25, "roll on neutral any": 30}, "failed": {}, "faults": {}, "by": {}, "skips": {}, "falls": {}, "outside_faults": {}, "errors": 0,
         "missed": [{"i": 1, "object": "hall/Wall", "p": "(1, 2, 3)", "n": "(0, 1, 0)", "area": 1.0, "tried": 0, "reasons": {"buried: the open side is inside something": 1}}]}
    r.update(more)
    return r


def edge(i, name, verdict="good", rate=1.0, **more):
    r = {"id": i, "zone": "hall", "name": name, "kind": "rail", "surf": "steel", "group": 1, "length": 5.0, "points": 3, "closed": False, "verdict": verdict, "rate": rate, "secs": 2.0, "all_edges": 3,
         "angles": [0.0, 5.0, 15.0, 30.0, 45.0], "speeds": [4.0, 6.5, 9.0], "tries": {"all": [100, int(100 * rate), 0], "fps 30": [40, int(40 * rate), 0], "fps 120": [60, int(60 * rate), 0]}, "full": {"n": 2, "good": 2, "why": {"end": 2}},
         "lock_stats": {"n": 80, "bars": 60, "bar_high": 2, "bar_high_max": 0.1134}, "fails": {}, "faults": {}, "ends": {"held": 60, "end": 40}, "errors": 0}
    r.update(more)
    return r


class T(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name
        self.put("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", [surf(0), surf(10)])
        self.put("edges_aaaaaaaaaa_bbbbbbbb_v2222_0of1.jsonl", [edge(0, "Rail"), edge(1, "Ledge"), edge(2, "Pool", "sometimes", 0.85, fails={"fell: Came down crooked": {"n": 12, "examples": []}, "landed on hall/Pool": {"n": 3, "examples": []}})])
        with open(self.d + "/what.txt", "w") as f:
            f.write("commit 1234567 (sim and score as committed, level as committed) frozen 2026-11-28 18:00\n")

    def tearDown(self):
        self.t.cleanup()

    def put(self, name, rows):
        with open(os.path.join(self.d, name), "w") as f:
            for r in rows:
                f.write(json.dumps(r) + "\n")

    def page(self, *more):
        p = subprocess.run([sys.executable, os.path.join(HERE, "first_page.py"), "--work", self.d, "--out", self.d, "--command", "zsh tools/prove/full.sh D"] + list(more), capture_output=True, text=True, timeout=60)
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        with open(os.path.join(self.d, "first_page.md")) as f:
            return f.read()

    def row(self, text, head):
        got = [l for l in text.split("\n") if l.startswith("| " + head)]
        self.assertEqual(len(got), 1, "%s: %s" % (head, text))
        return got[0]

    def test_what_is_read_and_driven_at(self):
        t = self.page()
        self.assertIn("1,234 triangles", self.row(t, "Read from the level"))
        self.assertIn("100 places", self.row(t, "Read from the level"))
        self.assertIn("3 edges", self.row(t, "Read from the level"))
        self.assertIn("10 of 100 places (10 %", self.row(t, "Driven at"))
        self.assertIn("3 of 3", self.row(t, "Driven at"))
        self.assertIn("buried: the open side is inside something 2", self.row(t, "Driven at"))
        r = self.row(t, "From how many angles and speeds")
        self.assertIn("5 angles (0, 45, -45, 70, -70 degrees)", r)
        self.assertIn("3 speeds (3, 8, 14 m/s)", r)
        self.assertIn("5 angles (0, 5, 15, 30, 45 degrees)", r)
        self.assertIn("3 speeds (4, 6.5, 9 m/s)", r)

    def test_frames_a_second(self):
        t = self.page()
        self.assertIn("| 40 ", self.row(t, "Runs at 30 frames a second"))
        self.assertIn("120 flights, 114 locked", self.row(t, "Runs at 30 frames a second"))
        self.assertIn("| 50 ", self.row(t, "Runs at 120 frames a second"))
        self.assertIn("180 flights, 171 locked", self.row(t, "Runs at 120 frames a second"))
        self.assertIn("180", self.row(t, "Runs with the hands still"))
        self.assertIn("6 of them again at 30 frames a second, 0 came out another way", self.row(t, "Runs with the hands still"))

    def test_nothing_passed_through(self):
        t = self.page()
        self.assertIn("**0** of 270 runs", self.row(t, "Passed through"))
        self.assertIn("**0**", self.row(t, "Edges that should grind and did not"))
        # an edge that grinds less than it should is named with its reason
        self.assertIn("hall/Pool 85 % of 100 (came down crooked, and fell 12, landed on hall/Pool 3)", t)

    def test_what_is_in_the_trees_crowns_is_a_line_of_its_own(self):
        """main, Nov 28: leaves and twigs give way, boughs and trunks hold; the two are never mixed with walls and floors."""
        import test_crowns
        lv = os.path.join(self.d, "lv")
        os.makedirs(lv)
        t = test_crowns.tube((0, 0), 0.07, 0, 10) + test_crowns.tube((5, 0), 0.01, 0, 10)
        import struct
        with open(lv + "/col.bin", "wb") as f:
            for tri in t:
                for p in tri:
                    f.write(struct.pack("<3f", *p))
        with open(lv + "/col.json", "w") as f:
            json.dump({"objects": [{"name": "Tree", "zone": "plaza", "surf": "wood", "group": 0, "ranges": [[0, 48]], "id": 1}]}, f)
        ex = lambda at: {"fault": {"check": "through board", "at": at, "n": "(1.0, 0.0, 0.0)", "pos": at}, "run": {"pos": [0, 0, 0], "vel": [0, 0, 5]}}
        self.put("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", [surf(0, failed={"through board": {"air mash 30": 3}},
                 faults={"through board|plaza/Tree|AIR>AIR": {"check": "through board", "object": "plaza/Tree", "state": "AIR>AIR", "kinds": {}, "n": 2, "examples": [ex("(0.07, 8.0, 0.0)")]},
                         "through board|plaza/Tree|AIR>RIDE": {"check": "through board", "object": "plaza/Tree", "state": "AIR>RIDE", "kinds": {}, "n": 1, "examples": [ex("(5.01, 8.0, 0.0)")]}})])
        r = self.row(self.page("--trees", lv), "In the trees' crowns")
        self.assertIn("foliage, accepted: 1 of 3", r)
        self.assertIn("through board 2", r)
        self.assertIn("thinnest 0.14 m", r)
        self.assertIn("not there", self.row(self.page("--trees", os.path.join(self.d, "nowhere")), "In the trees' crowns"))

    def test_what_was_passed_through_is_listed(self):
        self.put("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", [surf(0, failed={"through board": {"air mash 30": 2}, "through legs": {"roll on neutral any": 1}, "tree's top: through legs": {"air neutral any": 5}, "through drawn board": {"air mash 120": 3}},
                                                                faults={"through board|hall/Wall|AIR>AIR": {"check": "through board", "object": "hall/Wall", "state": "AIR>AIR", "kinds": {}, "n": 2, "examples": [{"fault": {"pos": "(1.0, 2.0, 3.0)"}, "run": {"pos": "(0, 0, 0)", "vel": "(3.0, 0.0, 4.0)", "seed": 3}}]}})])
        t = self.page()
        self.assertIn("**3** of 135 runs", self.row(t, "Passed through"))
        self.assertIn("**3** of 135 runs as drawn (through drawn board 3)", self.row(t, "Passed through"))
        self.assertIn("trees' tops 5", self.row(t, "Passed through"))
        self.assertIn("through board 2 x: hall/Wall at (1.0, 2.0, 3.0), begun at 5.0 m/s", t)

    def test_an_edge_that_never_grinds_is_the_answer(self):
        self.put("edges_aaaaaaaaaa_bbbbbbbb_v2222_0of1.jsonl", [edge(0, "Rail", "never", 0.0, fails={"flew past": {"n": 100, "examples": []}}), edge(1, "Ledge", "untried", 0.0, tries={"all": [0, 0, 0]}, skips={"no room to start": 40})])
        t = self.page()
        r = self.row(t, "Edges that should grind and did not")
        self.assertIn("**2**", r)
        self.assertIn("hall/Rail (flew past 100)", r)
        self.assertIn("hall/Ledge (nobody could be sent at it: no room to start 40)", r)

    def test_locks_from_the_ground_stand_on_the_first_page(self):
        """Main, Nov 29 (the fresh readers): 99.5 % of the flights begin placed in the air; from the ground it is 5 m of run-up, an ollie and LOCK."""
        t = self.page()
        self.assertNotIn("| From the ground", t)
        self.put("edges_aaaaaaaaaa_bbbbbbbb_v2222_0of1.jsonl", [edge(0, "Rail", ground={"n": 20, "locked": 17, "skips": {"no room": 4}, "fails": {}}), edge(1, "Ledge", ground={"n": 10, "locked": 10, "skips": {}, "fails": {}})])
        r = self.row(self.page(), "From the ground")
        self.assertIn("**27 of 30** (90.0 %)", r)
        self.assertIn("4 more had no room or no ground before it", r)

    def test_locks_from_over_ten_centimetres_are_a_line_of_their_own(self):
        r = self.row(self.page(), "Taken from higher than 0.10 m")
        self.assertIn("**6** of 180 locks on bars", r)
        self.assertIn("from between 0.10 and 0.12 m (at most 0.113 m)", r)
        self.assertIn("over ledges, kerbs and copings 0", r)
        self.put("edges_aaaaaaaaaa_bbbbbbbb_v2222_0of1.jsonl", [edge(0, "Rail", faults={"lock height over 0.10 m": {"n": 4, "examples": []}, "lock height over 0.12 m": {"n": 1, "examples": []}})])
        r = self.row(self.page(), "Taken from higher than 0.10 m")
        self.assertIn("over ledges, kerbs and copings 4", r)
        self.assertIn("over bars higher than 0.12 m 1", r)

    def test_what_only_the_program_puts_him_to_is_a_row_of_its_own(self):
        """The roof of the Gatehouse (Nov 28): nobody has the height for where A begins there. Main, Nov 29: what went through stands in its cell with all of it, and the excuse beside it and not instead of it."""
        self.put("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", [surf(0, failed={"below": {"air mash 30": 3}, "through board": {"air mash 30": 2}}, faults={
            "below|plaza/Gatehouse|AIR>AIR": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "kinds": {}, "n": 3, "examples": []},
            "through board|hall/Wall|AIR>AIR": {"check": "through board", "object": "hall/Wall", "state": "A", "kinds": {}, "n": 2, "examples": []}})])
        os.makedirs(os.path.join(self.d, "sub"))
        u = os.path.join(self.d, "sub", "unreached.json")
        json.dump({"margin": 0.5, "reach": [], "groups": [{"check": "below", "object": "plaza/Gatehouse", "n": 3, "examples": 3, "could": 0, "needs": 15.4, "most": 9.1, "unreached": True},
                                                        {"check": "through board", "object": "hall/Wall", "n": 2, "examples": 2, "could": 2, "needs": 3.0, "most": 9.1, "unreached": False}]}, open(u, "w"))
        t = self.page("--unreached", u)
        r = self.row(t, "Passed through")
        self.assertIn("**5** of 135 runs (through board 2, below 3)", r)
        self.assertIn("3 of them only where the program puts him", r)
        r = self.row(t, "Only where the program puts him")
        self.assertIn("below 3: plaza/Gatehouse", r)
        self.assertIn("15.4 m", r)
        self.assertIn("9.1 m", r)
        self.assertIn("0 of 3", r)
        self.assertIn("no surface is crossed", r)
        self.assertNotIn("hall/Wall", r)
        # (every one of them is in the list, those that nobody could have too)
        # (without the file nothing is said of that)
        self.assertIn("**5** of 135 runs", self.row(self.page(), "Passed through"))
        self.assertNotIn("only where the program puts him", self.row(self.page(), "Passed through"))

    def test_the_runs_that_went_through_are_laid_open_run_by_run(self):
        f = os.path.join(self.d, "through.md")
        with open(f, "w") as o:
            o.write("Needs: ...\n\n| | what |\n|---|---|\n| 1 | below |\n")
        t = self.page("--through", f)
        self.assertIn("## The runs that went through, one by one", t)
        self.assertIn("| 1 | below |", t)
        self.assertNotIn("## The runs that went through", self.page())

    def test_the_commit_and_the_key_that_were_named_are_printed(self):
        self.assertNotIn("| The final commit", self.page())
        with open(os.path.join(self.d, "final.txt"), "w") as f:
            f.write("commit abcdef1234 (main) key bbbbbbbb level aaaaaaaaaa\n")
        r = self.row(self.page(), "The final commit")
        self.assertIn("abcdef1234", r)
        self.assertIn("key bbbbbbbb", r)
        self.assertIn("checked", r)
        # (named another key than the rows have: that is told, loudly)
        with open(os.path.join(self.d, "final.txt"), "w") as f:
            f.write("commit abcdef1234 (main) key cccccccc level aaaaaaaaaa\n")
        self.assertIn("NOT THE KEY OF THE ROWS", self.row(self.page(), "The final commit"))

    def test_what_is_the_same_by_identity_and_what_needs_the_run_is_said(self):
        t = self.page()
        self.assertIn("## Which of these numbers are the same by identity, and which need this run", t)
        for w in ("level's key `aaaaaaaaaa`", "simulation's key `bbbbbbbb`", "by the clock"):
            self.assertIn(w, t)
        self.assertNotIn("the same numbers to the last one as", t)
        b = os.path.join(self.d, "before")
        os.makedirs(b)
        with open(os.path.join(b, "surf_aaaaaaaaaa_cccccccc_v1111_0of1.jsonl"), "w") as f:
            for r in (surf(0), dict(surf(10), reached=3)):
                f.write(json.dumps(r) + "\n")
        t = self.page("--before", b)
        self.assertIn("1 of 2 chunks of A give the same numbers to the last one as", t)
        self.assertIn("(others: 10)", t)

    def test_runs_that_ended_in_a_tree_are_told(self):
        """Nobody skates a tree: A's runs that begin on a bough, or come down on one, fall where they touch it. A looks two ticks past a fall; the body that falls out of a tree is looked at by itself."""
        self.assertNotIn("| Caught in a tree", self.page())
        self.put("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", [surf(0, falls={"Caught in the tree": 12, "Hit the wall": 3}), surf(10, falls={"Caught in the tree": 5})])
        r = self.row(self.page(), "Caught in a tree")
        self.assertIn("17 runs", r)
        self.assertIn("not looked at here", r)
        self.put("crownfalls_aaaaaaaaaa_bbbbbbbb_v1_0of1.jsonl", [{"fall": 0, "tree": 0, "looked": 350, "close": 900, "in_thick_wood": {}, "longer_than_a_tick": {}, "went_through": [], "errors": 0}])
        self.assertIn("1 falls", self.row(self.page(), "Caught in a tree"))

    def test_what_was_decided_stands_with_its_row(self):
        """Not a word of ours about what it is: who decided what, beside the numbers, which stay."""
        f = os.path.join(self.d, "decided.txt")
        with open(f, "w") as o:
            o.write("# a line of comment\nPassed through: left as it is (the coordinator, Nov 29)\nNo such row: nothing\n")
        r = self.row(self.page("--decided", f), "Passed through")
        self.assertIn("left as it is (the coordinator, Nov 29)", r)
        self.assertIn("DECIDED", r)
        self.assertIn("of 270 runs", r)
        self.assertNotIn("DECIDED", self.row(self.page(), "Passed through"))
        self.assertIn("No such row", self.page("--decided", f))          # (what has no row to stand with is said all the same)

    def test_hits_are_not_runs(self):
        """One run that hits two things that only the program can have is one run (the Draft trench, Nov 29); a run that also hits what somebody could have is not taken away."""
        self.put("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", [surf(0, failed={"through board": {"air mash 30": 4}}, faults={
            "through board|hall/Soffit|AIR>AIR": {"check": "through board", "object": "hall/Soffit", "state": "A", "kinds": {}, "n": 1, "examples": []},
            "through board|hall/Pit|AIR>AIR": {"check": "through board", "object": "hall/Pit", "state": "A", "kinds": {}, "n": 2, "examples": []},
            "through board|plaza/Tree|AIR>AIR": {"check": "through board", "object": "plaza/Tree", "state": "A", "kinds": {}, "n": 5, "examples": []}})])
        os.makedirs(os.path.join(self.d, "sub"))
        u = os.path.join(self.d, "sub", "unreached.json")
        g = lambda o, n, un, runs: {"check": "through board", "object": o, "n": n, "examples": n, "could": 0 if un else n, "needs": 11.1, "most": 7.4, "unreached": un, "runs": runs}
        json.dump({"margin": 0.5, "reach": [], "groups": [g("hall/Soffit", 1, True, [[0, 63815]]), g("hall/Pit", 2, True, [[0, 63815], [0, 7]]), g("plaza/Tree", 5, False, [[0, 7], [0, 8], [0, 9]])]}, open(u, "w"))
        r = self.row(self.page("--unreached", u), "Passed through")
        self.assertNotIn("no surface is crossed", self.row(self.page("--unreached", u), "Only where"))        # (one was: that is said of falls off a place only)
        # four runs: 63815 (both things), 7 (the pit and a tree), 8, 9; only 63815 is apart
        self.assertIn("**4** of 135 runs", r)
        self.assertIn("1 of them only where the program puts him", r)

    def test_the_lines_with_hands_that_are_off_are_a_table_of_their_own(self):
        """PROMPT.md, condition 5: shifted by up to a tenth of a second most lines still land. The fixed sets, by place and by the clock, and the same with hands that go through the game's help beside it."""
        self.assertNotIn("a tenth of a second", self.page("--sets", self.d + "/none"))
        w = os.path.join(self.d, "windows")
        os.makedirs(w)
        one = {"level": "aaaaaaaaaa", "sim": "bbbbbbbb", "lines": 91, "set": 91, "again": {"by tape": 91, "dropped": 0}, "median_line": {"sight": 0.55, "steered": 0.2}, "lines_that_land_mostly": [46, 91],
               "lines_that_land_mostly_by_the_clock": [24, 91], "line": {"sight": 0.51, "steered": 0.327}, "plays": [1820]}
        for name, q in (("20261128_1_abc_planned", one), ("20261128_2_abc_found", dict(one, lines_that_land_mostly=[16, 91], lines_that_land_mostly_by_the_clock=[13, 91])),
                        ("20261128_3_abc_planned_help", dict(one, lines_that_land_mostly=[60, 91], line={"sight": 0.71, "steered": 0.5})), ("20261128_4_abc_planned", dict(one, sim="other", lines_that_land_mostly=[1, 91]))):
            with open(os.path.join(w, name + ".json"), "w") as f:
                json.dump(q, f)
        t = self.page("--sets", w)
        self.assertIn("a tenth of a second", t)
        self.assertIn("| planned (set abc) | hands alone | **46 of 91** (most) | 51 % | **24 of 91** (NOT most) | 33 % |", t)
        self.assertIn("| planned (set abc) | through the game's help | **60 of 91** (most) | 71 % |", t)
        self.assertIn("| found (set abc) | hands alone | **16 of 91** (NOT most) |", t)
        self.assertNotIn("| found (set abc) | through the game's help", t)
        self.assertNotIn("**1 of 91**", t)

    def test_two_sets_of_lines_are_not_said_to_be_one(self):
        """The final run plans a set of its own and plays it with the hands alone; the help's newest rows were of the set of Nov 28. The page put the two beside each other as 'the same lines'."""
        w = os.path.join(self.d, "windows")
        os.makedirs(w)
        one = {"level": "aaaaaaaaaa", "sim": "bbbbbbbb", "lines": 91, "set": 91, "again": {"by tape": 91, "dropped": 0}, "median_line": {"sight": 0.55, "steered": 0.2}, "lines_that_land_mostly": [41, 91],
               "lines_that_land_mostly_by_the_clock": [18, 91], "line": {"sight": 0.47, "steered": 0.3}, "plays": [1820]}
        def put(name, **more):
            with open(os.path.join(w, name + ".json"), "w") as f:
                json.dump(dict(one, **more), f)
        put("20261129_1_fff_planned_0dd5e7_help", lines_that_land_mostly=[49, 91])
        put("20261129_2_ccc_planned")
        t = self.page("--sets", w)
        self.assertIn("| planned (set ccc) | hands alone | **41 of 91**", t)
        self.assertIn("| planned (set 0dd5e7) | through the game's help, ANOTHER SET, not to be compared | **49 of 91**", t)
        self.assertNotIn("are the same lines", t)
        # (the same set played both ways)
        put("20261129_3_ccc_planned_ccc_help", lines_that_land_mostly=[44, 91])
        t = self.page("--sets", w)
        self.assertIn("| planned (set ccc) | through the game's help | **44 of 91**", t)
        self.assertIn("are the same lines", t)
        self.assertNotIn("ANOTHER SET", t)

    def test_the_sessions_commit_is_told(self):
        """E's session is on the session code of the commit that is named, the rest on the frozen simulation (main, Nov 28)."""
        t = self.page()
        self.assertNotIn("E's session and falls", t)
        with open(self.d + "/session_commit.txt", "w") as f:
            f.write("commit abcdef0 (session code of main 22:00) frozen 2026-11-28 22:10\n")
        self.assertIn("abcdef0", self.row(self.page(), "E's session and falls"))

    def test_how_and_when(self):
        t = self.page()
        self.assertIn("zsh tools/prove/full.sh D", self.row(t, "The command"))
        self.assertIn("bbbbbbbb", self.row(t, "The simulation"))
        self.assertIn("commit 1234567", self.row(t, "The simulation"))
        self.assertIn("aaaaaaaaaa", self.row(t, "The simulation"))
        self.assertIn("20 s of one processor", self.row(t, "The time it took"))
        self.assertIn("6 s of one processor", self.row(t, "The time it took"))

    def test_reasons_of_ours(self):
        with open(self.d + "/why.txt", "w") as f:
            f.write("hall/Pool: a corner of 70 degrees no board goes round\n")
        self.assertIn("hall/Pool 85 % of 100 (a corner of 70 degrees no board goes round)", self.page("--why", self.d + "/why.txt"))

    def test_it_is_told_when_it_is_not_all_of_it(self):
        self.put("edges_aaaaaaaaaa_bbbbbbbb_v2222_0of1.jsonl", [edge(0, "Rail")])
        t = self.page()
        self.assertIn("1 of 3", self.row(t, "Driven at"))
        self.assertIn("NOT ALL", t)


if __name__ == "__main__":
    unittest.main()
