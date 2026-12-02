#!/usr/bin/env python3
"""Tests for the tidying up of finished segments (written before prune.py).

  .venv/bin/python -I tools/track/tests/test_prune.py
"""
import os
import sys
import tempfile
import unittest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import prune


def put(root, *paths):
    for p in paths:
        p = os.path.join(root, p)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write("x" * 5000)


def left(root):
    return sorted(os.path.relpath(os.path.join(d, f), root) for d, _, fs in os.walk(root) for f in fs)


class TestPrune(unittest.TestCase):
    def test_only_what_a_script_draws_again(self):
        """Pictures taken out of the film and check pictures go; points, fits, boxes, marks set by hand and older results stay."""
        with tempfile.TemporaryDirectory() as d:
            keep = ["a/cam.json", "a/det.json", "a/first/fused.npz", "a/first/track.jpg", "a/fit.npz", "a/fused.npz", "a/pose_raw.npz", "a/prompts.json", "loose.jpg"]
            go = ["a/f/000001.jpg", "a/f/000002.jpg", "a/fit.jpg", "a/fuse.jpg", "a/sam.jpg", "a/track.jpg", "b/f/000009.jpg"]
            put(d, *keep, *go)
            gone = prune.prune(d)
            self.assertEqual(left(d), keep)
            self.assertEqual(sorted(os.path.relpath(p, d) for p, _ in gone), go)
            self.assertGreaterEqual(sum(b for _, b in gone), 7 * 5000)
            self.assertFalse(os.path.exists(os.path.join(d, "b", "f")))
            self.assertEqual(prune.prune(d), [])

    def test_never_through_a_link(self):
        with tempfile.TemporaryDirectory() as d:
            put(d, "film/000001.jpg")
            os.makedirs(os.path.join(d, "seg", "a"))
            os.symlink(os.path.join(d, "film"), os.path.join(d, "seg", "a", "f"))
            os.symlink(os.path.join(d, "film"), os.path.join(d, "seg", "b"))
            self.assertEqual(prune.prune(os.path.join(d, "seg")), [])
            self.assertEqual(left(os.path.join(d, "film")), ["000001.jpg"])

    def test_not_what_a_program_still_uses(self):
        with tempfile.TemporaryDirectory() as d:
            put(d, "a/f/000001.jpg", "b/f/000001.jpg")
            gone = prune.prune(d, busy={os.path.join(d, "a")})
            self.assertEqual([os.path.relpath(p, d) for p, _ in gone], ["b/f/000001.jpg"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
