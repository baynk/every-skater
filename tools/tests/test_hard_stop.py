"""The hard stop moves later by exactly the time the move to the MacBook takes (Ryan, Nov 26 2026).
Run: python3 -m unittest tools/tests/test_hard_stop.py   (or pytest; standard library only, works with Python 3.9)"""
import datetime as dt
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
PROG = os.path.join(HERE, "..", "check", "hard_stop.py")
sys.path.insert(0, os.path.join(HERE, "..", "check"))
import hard_stop  # noqa: E402

UTC = dt.timezone.utc


def run(*args):
    return subprocess.run([sys.executable, PROG, *args], capture_output=True, text=True)


class HardStop(unittest.TestCase):
    def test_the_two_fixed_moments(self):
        # Ryan's "I'm moving this project" came at 23:19:23 CET; the stop was Wed Dec 2 04:08 CET
        self.assertEqual(hard_stop.BEGAN, dt.datetime(2026, 11, 26, 22, 19, 23, tzinfo=UTC))
        self.assertEqual(hard_stop.OLD_STOP, dt.datetime(2026, 12, 2, 3, 8, 0, tzinfo=UTC))

    def test_later_by_exactly_the_time_of_the_move(self):
        resumed = dt.datetime(2026, 11, 27, 8, 0, 0, tzinfo=UTC)           # 9 h 40 min 37 s after it began
        self.assertEqual(hard_stop.new_stop(resumed) - hard_stop.OLD_STOP, dt.timedelta(hours=9, minutes=40, seconds=37))
        self.assertEqual(hard_stop.new_stop(resumed), dt.datetime(2026, 12, 2, 12, 48, 37, tzinfo=UTC))

    def test_a_move_of_no_time_moves_nothing(self):
        self.assertEqual(hard_stop.new_stop(hard_stop.BEGAN), hard_stop.OLD_STOP)

    def test_nobody_resumes_before_it_began(self):
        with self.assertRaises(ValueError):
            hard_stop.new_stop(hard_stop.BEGAN - dt.timedelta(seconds=1))

    def test_the_moment_is_kept_once_and_never_changed(self):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "resumed_at.txt")
            a = hard_stop.mark(f, dt.datetime(2026, 11, 27, 8, 0, 0, tzinfo=UTC))
            b = hard_stop.mark(f, dt.datetime(2026, 11, 28, 8, 0, 0, tzinfo=UTC))
            self.assertEqual(a, b)
            self.assertEqual(hard_stop.kept(f), dt.datetime(2026, 11, 27, 8, 0, 0, tzinfo=UTC))

    def test_not_resumed_yet_says_so_and_keeps_nothing(self):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "resumed_at.txt")
            r = run("--file", f)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("not resumed yet", r.stdout)
            self.assertFalse(os.path.exists(f))

    def test_the_first_command_on_the_macbook(self):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "resumed_at.txt")
            r = run("--file", f, "--resumed")
            self.assertEqual(r.returncode, 0, r.stderr)
            first = open(f).read()
            self.assertIn("new hard stop", r.stdout)
            r2 = run("--file", f, "--resumed")
            self.assertEqual(open(f).read(), first)
            self.assertEqual([x for x in r.stdout.splitlines() if "new hard stop" in x], [x for x in r2.stdout.splitlines() if "new hard stop" in x])


if __name__ == "__main__":
    unittest.main()
