#!/usr/bin/env python3
"""tools/gpu.py: never more than two at once, whatever comes together; a turn whose process is gone is free.

  .venv/bin/python tools/tests/test_gpu.py
"""
import os
import subprocess
import sys
import tempfile
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(os.path.dirname(HERE), "gpu.py")


class Turns(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.env = dict(os.environ, GPU_TURNS=os.path.join(self.d, "turns"), GPU_N="2")

    def start(self, *cmd, wait="60"):
        return subprocess.Popen([sys.executable, TOOL, "run", "--wait", wait, "--", *cmd], env=self.env, stderr=subprocess.PIPE, stdout=subprocess.PIPE, text=True)

    def test_never_more_than_two(self):
        code = "import os,sys,time; d=sys.argv[1]; p=os.path.join(d,'in%d'%os.getpid()); open(p,'w').close(); n=len([f for f in os.listdir(d) if f.startswith('in')]); open(os.path.join(d,'saw%d_%d'%(n,os.getpid())),'w').close(); time.sleep(0.4); os.remove(p)"
        ps = [self.start(sys.executable, "-c", code, self.d) for _ in range(8)]
        for p in ps:
            self.assertEqual(p.wait(60), 0)
            p.communicate()
        saw = [int(f[3:].split("_")[0]) for f in os.listdir(self.d) if f.startswith("saw")]
        self.assertEqual(len(saw), 8)
        self.assertLessEqual(max(saw), 2)

    def test_code_and_turn_come_back(self):
        p = self.start(sys.executable, "-c", "import sys; sys.exit(7)")
        self.assertEqual(p.wait(30), 7)
        p.communicate()
        r = subprocess.run([sys.executable, TOOL, "who"], env=self.env, capture_output=True, text=True)
        self.assertEqual(r.stdout.strip(), "nobody")

    def test_a_dead_owner_is_nobody(self):
        sys.path.insert(0, os.path.dirname(TOOL))
        q = subprocess.run([sys.executable, "-c", "import os,sys; sys.path.insert(0,%r); import gpu; a=gpu.take('a'); b=gpu.take('b'); print(os.getpid())" % os.path.dirname(TOOL)], env=self.env, capture_output=True, text=True)
        self.assertTrue(q.stdout.strip().isdigit(), q.stderr)
        t0 = time.time()
        p = self.start(sys.executable, "-c", "pass", wait="10")
        self.assertEqual(p.wait(20), 0)
        p.communicate()
        self.assertLess(time.time() - t0, 8.0)

    def test_one_that_does_nothing_does_not_hold_the_others_up(self):
        # (Nov 27 05:06: two games that hung had both turns, and everybody who draws waited an hour)
        self.env["GPU_IDLE"] = "2"
        a = [self.start(sys.executable, "-c", "import time; time.sleep(12)") for _ in range(2)]
        time.sleep(.6)
        t0 = time.time()
        p = self.start(sys.executable, "-c", "pass", wait="10")
        self.assertEqual(p.wait(20), 0)
        p.communicate()
        self.assertGreater(time.time() - t0, 1.5)
        for q in a:
            q.terminate()
            q.wait(20)
            q.communicate()

    def test_two_that_work_hold_the_third_up(self):
        self.env["GPU_IDLE"] = "2"
        a = [self.start(sys.executable, "-c", "import time; t=time.time()\nwhile time.time()-t<6: pass") for _ in range(2)]
        time.sleep(.6)
        p = self.start(sys.executable, "-c", "pass", wait="3")
        self.assertEqual(p.wait(20), 75)
        p.communicate()
        for q in a:
            q.wait(30)
            q.communicate()

    def test_a_turn_from_before_whose_number_is_somebody_elses_is_free(self):
        d = os.path.join(self.d, "turns")
        os.makedirs(d)
        other = subprocess.Popen([sys.executable, "-c", "import time; t=time.time()\nwhile time.time()-t<15: pass"])
        for i in range(2):
            f = os.path.join(d, "turn%d.json" % i)
            with open(f, "w") as g:
                g.write('{"pid": %d, "what": "old", "since": "05:25:12"}' % other.pid)
            os.utime(f, (time.time() - 3600, time.time() - 3600))
        p = self.start(sys.executable, "-c", "pass", wait="4")
        self.assertEqual(p.wait(20), 0)
        p.communicate()
        other.terminate()
        other.wait()

    def test_no_turn_starts_nothing(self):
        a = [self.start(sys.executable, "-c", "import time; time.sleep(4)") for _ in range(2)]
        time.sleep(1.0)
        mark = os.path.join(self.d, "started")
        p = self.start(sys.executable, "-c", "open(%r,'w').close()" % mark, wait="1")
        self.assertEqual(p.wait(20), 75)
        self.assertFalse(os.path.exists(mark))
        self.assertIn("nothing was started", p.communicate()[1])
        for q in a:
            q.wait(20)
            q.communicate()


if __name__ == "__main__":
    unittest.main(verbosity=1)
