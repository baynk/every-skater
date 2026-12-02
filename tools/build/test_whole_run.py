"""Tests of tools/build/whole_run.py (what it calls clean).   .venv/bin/python -I tools/build/test_whole_run.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import whole_run as w


class T(unittest.TestCase):
    def test_errors_are_found(self):
        self.assertEqual(w.errors("ok\nERROR: x\n   at: y\nSCRIPT ERROR: z\n"), ["ERROR: x", "SCRIPT ERROR: z"])
        self.assertEqual(w.errors("REPLAY 3 events\n"), [])

    def test_whole_runs_are_counted_from_the_marks(self):
        # title, setup, run, result, title, run (left by the pause), run, result
        m = [["title", 0], ["run", 900], ["result", 8300], ["run", 9000], ["title", 9500], ["run", 9600], ["result", 17000]]
        self.assertEqual(w.whole_runs(m, [1 / 60 * 1000] * 20000), [round(7400 / 60, 1), round(7400 / 60, 1)])

    def test_a_run_that_is_paused_goes_on(self):
        m = [["run", 0], ["pause", 600], ["run", 700], ["result", 7900]]
        self.assertEqual(len(w.whole_runs(m, [1 / 60 * 1000] * 8000)), 1)

    def test_one_result_without_a_run_is_no_run(self):
        self.assertEqual(w.whole_runs([["result", 10]], [16.0] * 20), [])

    def test_the_verdict_needs_everything(self):
        good = {"ended": True, "errors": [], "crash_reports": [], "runs": [123.0], "unseen": 0, "replay_seen": True}
        self.assertTrue(w.clean(good))
        for k, v in (("ended", False), ("errors", ["ERROR: a"]), ("crash_reports", ["x.ips"]), ("runs", []), ("runs", [80.0]), ("unseen", 5), ("replay_seen", False)):
            self.assertFalse(w.clean(dict(good, **{k: v})), k)


if __name__ == "__main__":
    unittest.main()
