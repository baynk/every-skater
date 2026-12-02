#!/usr/bin/env python3
"""turn.sh and turns.sh: as much of a list as goes into a turn, in its order; nothing twice; what breaks is said.   python3 tools/prove/test_turn.py"""
import os, subprocess, tempfile, time, unittest

HERE = os.path.dirname(os.path.abspath(__file__))


class Turn(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name
        # a program that has so much to do (seconds) and stops when its turn is over
        with open(os.path.join(self.d, "work.py"), "w") as f:
            f.write("import sys, time, os\na = sys.argv\nname, todo = a[1], float(a[2])\nturn = float(a[a.index('--turn') + 1])\np = os.path.join(%r, name + '.left')\nleft = float(open(p).read()) if os.path.exists(p) else todo\n"
                    "do = min(left, turn)\ntime.sleep(do)\nopen(p, 'w').write(str(left - do))\nopen(%r, 'a').write('%%s %%.1f\\n' %% (name, do))\nsys.exit(3 if left - do > 0.01 else 0)\n" % (self.d, os.path.join(self.d, "log")))

    def tearDown(self):
        self.t.cleanup()

    def put(self, *jobs):
        self.list = os.path.join(self.d, "list")
        with open(self.list, "w") as f:
            f.write("# a list\n\n" + "\n".join(jobs) + "\n")

    def turn(self, secs, script="turn.sh"):
        e = dict(os.environ, TURN=str(secs), HEAVY_DIR=os.path.join(self.d, "gate"), HEAVY_FAKE_FREE="80", HEAVY_FAKE_LEVEL="1", HEAVY_FAKE_OUT="0", HEAVY_EVERY="0.1", HEAVY_N="3")
        for k in ("HEAVY_HELD", "HEAVY_SLOTS"):
            e.pop(k, None)
        p = subprocess.run(["zsh", os.path.join(HERE, script), self.list, os.path.join(self.d, "done")], env=e, capture_output=True, text=True, timeout=100)
        self.said = p.stdout + p.stderr
        return p.returncode

    def log(self):
        p = os.path.join(self.d, "log")
        return open(p).read().split("\n")[:-1] if os.path.exists(p) else []

    def long(self, name, secs):
        return "%s | %s/out.txt | 0 | python3 %s/work.py %s %s" % (name, self.d, self.d, name, secs)

    def test_turn_after_turn_in_order_and_nothing_twice(self):
        # (a turn of a program that stops by itself is 60 s at least: these have less to do)
        self.put("one | %s/out.txt | 20 | echo one >> %s/log" % (self.d, self.d), "two | %s/out.txt | 20 | echo two >> %s/log" % (self.d, self.d), self.long("three", 0.3))
        self.assertEqual(self.turn(100), 0)
        self.assertEqual(self.log(), ["one", "two", "three 0.3"])
        self.assertEqual(self.turn(100), 0)
        self.assertEqual(len(self.log()), 3)
        self.assertIn("code 0, 0 s in 1 pieces", open(os.path.join(self.d, "done", "three")).read())

    def test_what_does_not_fit_waits_for_the_next_turn(self):
        self.put("one | %s/out.txt | 2 | sleep 1.2" % self.d, "two | %s/out.txt | 2 | echo two >> %s/log" % (self.d, self.d))
        self.assertEqual(self.turn(3), 3)
        self.assertEqual(self.log(), [])
        self.assertEqual(self.turn(3), 0)
        self.assertEqual(self.log(), ["two"])

    def test_a_long_one_goes_on_in_the_next_turn(self):
        self.put("long | %s/out.txt | 0 | sh -c 'echo x >> %s/log; [ $(wc -l < %s/log) -ge 3 ] || exit 3' --" % (self.d, self.d, self.d), "end | %s/out.txt | 2 | echo end >> %s/log" % (self.d, self.d))
        self.assertEqual(self.turn(100), 3)
        self.assertEqual(self.turn(100, "turns.sh"), 0)
        self.assertEqual(self.log(), ["x", "x", "x", "end"])
        self.assertIn("in 3 pieces", open(os.path.join(self.d, "done", "long")).read())

    def test_what_breaks_is_said_and_the_rest_is_done(self):
        self.put("bad | %s/out.txt | 5 | sh -c 'exit 7'" % self.d, "good | %s/out.txt | 5 | echo good >> %s/log" % (self.d, self.d))
        self.assertEqual(self.turn(100), 0)
        self.assertIn("bad ended badly (7)", self.said)
        self.assertEqual(self.log(), ["good"])
        self.assertIn("code 7", open(os.path.join(self.d, "done", "bad")).read())

    def test_an_endless_one_is_ended(self):
        self.put("endless | %s/out.txt | 1 | sleep 60" % self.d)
        t = time.time()
        self.assertEqual(self.turn(100), 0)
        self.assertLess(time.time() - t, 10)
        self.assertIn("code 124", open(os.path.join(self.d, "done", "endless")).read())


if __name__ == "__main__":
    unittest.main()
