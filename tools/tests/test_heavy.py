#!/usr/bin/env python3
"""tools/heavy.py: never more than the jobs there are (eight; three in most of these tests) at once over all agents, first come first served, none started while memory is tight.

  .venv/bin/python -m pytest -q tools/tests/test_heavy.py
"""
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(os.path.dirname(HERE), "heavy.py")


class Slots(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.env = dict(os.environ, HEAVY_DIR=os.path.join(self.d, "heavy"), HEAVY_N="3", HEAVY_FAKE_FREE="70", HEAVY_FAKE_LEVEL="1", HEAVY_FAKE_OUT="0", HEAVY_EVERY="0.05")
        self.env.pop("HEAVY_HELD", None)
        self.log = os.path.join(self.d, "log")

    def job(self, name, secs, *opts, env=None):
        code = ("import os,time\nf=open(%r,'a')\nf.write('+ %s %%s\\n' %% os.environ.get('HEAVY_SLOTS'))\nf.flush()\ntime.sleep(%f)\nf.write('- %s\\n')\n" % (self.log, name, secs, name))
        return subprocess.Popen([sys.executable, TOOL, "run", *opts, "--", sys.executable, "-c", code], env=env or self.env, stderr=subprocess.PIPE, text=True)

    def lines(self):
        return open(self.log).read().split("\n")[:-1] if os.path.exists(self.log) else []

    def most(self):
        at, most, size = 0, 0, {}
        for l in self.lines():
            w = l.split()
            if w[0] == "+":
                size[w[1]] = int(w[2])
                at += size[w[1]]
            else:
                at -= size[w[1]]
            most = max(most, at)
        return most

    def test_never_more_than_three(self):
        ps = [self.job("j%d" % i, .4) for i in range(8)]
        self.assertEqual([p.wait(60) for p in ps], [0] * 8)
        self.assertLessEqual(self.most(), 3)
        self.assertEqual(self.most(), 2)

    def test_by_default_there_are_eight(self):
        """(Ryan, Nov 30: "yes" to eight jobs; five since Nov 29, three before) One of them is kept for short ones, as it was with three."""
        self.env.pop("HEAVY_N")
        ps = [self.job("j%d" % i, 1.2) for i in range(12)] + [self.job("s%d" % i, 1.2, "--short") for i in range(3)]
        self.assertEqual([p.wait(60) for p in ps], [0] * 15)
        self.assertEqual(self.most(), 8)
        self.assertEqual(self.job("a", .1, "--slots", "9").wait(20), 2)

    def test_a_job_of_two_counts_twice(self):
        ps = [self.job("a", .6, "--slots", "2"), self.job("b", .6, "--slots", "2"), self.job("c", .6)]
        self.assertEqual([p.wait(60) for p in ps], [0] * 3)
        self.assertLessEqual(self.most(), 3)
        self.assertIn("+ a 2", self.lines())
        self.assertIn("+ b 2", self.lines())

    def test_at_least_takes_what_there_is(self):
        a = self.job("a", 1.2, "--slots", "2")
        time.sleep(.5)
        b = self.job("b", .1, "--slots", "3", "--least", "1")
        self.assertEqual((b.wait(60), a.wait(60)), (0, 0))
        self.assertIn("+ b 1", self.lines())

    def test_first_come_first_served(self):
        a = self.job("a", 1.0, "--slots", "3")
        time.sleep(.4)
        b = self.job("b", .3, "--slots", "3")
        time.sleep(.4)
        c = self.job("c", .1)
        self.assertEqual([p.wait(60) for p in (a, b, c)], [0, 0, 0])
        self.assertEqual([l.split()[1] for l in self.lines() if l[0] == "+"], ["a", "b", "c"])

    def test_no_more_than_there_are(self):
        self.assertEqual(self.job("a", .1, "--slots", "4").wait(20), 2)

    def test_none_while_memory_is_tight(self):
        # (how much lies in the swap says nothing: pages stay there until somebody wants them; Nov 27 04:13: 3 GB there, 75 % free, the gate shut for nothing)
        for k, v in (("HEAVY_FAKE_FREE", "12"), ("HEAVY_FAKE_LEVEL", "2"), ("HEAVY_FAKE_OUT", "900")):
            p = self.job("m", .1, "--wait", "0.5", env=dict(self.env, **{k: v}))
            self.assertEqual(p.wait(20), 75)
            self.assertIn("memory", p.stderr.read())
        self.assertEqual(self.lines(), [])

    def test_the_code_of_the_job_comes_back(self):
        r = subprocess.run([sys.executable, TOOL, "run", "--", "sh", "-c", "exit 7"], env=self.env)
        self.assertEqual(r.returncode, 7)

    def test_inside_a_job_nothing_waits(self):
        r = subprocess.run([sys.executable, TOOL, "run", "--slots", "3", "--", sys.executable, TOOL, "run", "--wait", "2", "--", "sh", "-c", "exit 3"], env=self.env)
        self.assertEqual(r.returncode, 3)

    def test_dead_ones_are_free(self):
        d = self.env["HEAVY_DIR"]
        os.makedirs(os.path.join(d, "queue"))
        p = subprocess.Popen(["true"])
        p.wait()
        for i in range(3):
            json.dump({"pid": p.pid, "what": "x", "since": "0"}, open(os.path.join(d, "slot%d.json" % i), "w"))
        json.dump({"pid": p.pid}, open(os.path.join(d, "queue", "0_%d.json" % p.pid), "w"))
        self.assertEqual(self.job("a", .1, "--wait", "10").wait(30), 0)

    def test_a_killed_one_gives_its_slots_back(self):
        a = self.job("a", 30, "--slots", "3")
        time.sleep(.6)
        a.terminate()
        a.wait(10)
        self.assertEqual(self.job("b", .1, "--wait", "10").wait(30), 0)

    def test_one_slot_is_kept_for_short_ones(self):
        long = [self.job("l%d" % i, 1.5) for i in range(3)]
        time.sleep(.6)
        self.assertEqual(len([l for l in self.lines() if l[0] == "+"]), 2, "two long ones at once, not three")
        s = self.job("s", .1, "--short")
        self.assertEqual(s.wait(5), 0, "a short one starts while two long ones run and one waits")
        self.assertIn("- s", self.lines())
        self.assertNotIn("+ l2", self.lines()[:self.lines().index("+ s")] if "+ l2" in self.lines() else [])
        self.assertEqual([p.wait(60) for p in long], [0] * 3)
        self.assertLessEqual(self.most(), 3)

    def test_short_ones_do_not_crowd_out_long_ones(self):
        long = [self.job("l%d" % i, .8) for i in range(4)]
        time.sleep(.4)
        short = [self.job("s%d" % i, .3, "--short") for i in range(6)]
        self.assertEqual([p.wait(60) for p in long + short], [0] * 10)
        at = {"l": 0, "s": 0}
        for l in self.lines():
            k = l.split()[1][0]
            at[k] += 1 if l[0] == "+" else -1
            self.assertLessEqual(at["l"], 2)
        self.assertLessEqual(self.most(), 3)

    def test_the_third_slot_goes_to_who_has_waited_longer(self):
        a = self.job("l0", 1.0)
        time.sleep(.3)
        s = [self.job("s%d" % i, .4, "--short") for i in range(4)]
        time.sleep(.2)
        b = [self.job("l%d" % i, .2) for i in (1, 2)]
        self.assertEqual([p.wait(60) for p in [a] + s + b], [0] * 7)
        order = [l.split()[1] for l in self.lines() if l[0] == "+"]
        self.assertEqual([x[0] for x in order[:3]], ["l", "s", "s"], order)  # (which of the short ones came first is the system's affair)
        self.assertLess(order.index("s3"), order.index("l1"), order)
        self.assertLessEqual(self.most(), 3)

    def test_mains_staging_comes_first(self):
        a = self.job("a", 1.0, "--slots", "3")
        time.sleep(.4)
        b = self.job("b", .2, "--slots", "3")
        time.sleep(.4)
        c = self.job("c", .2, "--slots", "3", "--first")
        self.assertEqual([p.wait(60) for p in (a, b, c)], [0, 0, 0])
        self.assertEqual([l.split()[1] for l in self.lines() if l[0] == "+"], ["a", "c", "b"])

    def test_mains_staging_may_have_the_short_ones_slot(self):
        a = [self.job("l%d" % i, 1.2) for i in range(2)]
        time.sleep(.4)
        c = self.job("c", .1, "--slots", "2", "--least", "1", "--first")
        self.assertEqual(c.wait(5), 0)
        self.assertEqual([p.wait(60) for p in a], [0, 0])

    def test_long_ones_always_keep_one(self):
        s = [self.job("s%d" % i, .4, "--short") for i in range(9)]
        time.sleep(.25)
        a = self.job("l0", .1)
        self.assertEqual([p.wait(60) for p in s + [a]], [0] * 10)
        order = [l.split()[1] for l in self.lines() if l[0] == "+"]
        self.assertLess(order.index("l0"), 6, order)

    def test_alone_short_ones_may_have_all(self):
        ps = [self.job("s%d" % i, .5, "--short") for i in range(6)]
        self.assertEqual([p.wait(60) for p in ps], [0] * 6)
        self.assertEqual(self.most(), 3)

    def test_a_short_one_that_is_not_short_is_ended(self):
        p = self.job("s", 30, "--short", env=dict(self.env, HEAVY_SHORT="0.5"))
        self.assertEqual(p.wait(20), 124)
        self.assertIn("not short", p.stderr.read())

    def test_what_it_started_ends_with_it(self):
        mark = os.path.join(self.d, "alive")
        p = subprocess.Popen([sys.executable, TOOL, "run", "--short", "--", "sh", "-c", "(while true; do date > %s; sleep .1; done) & wait" % mark], env=dict(self.env, HEAVY_SHORT="0.6"), stderr=subprocess.DEVNULL)
        self.assertEqual(p.wait(20), 124)
        t = os.path.getmtime(mark)
        time.sleep(.6)
        self.assertEqual(os.path.getmtime(mark), t)

    def test_who_waits_takes_a_new_heavy_py_and_keeps_its_place(self):
        # (Nov 27 04:15: the gate's rule was mended, but who waited already went on with the old one and held up everybody behind)
        import shutil
        tool = os.path.join(self.d, "heavy.py")
        shutil.copy(TOOL, tool)
        shutil.copy(os.path.join(os.path.dirname(TOOL), "procs.py"), self.d)
        out = os.path.join(self.d, "out")
        env = dict(self.env, HEAVY_FAKE_FREE="12")
        a = subprocess.Popen([sys.executable, tool, "run", "--wait", "20", "--", "sh", "-c", "echo ran > " + out], env=env, stderr=subprocess.DEVNULL)
        time.sleep(.6)
        q = os.path.join(self.env["HEAVY_DIR"], "queue")
        before = os.listdir(q)
        self.assertEqual(len(before), 1)
        self.assertFalse(os.path.exists(out))
        t = open(tool).read()
        self.assertIn("FREE, OUT = 20.0, 20.0", t)
        open(tool, "w").write(t.replace("FREE, OUT = 20.0, 20.0", "FREE, OUT = 5.0, 20.0"))
        self.assertEqual(a.wait(15), 0)
        self.assertTrue(os.path.exists(out))
        self.assertEqual(os.listdir(q), [])

    def test_one_who_waits_and_hangs_does_not_hold_the_line_up(self):
        import signal
        self.env["HEAVY_STALE"] = "1.5"
        a = self.job("a", 1.0, "--slots", "3")
        time.sleep(.4)
        b = self.job("b", .1, "--slots", "3")
        time.sleep(.4)
        os.kill(b.pid, signal.SIGSTOP)
        c = self.job("c", .1, "--slots", "3", "--wait", "20")
        try:
            self.assertEqual(c.wait(25), 0)
        finally:
            os.kill(b.pid, signal.SIGCONT)
        self.assertEqual(b.wait(20), 0)
        self.assertEqual(a.wait(5), 0)

    def test_a_closed_gate_starts_nothing_until_it_is_opened(self):
        # (tools/check/watch_mac.py closes it when the system begins to hang, as on Nov 27 12:30)
        os.makedirs(self.env["HEAVY_DIR"], exist_ok=True)
        shut = os.path.join(self.env["HEAVY_DIR"], "closed")
        with open(shut, "w") as f:
            f.write("ps hangs\n")
        a = self.job("a", .1, "--wait", "1")
        self.assertEqual(a.wait(20), 75)
        b = self.job("b", .1, "--wait", "20")
        time.sleep(1.2)
        self.assertIsNone(b.poll())
        os.remove(shut)
        self.assertEqual(b.wait(20), 0)

    def test_time_out_leaves_no_ticket(self):
        a = self.job("a", 1.5, "--slots", "3")
        time.sleep(.4)
        b = self.job("b", .1, "--wait", "0.3")
        self.assertEqual(b.wait(10), 75)
        self.assertEqual(os.listdir(os.path.join(self.env["HEAVY_DIR"], "queue")), [])
        a.wait(10)


if __name__ == "__main__":
    unittest.main()
