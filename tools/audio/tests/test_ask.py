"""Tests for tools/audio/ask.py (cutting and mixing; the listening model itself is tested in test_listen.py). Run:
  .venv/bin/python -I tools/audio/tests/test_ask.py"""
import sys, tempfile, unittest
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import ask

SR = 48000


class Cut(unittest.TestCase):
    def test_stretches(self):
        got = list(ask.stretches(np.arange(SR * 35), 10, 10, 1.0))
        self.assertEqual([t for t, _ in got], [1.0, 11.0, 21.0])
        self.assertTrue(all(len(x) == 10 * SR for _, x in got))
        self.assertEqual(got[1][1][0], 11 * SR)

    def test_nothing_shorter_than_asked(self):
        self.assertEqual(list(ask.stretches(np.zeros(SR * 9), 10, 10, 0.0)), [])


class Mix(unittest.TestCase):
    def test_gains_and_ceiling(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            for what, v in (("skate", 0.5), ("place", 0.1), ("music", 0.4)):
                sf.write(d / f"a_{what}.wav", np.full((SR, 2), v), SR, subtype="FLOAT")
            x = ask.mixed(d / "a.wav", {"skate": -6.0206, "place": 0.0})
            self.assertAlmostEqual(float(np.ravel(x)[SR // 2]), 0.35, places=3)
            y = ask.mixed(d / "a.wav", {"skate": 0.0, "place": 0.0, "music": 6.0206})
            self.assertAlmostEqual(float(np.ravel(y).max()), 10 ** (-1 / 20), places=3)


if __name__ == "__main__":
    unittest.main()
