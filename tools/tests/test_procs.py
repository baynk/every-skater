#!/usr/bin/env python3
"""tools/procs.py beside what is known.   .venv/bin/python -m pytest -q tools/tests/test_procs.py"""
import os
import subprocess
import sys
import time
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import procs


class Procs(unittest.TestCase):
    def test_alive_dead_zombie(self):
        p = subprocess.Popen(["sleep", "5"])
        self.assertTrue(procs.alive(p.pid))
        self.assertIn(p.pid, procs.children(os.getpid()))
        self.assertIn(p.pid, procs.pids())
        p.terminate()
        time.sleep(.3)
        self.assertFalse(procs.alive(p.pid), "a zombie is not alive")
        p.wait()
        self.assertFalse(procs.alive(p.pid))

    def test_a_number_given_to_another_process_is_not_the_same_one(self):
        # (Nov 27 15:48: a turn of the card from before the restart was held by process 33110, which by then was somebody else)
        p = subprocess.Popen(["sleep", "5"])
        t = procs.started(p.pid)
        self.assertLess(abs(t - time.time()), 2.0)
        self.assertTrue(procs.same(p.pid, time.time()))
        self.assertFalse(procs.same(p.pid, time.time() - 60.0), "it began after the turn was taken")
        p.terminate()
        p.wait()
        self.assertFalse(procs.same(p.pid, time.time()))

    def test_family_and_time(self):
        p = subprocess.Popen(["sh", "-c", "%s -c 'import time; t=time.time()\nwhile time.time()-t<1.2: pass' & sleep 3; wait" % sys.executable])
        time.sleep(1.8)
        self.assertGreaterEqual(len(procs.family(p.pid)), 2)
        self.assertGreater(procs.used(p.pid) + 0.0, 0.0)
        p.terminate()
        p.wait()
        q = subprocess.Popen([sys.executable, "-c", "import time; t=time.time()\nwhile time.time()-t<3: pass"])
        time.sleep(2.9)
        u = procs.used(q.pid)
        _, _, ru = os.wait4(q.pid, 0)
        self.assertAlmostEqual(u, ru.ru_utime + ru.ru_stime, delta=0.25)
        self.assertGreater(u, 0.1)


if __name__ == "__main__":
    unittest.main()
