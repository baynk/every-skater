#!/usr/bin/env python3
"""mem.py: how many shares the memory has room for.   python3 tools/prove/test_mem.py"""
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mem  # noqa: E402


class T(unittest.TestCase):
    def test_four_while_there_is_room_and_three_when_it_gets_tight(self):
        # (free %, macOS's pressure level, MB a second swapped out)
        self.assertEqual(mem.shares(4, 47, 1, 0.0), 4)
        self.assertEqual(mem.shares(4, 31, 1, 4.0), 4)
        self.assertEqual(mem.shares(4, 29, 1, 0.0), 3)            # well before the gate stops (20 %)
        self.assertEqual(mem.shares(4, 47, 2, 0.0), 3)
        self.assertEqual(mem.shares(4, 47, 1, 8.0), 3)
        self.assertEqual(mem.shares(2, 10, 4, 99.0), 2)           # fewer than three were asked for: those

    def test_it_reads_what_it_is_given(self):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "now")
            for text, n in (("47 1 0", "4"), ("25 1 0", "3")):
                with open(f, "w") as o:
                    o.write(text)
                p = subprocess.run([sys.executable, os.path.join(HERE, "mem.py"), "--shares", "4"], capture_output=True, text=True, env=dict(os.environ, PROVE_MEM_FILE=f), timeout=20)
                self.assertEqual(p.stdout.strip(), n)

    def test_what_the_programs_of_a_run_hold(self):
        p = subprocess.Popen([sys.executable, "-c", "import time; x = bytearray(60_000_000); time.sleep(20)"])
        try:
            import time
            time.sleep(1.5)
            n, most, total = mem.held(p.pid)
            self.assertGreaterEqual(n, 1)
            self.assertGreater(most, 55.0)
            self.assertGreaterEqual(total, most)
        finally:
            p.kill()
            p.wait()
        self.assertEqual(mem.held(p.pid)[0], 0)


if __name__ == "__main__":
    unittest.main()
