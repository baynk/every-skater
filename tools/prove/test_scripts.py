#!/usr/bin/env python3
"""The scripts start their shares at the same time, never more programs at once than they are told to (and three at most), every one through the
gate (tools/heavy.py), and do the parts in the order they are told; told to stop they stop their programs. A stand-in for Godot on the path writes down when it was started and when it ended;
nothing of the game runs.   python3 tools/prove/test_scripts.py"""
import hashlib
import json
import os
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)
import procs  # noqa: E402
HEAVY = os.path.join(os.path.dirname(HERE), "heavy.py")
FAKE = """#!/usr/bin/env python3
import os, sys, time
a = sys.argv
path = a[a.index("--path") + 1] if "--path" in a else "-"
name = [x for x in a if x.startswith("res://")][0].split("/")[-1][:-3]
share = a[a.index("--shard") + 1] if "--shard" in a else "-"
mode = a[a.index("--mode") + 1] if "--mode" in a else ("prepare" if "--prepare" in a else "-")
def say(what):
    with open(os.environ["FAKE_LOG"], "a") as f:
        f.write("%.3f %s %s %s %s\\n" % (time.time(), what, name, mode, share))
with open(os.environ["FAKE_LOG"] + ".args", "a") as f:
    f.write("%s %s %s at %s%s\\n" % (name, mode, " ".join(a[a.index("--") + 1:]), path, (" fps " + a[a.index("--fixed-fps") + 1]) if "--fixed-fps" in a else ""))
say("start")
time.sleep(float(os.environ.get("FAKE_SLEEP", "2.5")))      # (on a machine with much else to do it takes a second and more from the first share's start to the last one's)
say("end")
# (so many turns before it is done: 3 says that there is more to do)
more = int(os.environ.get("FAKE_TURNS", "1"))
if more > 1 and "--turn" in a:
    n = os.path.join(os.path.dirname(os.environ["FAKE_LOG"]), "turns_%s_%s_%s" % (name, mode, share.replace("/", "of")))
    k = int(open(n).read()) + 1 if os.path.exists(n) else 1
    open(n, "w").write(str(k))
    sys.exit(3 if k % more else 0)
sys.exit(int(os.environ.get("FAKE_CODE", "0")))
"""


class Scripts(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name
        os.makedirs(os.path.join(self.d, "bin"))
        g = os.path.join(self.d, "bin", "godot")
        with open(g, "w") as f:
            f.write(FAKE)
        os.chmod(g, os.stat(g).st_mode | stat.S_IXUSR)
        self.dest = os.path.join(self.d, "copy")
        os.makedirs(os.path.join(self.dest, "game"))
        os.makedirs(os.path.join(self.dest, "level"))
        with open(os.path.join(self.dest, "what.txt"), "w") as f:
            f.write("commit abc1234 (sim and score as committed, level as committed) frozen 2026-01-01 00:00\n")
        self.log = os.path.join(self.d, "log.txt")

    def tearDown(self):
        self.t.cleanup()

    def env(self, **more):
        """(with a gate of its own, so that it neither waits for real jobs nor holds any of their slots; one of its four is kept for short jobs)"""
        e = dict(os.environ, PATH=os.path.join(self.d, "bin") + ":" + os.environ["PATH"], FAKE_LOG=self.log, HEAVY_DIR=os.path.join(self.d, "gate"), HEAVY_FAKE_FREE="80", HEAVY_FAKE_LEVEL="1", HEAVY_FAKE_OUT="0", HEAVY_EVERY="0.1", HEAVY_N="4")
        for k in ("HEAVY_HELD", "HEAVY_SLOTS"):
            e.pop(k, None)
        e.update(more)
        return e

    def run_script(self, *args, before=(), **more):
        p = subprocess.run(list(before) + [os.path.join(HERE, args[0])] + list(args[1:]), env=self.env(**more), capture_output=True, text=True, timeout=240)
        self.said = p.stdout + p.stderr
        self.assertTrue(os.path.exists(self.log), self.said)
        with open(self.log) as f:
            return [l.split() for l in f]

    def together(self, rows, name, mode, procs=3):
        """All shares of this program were running at one time."""
        mine = [r for r in rows if r[2] == name and r[3] == mode]
        self.assertEqual(sorted(r[4] for r in mine if r[1] == "start"), ["%d/%d" % (i, procs) for i in range(procs)], (name, mode, rows))
        last_start = max(float(r[0]) for r in mine if r[1] == "start")
        first_end = min(float(r[0]) for r in mine if r[1] == "end")
        self.assertLess(last_start, first_end, "%s %s: one after the other" % (name, mode))

    def most(self, rows):
        n = top = 0
        for r in sorted(rows, key=lambda r: float(r[0])):
            n += 1 if r[1] == "start" else -1
            top = max(top, n)
        return top

    def test_planned_lines(self):
        rows = self.run_script("planned.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--secs", "1", "--procs", "3")
        self.together(rows, "find_lines", "search")
        self.together(rows, "jitter_set", "-")
        self.assertEqual(len([r for r in rows if r[2:4] == ["jitter_set", "make"] and r[1] == "start"]), 1)
        self.assertEqual(self.most(rows), 3)
        # as a person plans: six of six, every press alone a tenth of a second off too, a second to spare; and the set knows it
        for mode in ("find_lines search", "jitter_set make"):
            for a in self.asked(mode):
                self.assertIn("--sure 6 --left 1.0 --each 12", a)

    def asked(self, program):
        with open(self.log + ".args") as f:
            out = [l for l in f if l.startswith(program + " ")]
        self.assertTrue(out, program)
        return out

    def first(self, rows, name, mode, what="start"):
        return min(float(r[0]) for r in rows if r[1] == what and r[2] == name and r[3] == mode)

    def last(self, rows, name, mode):
        return max(float(r[0]) for r in rows if r[1] == "end" and r[2] == name and r[3] == mode)

    def test_the_whole_run(self):
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--procs", "3", "--lines", "1", "--jitter", "1", "--bots", "1", "--breed", "1", "--wild", "40", "--session", "21")
        for name in ("prove_edges", "prove_surfaces", "prove_wild", "prove_falls", "prove_walls", "prove_stand", "prove_session"):
            self.together(rows, name, "-")
        for mode in ("bots", "evolve"):
            self.together(rows, "exploit_bots", mode)
        self.assertEqual(len([r for r in rows if r[2:4] == ["find_lines", "search"] and r[1] == "start"]), 6)
        asked = self.asked("find_lines search")
        self.assertEqual(["--sure 6 --left 1.0 --each 12" in a for a in asked], [True] * 3 + [False] * 3)          # planned ones first
        self.assertEqual(["--sure 6 --left 1.0 --each 12" in a for a in self.asked("jitter_set make")], [True, False])
        self.assertTrue(all("--players 40" in a for a in self.asked("prove_wild -")))
        # (the game's own session goes by pictures: as fast as they come, two ticks each)
        self.assertTrue(all("--players 21" in a and a.rstrip().endswith(" fps 60") for a in self.asked("prove_session -")))
        self.assertEqual(self.most(rows), 3)
        # surfaces, edges, lines, cheap scores, wild players, falls: one after the other
        order = [("prove_surfaces", "-"), ("prove_edges", "-"), ("find_lines", "search"), ("exploit_bots", "bots"), ("prove_wild", "-"), ("prove_falls", "-"), ("prove_walls", "-"), ("prove_stand", "-"), ("prove_session", "-")]
        for a, b in zip(order, order[1:]):
            self.assertLess(self.first(rows, *a), self.first(rows, *b), (a, b))
        self.assertLess(self.last(rows, "prove_surfaces", "-"), self.first(rows, "prove_edges", "-"))
        # what is made ready once is made ready by one, before its shares begin
        for name in ("prove_surfaces", "prove_wild"):
            self.assertEqual(len([r for r in rows if r[2:4] == [name, "prepare"] and r[1] == "start"]), 1)
            self.assertLess(self.last(rows, name, "prepare"), self.first(rows, name, "-"))
        # the planned set has been played before anybody looks for more lines
        plays = [float(r[0]) for r in rows if r[2:4] == ["jitter_set", "-"] and r[1] == "end"]
        searches = sorted(float(r[0]) for r in rows if r[2:4] == ["find_lines", "search"] and r[1] == "start")
        self.assertEqual(len(plays), 6)
        self.assertLess(sorted(plays)[2], searches[3])
        self.assertIn("abc1234_planned", self.said)
        self.assertIn("abc1234_found", self.said)

    def test_in_the_order_it_is_told(self):
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--procs", "2", "--parts", "eba", "--wild", "2")
        self.assertEqual({r[2] for r in rows}, {"prove_surfaces", "prove_edges", "prove_wild", "prove_falls", "prove_walls", "prove_stand", "prove_session"})
        self.assertLess(self.last(rows, "prove_session", "-"), self.first(rows, "prove_edges", "-"))
        self.assertLess(self.last(rows, "prove_edges", "-"), self.first(rows, "prove_surfaces", "-"))

    def test_one_at_once_unless_told(self):
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "b")
        self.together(rows, "prove_edges", "-", 1)

    def test_as_many_at_once_as_its_turn_has(self):
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "b", before=("python3", HEAVY, "run", "--slots", "2", "--"))
        self.together(rows, "prove_edges", "-", 2)

    def test_every_program_waits_for_its_turn(self):
        """One slot over all: three shares one after the other, and all of them done."""
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "af", "--procs", "3", HEAVY_N="1", FAKE_SLEEP="0.6")
        self.assertEqual(sorted(r[4] for r in rows if r[1] == "end" and r[2] == "prove_surfaces" and r[3] == "-"), ["0/3", "1/3", "2/3"])
        self.assertEqual(self.most(rows), 1)
        rows = self.run_script("planned.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--secs", "1", "--procs", "3", HEAVY_N="1", FAKE_SLEEP="0.6")
        self.assertEqual(self.most(rows), 1)
        rows = self.run_script("windows.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--procs", "2", "--set", os.path.join(self.d, "jitter_set_x.json.gz"), HEAVY_N="1", FAKE_SLEEP="0.6")
        self.assertEqual(self.most(rows), 1)

    def test_time_is_for_all_processes_and_all_calls_together(self):
        self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "cd", "--procs", "2", "--planned", "900", "--lines", "400", "--jitter", "70", "--bots", "500", "--breed", "60", FAKE_SLEEP="0.1")
        got = {}
        for name, mode in (("find_lines", "search"), ("find_lines", "jitter"), ("exploit_bots", "bots"), ("exploit_bots", "evolve")):
            got[mode] = [l.split("--total ")[1].split()[0] for l in self.asked("%s %s" % (name, mode))]
        self.assertEqual(got, {"search": ["900", "900", "400", "400"], "jitter": ["70"] * 4, "bots": ["500"] * 2, "evolve": ["60"] * 2})
        self.assertEqual([l.split("--round ")[1].split()[0] for l in self.asked("find_lines search")], ["300", "300", "200", "200"])

    def test_a_long_program_gives_its_slot_back_every_ten_minutes(self):
        """It is told how long a turn is, and started again (through the gate: others come in between) as long as it says that there is more to do."""
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "b", "--procs", "2", FAKE_TURNS="3", FAKE_SLEEP="0.2")
        self.assertEqual(sorted(r[4] for r in rows if r[1] == "start"), ["0/2"] * 3 + ["1/2"] * 3)
        self.assertTrue(all(" --turn 600" in a for a in self.asked("prove_edges -")), self.asked("prove_edges -"))
        self.assertNotIn("ended badly", self.said)

    def test_a_program_that_breaks_is_not_started_again(self):
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "b", "--procs", "1", FAKE_CODE="1", FAKE_SLEEP="0.2")
        self.assertEqual(len([r for r in rows if r[1] == "start"]), 1)
        self.assertIn("ended badly", self.said)

    def test_planned_lines_go_by_turns_too(self):
        rows = self.run_script("planned.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--secs", "1", "--procs", "1", FAKE_TURNS="2", FAKE_SLEEP="0.2")
        self.assertEqual(len([r for r in rows if r[1] == "start" and r[2:4] == ["find_lines", "search"]]), 2)
        self.assertEqual(len([r for r in rows if r[1] == "start" and r[2:4] == ["jitter_set", "-"]]), 2)

    def test_the_session_and_the_falls_are_a_run_of_their_own(self):
        """part w: wild players, LOCK at walls, standing; part s: falls on every square metre and the game's own session (the body's getting up), which is asked for when the session's commit is named."""
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--procs", "2", "--parts", "w", "--wild", "2")
        self.assertEqual({r[2] for r in rows}, {"prove_wild", "prove_walls", "prove_stand"})
        rows = self.run_script("run_all.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--procs", "2", "--parts", "s", "--session", "3")
        self.assertEqual({r[2] for r in rows if r[2] != "x"} - {"prove_wild", "prove_walls", "prove_stand"}, {"prove_falls", "prove_session"})
        self.assertTrue(all(a.rstrip().endswith(" fps 60") for a in self.asked("prove_session -")))

    def test_the_full_run_is_one_script(self):
        """tools/prove/full.sh: every tenth patch of A, the edges, E, the lines, D and the picture, in this order, in two shares; what it does it does again by the same command, and
        what has been done is not asked for twice (the programs see to that: their rows)."""
        os.makedirs(os.path.join(self.dest, "out"), exist_ok=True)
        import test_first_page
        for name, row in (("surf_aaaaaaaaaa_bbbbbbbb_v1111_0of1.jsonl", test_first_page.surf(0)), ("edges_aaaaaaaaaa_bbbbbbbb_v2222_0of1.jsonl", test_first_page.edge(0, "Rail"))):
            with open(os.path.join(self.dest, "out", name), "w") as f:
                f.write(json.dumps(row) + "\n")
        rows = self.run_script("full.sh", self.dest, "--into", os.path.join(self.d, "report"), "--planned", "1", "--lines", "1", "--jitter", "1", "--bots", "1", "--breed", "1", "--wild", "4", "--session", "4", "--samples", "2", "--set", "3")
        self.assertEqual(self.most(rows), 2)
        # every tenth patch first, and all the others last
        a = [x for x in self.asked("prove_surfaces -") if "--prepare" not in x]
        self.assertEqual(["--every 10" in x for x in a], [True, True, False, False], a)
        self.assertTrue(all("--every 1 " in x + " " for x in a[2:]), a)
        order = [("prove_surfaces", "-"), ("prove_edges", "-"), ("prove_wild", "-"), ("prove_walls", "-"), ("prove_stand", "-"), ("find_lines", "search"), ("exploit_bots", "bots"), ("exploit_bots", "evolve")]
        for x, y in zip(order, order[1:]):
            self.assertLess(self.first(rows, *x), self.first(rows, *y), (x, y))
        for name, mode in order:
            if name not in ("find_lines", "prove_surfaces"):
                self.together(rows, name, mode, 2)
        # (what depends on the session, the body that falls and gets up, is another run: part s, on the session's own commit)
        self.assertEqual([r for r in rows if r[2] in ("prove_falls", "prove_session")], [])
        # the first page of it, out of the rows, with the command that made them
        with open(os.path.join(self.dest, "first_page.md")) as f:
            self.assertIn("zsh tools/prove/full.sh " + self.dest, f.read())
        self.assertEqual(len([f for f in os.listdir(os.path.join(self.d, "report")) if f.startswith("first_page_abc1234")]), 2)


    def test_told_to_stop_it_stops_what_it_started(self):
        p = subprocess.Popen([os.path.join(HERE, "run_all.sh"), "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--parts", "ba", "--procs", "2"], env=self.env(FAKE_SLEEP="60"), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        t = time.time()
        while time.time() - t < 30 and not (os.path.exists(self.log) and open(self.log).read().count("start") == 2):
            time.sleep(0.1)
        self.assertEqual(int(open(os.path.join(self.dest, "pid")).read()), p.pid)
        under = procs.family(p.pid)
        self.assertGreater(len(under), 4)
        os.kill(p.pid, signal.SIGTERM)
        self.assertNotEqual(p.wait(timeout=20), 0)
        p.stdout.close()
        # nothing of it goes on, nothing is started after it, and the slots are free
        # (nobody asks the system for all processes: what it had started, and what they had)
        left = [q for q in under if procs.alive(q)]
        self.assertEqual(left, [])
        self.assertEqual(open(self.log).read().count("start"), 2)
        self.assertEqual([f for f in os.listdir(os.path.join(self.d, "gate")) if f.startswith("slot")], [])

    def test_lines_that_were_found_are_a_set_of_their_own(self):
        rows = self.run_script("planned.sh", "--kind", "found", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--secs", "1", "--procs", "2")
        self.together(rows, "jitter_set", "-", 2)
        for mode in ("find_lines search", "jitter_set make"):
            for a in self.asked(mode):
                self.assertNotIn("--sure", a)
        self.assertIn("jitter_set_found_abc1234.json.gz", self.said)
        self.assertIn("abc1234_found", self.said)

    def test_a_copy_can_be_made_with_another_level(self):
        lev = os.path.join(self.d, "lev")
        os.makedirs(lev)
        for f in ("col.bin", "col.json", "edges.json", "meta.json"):
            with open(os.path.join(lev, f), "w") as o:
                o.write("of %s" % f)
        dest = os.path.join(self.d, "other")
        p = subprocess.run([os.path.join(HERE, "freeze.sh"), dest, lev], capture_output=True, text=True, timeout=120)
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        self.assertEqual(open(os.path.join(dest, "level", "col.bin")).read(), "of col.bin")
        # (the body and its movements are with it: the figure itself, and what the engine has made of it, are only pointed at)
        for f in ("anim/getups.json", "anim/poses.json", "art/shaders/ambient.gdshaderinc", "char/hero/hero.glb.import", ".godot/imported"):
            self.assertTrue(os.path.exists(os.path.join(dest, "game", f)), f)
        self.assertTrue(os.path.islink(os.path.join(dest, "game", "char")))
        self.assertFalse(os.path.islink(os.path.join(dest, "game", "anim")))
        what = open(os.path.join(dest, "what.txt")).read()
        self.assertRegex(what, r"^commit [0-9a-f]{7,} \(sim (and|or) score .*, level [0-9a-f]{10} of .*lev\) frozen")
        # ... and sets made on it are named after it
        key = what.split("level ")[1][:6]
        rows = self.run_script("planned.sh", "--dest", dest, "--into", os.path.join(self.d, "report"), "--secs", "1", "--procs", "1")
        self.assertTrue(rows)
        self.assertRegex(self.said, r"jitter_set_planned_[0-9a-f]+\+?-%s\.json\.gz" % key)

    def test_no_copy_is_made_of_a_game_that_godot_has_not_read_yet(self):
        """(a class that is new since Godot last read the project is unknown to the copy: its session has nothing but script errors)"""
        cache = os.path.join(self.d, "cache.cfg")
        with open(cache, "w") as o:
            o.write('list=[{ "class": &"SkaterSim" }]')
        dest = os.path.join(self.d, "stale")
        p = subprocess.run([os.path.join(HERE, "freeze.sh"), dest], capture_output=True, text=True, timeout=120, env=dict(os.environ, FREEZE_CACHE=cache))
        self.assertNotEqual(p.returncode, 0)
        self.assertIn("--import", p.stdout + p.stderr)
        self.assertFalse(os.path.exists(os.path.join(dest, "what.txt")))

    def test_a_set_is_played_on_a_frozen_copy(self):
        rows = self.run_script("windows.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--set", os.path.join(self.d, "jitter_set_planned_x.json.gz"), "--samples", "20")
        self.together(rows, "jitter_set", "-", 1)
        for a in self.asked("jitter_set -"):
            self.assertIn("at %s/game" % os.path.realpath(self.dest), a)
            self.assertIn("--level %s/level/" % os.path.realpath(self.dest), a)
            self.assertIn("--samples 20", a)
        # (the commit is the copy's, whatever the working tree is by now)
        self.assertIn("abc1234_planned_x", self.said)
        self.assertNotIn("_help", self.said)
        self.assertNotIn("--help", "".join(self.asked("jitter_set -")))

    def test_a_set_is_played_with_hands_that_go_through_the_games_help(self):
        """Kept beside the other under a name of its own (merge.py tells the two by it)."""
        self.run_script("windows.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--set", os.path.join(self.d, "jitter_set_planned_x.json.gz"), "--help", "1")
        self.assertTrue(all("--help 1" in a for a in self.asked("jitter_set -")), self.asked("jitter_set -"))
        self.assertIn("abc1234_planned_x_help", self.said)

    def final(self, *args, **more):
        p = subprocess.run([os.path.join(HERE, "final.sh")] + list(args), env=self.env(FAKE_SLEEP="0.1", **more), capture_output=True, text=True, timeout=240)
        self.said = p.stdout + p.stderr
        return p.returncode

    def test_the_final_run_takes_the_commit_and_the_key(self):
        """It runs only what it was told: the commit is in what is checked out and its sources are the same, and the simulation's key is the one named. A and B first, then C and D (they need nothing but the simulation and
        the level), then the session and the falls, the rest of E, F and the trees (they need the body). And those can be had of another commit with the same simulation: a copy of its own beside the first, the same results."""
        root = os.path.dirname(os.path.dirname(HERE))
        src = subprocess.run(["python3", os.path.join(HERE, "sim_files.py"), os.path.join(root, "game")], capture_output=True, text=True).stdout
        key = src.split("the simulation's key ")[1].split()[0]
        level = self.level_of(root)
        commit = subprocess.run(["git", "-C", root, "log", "-1", "--format=%h", "--", "game/src", "game/level"], capture_output=True, text=True).stdout.strip()
        shutil.copytree(os.path.join(root, "game", "src"), os.path.join(self.dest, "game", "src"))
        for f in ("col.bin", "col.json", "edges.json", "meta.json"):
            shutil.copy(os.path.join(root, "game", "level", f), os.path.join(self.dest, "level", f))
        more = ["--into", os.path.join(self.d, "report"), "--lines", "1", "--jitter", "1", "--bots", "1", "--breed", "1"]
        self.assertEqual(self.final(commit, "00000000", level, self.dest, *more), 6, self.said)
        self.assertIn(key, self.said)
        self.assertFalse(os.path.exists(self.log), "nothing was begun")
        self.assertEqual(self.final(commit, key, "0000000000/" + level.split("/")[1], self.dest, *more), 6, self.said)
        self.assertIn(level, self.said)
        # (another col.json on the same triangles is another level: bark, Nov 29; and a key without it is no name of a level)
        self.assertEqual(self.final(commit, key, level.split("/")[0] + "/00000000", self.dest, *more), 6, self.said)
        self.assertEqual(self.final(commit, key, level.split("/")[0], self.dest, *more), 6, self.said)
        self.assertIn(level, self.said)
        self.assertFalse(os.path.exists(self.log), "nothing was begun")
        self.assertEqual(self.final("0123abc", key, level, self.dest, *more), 5, self.said)
        self.assertFalse(os.path.exists(self.log), "nothing was begun")
        self.assertEqual(self.final(commit, key, level, self.dest, *more), 0, self.said)
        with open(self.log) as f:
            rows = [l.split() for l in f]
        order = [("prove_surfaces", "-"), ("prove_edges", "-"), ("find_lines", "search"), ("exploit_bots", "bots"), ("prove_falls", "-"), ("prove_session", "-"), ("prove_wild", "-"), ("prove_walls", "-"), ("prove_stand", "-"), ("prove_crown_falls", "-")]
        for a, b in zip(order, order[1:]):
            self.assertLess(self.first(rows, *a), self.first(rows, *b), (a, b))
            self.assertLess(self.last(rows, *a), self.first(rows, *b) + 1e-6, (a, b))
        # the trees at the end: falls out of them, the ways that were found, the search, the wild players
        self.assertEqual({r[3] for r in rows if r[2] == "prove_crowns"}, {"tape", "search", "wild"})
        with open(os.path.join(self.dest, "out", "final.txt")) as f:
            t = f.read()
        self.assertIn("key %s" % key, t)
        self.assertIn("level %s" % level, t)
        self.assertIn(commit, t)
        with open(os.path.join(self.dest, "out", "command.txt")) as f:
            first = f.read()
        self.assertIn("final.sh %s %s %s" % (commit, key, level), first)
        # (what needs the body, of a commit that came later: into the same results)
        os.remove(self.log)
        body = self.dest + "_body"
        shutil.copytree(os.path.join(self.dest, "game"), os.path.join(body, "game"))
        shutil.copytree(os.path.join(self.dest, "level"), os.path.join(body, "level"))
        with open(os.path.join(body, "what.txt"), "w") as f:
            f.write("commit of_the_body (sim and score as committed) frozen\n")
        with open(os.path.join(self.dest, "out", "what.txt")) as f:
            what = f.read()
        self.assertEqual(self.final(commit, key, level, body, *more, PARTS="s wf", OF=self.dest), 0, self.said)
        with open(self.log) as f:
            names = {l.split()[2] for l in f}
        self.assertTrue(names >= {"prove_falls", "prove_session", "prove_wild", "prove_walls", "prove_crown_falls"}, names)
        self.assertFalse(names & {"prove_surfaces", "prove_edges", "find_lines", "exploit_bots"}, names)
        self.assertEqual(os.path.realpath(os.path.join(body, "out")), os.path.realpath(os.path.join(self.dest, "out")))
        for f, t in (("what.txt", what), ("command.txt", first)):
            with open(os.path.join(self.dest, "out", f)) as o:
                self.assertEqual(o.read(), t, f)
        with open(os.path.join(self.dest, "out", "session_commit.txt")) as f:
            t = f.read()
        self.assertIn("of_the_body", t)
        self.assertIn(commit, t)

    def shares_of(self, n, procs="19"):
        """How many shares a script makes of it when the gate has n slots."""
        for f in (self.log, self.log + ".args"):
            if os.path.exists(f):
                os.remove(f)
        rows = self.run_script("windows.sh", "--dest", self.dest, "--into", os.path.join(self.d, "report"), "--procs", procs, "--set", os.path.join(self.d, "jitter_set_x.json.gz"), HEAVY_N=str(n), FAKE_SLEEP="1.0")
        return sorted({r[4] for r in rows if r[2] == "jitter_set" and r[1] == "start"}), self.most(rows)

    def test_as_many_as_the_gate_leaves_for_long_ones_and_no_more(self):
        """The gate says how many (Ryan, Nov 27: three jobs; Nov 29: five, one of them for short jobs): four shares with five slots and more, three with fewer, whatever is asked for."""
        self.assertEqual(self.shares_of(5), (["%d/4" % i for i in range(4)], 4))
        self.assertEqual(self.shares_of(9), (["%d/5" % i for i in range(5)], 5))          # (eight slots and more, Nov 30: five)
        self.assertEqual(self.shares_of(7), (["%d/4" % i for i in range(4)], 4))
        self.assertEqual(self.shares_of(4), (["%d/3" % i for i in range(3)], 3))
        self.assertEqual(self.shares_of(3)[0], ["%d/3" % i for i in range(3)])          # (two at once: one slot is kept)
        self.assertEqual(self.shares_of(5, "2")[0], ["0/2", "1/2"])

    def memory(self, text):
        f = os.path.join(self.d, "memory")
        with open(f + ".new", "w") as o:
            o.write(text)
        os.replace(f + ".new", f)
        return f

    def level_of(self, root):
        """KEY/SURFACES: the key the rows are named after (col.bin, edges.json, meta.json), and col.json, which says what everything is made of and is not in it."""
        src = subprocess.run(["python3", os.path.join(HERE, "sim_files.py"), os.path.join(root, "game")], capture_output=True, text=True).stdout
        with open(os.path.join(root, "game", "level", "col.json"), "rb") as f:
            return "%s/%s" % (src.split("level key ")[1].split()[0], hashlib.md5(f.read()).hexdigest()[:8])

    def ready(self):
        root = os.path.dirname(os.path.dirname(HERE))
        src = subprocess.run(["python3", os.path.join(HERE, "sim_files.py"), os.path.join(root, "game")], capture_output=True, text=True).stdout
        shutil.copytree(os.path.join(root, "game", "src"), os.path.join(self.dest, "game", "src"))
        for f in ("col.bin", "col.json", "edges.json", "meta.json"):
            shutil.copy(os.path.join(root, "game", "level", f), os.path.join(self.dest, "level", f))
        commit = subprocess.run(["git", "-C", root, "log", "-1", "--format=%h", "--", "game/src", "game/level"], capture_output=True, text=True).stdout.strip()
        return [commit, src.split("the simulation's key ")[1].split()[0], self.level_of(root), self.dest, "--into", os.path.join(self.d, "report"), "--lines", "1", "--jitter", "1", "--bots", "1", "--breed", "1"]

    def shares_seen(self, name):
        with open(self.log) as f:
            return sorted({r[4] for r in (l.split() for l in f) if r[2] == name and r[1] == "start"})

    def test_the_final_run_has_four_shares(self):
        args = self.ready()
        self.assertEqual(self.final(*args, HEAVY_N="5", PROVE_MEM_FILE=self.memory("47 1 0")), 0, self.said)
        for name in ("prove_surfaces", "prove_edges", "prove_session", "prove_walls"):
            self.assertEqual([x for x in self.shares_seen(name) if x not in ("-", "0/1")], ["%d/4" % i for i in range(4)], name)
        with open(os.path.join(self.dest, "out", "memory.txt")) as f:
            self.assertIn("free 47 %", f.read())

    def test_three_shares_when_memory_is_tight_before_it_begins(self):
        args = self.ready()
        self.assertEqual(self.final(*args, HEAVY_N="5", PROVE_MEM_FILE=self.memory("26 1 0")), 0, self.said)
        self.assertEqual([x for x in self.shares_seen("prove_edges") if x != "-"], ["0/3", "1/3", "2/3"])

    def test_it_goes_on_with_three_when_memory_gets_tight_on_the_way(self):
        """What runs is told to stop (what is done is not done again) and the same part is gone on with in three shares."""
        args = self.ready()
        f = self.memory("47 1 0")
        p = subprocess.Popen([os.path.join(HERE, "final.sh")] + args, env=self.env(FAKE_SLEEP="6", HEAVY_N="5", PROVE_MEM_FILE=f, FINAL_EVERY="0.5"), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        try:
            for _ in range(200):
                if os.path.exists(self.log) and "prove_surfaces" in open(self.log).read() and any(" 3/4" in l for l in open(self.log)):
                    break
                time.sleep(0.2)
            self.memory("24 1 0")
            for _ in range(200):
                if any("0/3" in l and "prove_surfaces" in l for l in open(self.log)):
                    break
                time.sleep(0.2)
            self.assertIn("0/3", self.shares_seen("prove_surfaces"))
            with open(os.path.join(self.dest, "out", "memory.txt")) as m:
                self.assertIn("goes on with 3", m.read())
        finally:
            p.send_signal(signal.SIGTERM)
            p.wait(timeout=60)
            p.stdout.close()
        self.assertEqual(p.returncode, 143)


if __name__ == "__main__":
    unittest.main()
