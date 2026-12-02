"""Tests for tools/audio/alib.py. Run:
  .venv/bin/python -I tools/audio/tests/test_alib.py
Written before alib.py."""
import sys, tempfile, unittest
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib

SR = 48000


def tone(f, dur, amp=0.5, sr=SR):
    return amp * np.sin(2 * np.pi * f * np.arange(int(dur * sr)) / sr)


class Load(unittest.TestCase):
    def test_resample_and_mono(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "a.wav"
            x = tone(1000, 1.0, sr=44100)
            sf.write(p, np.stack([x, x], 1), 44100)
            y = alib.load(p)
            self.assertEqual(y.ndim, 1)
            self.assertAlmostEqual(len(y) / SR, 1.0, delta=0.002)
            f = np.fft.rfftfreq(len(y), 1 / SR)[np.argmax(np.abs(np.fft.rfft(y)))]
            self.assertAlmostEqual(f, 1000, delta=2)

    def test_segment(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "a.wav"
            sf.write(p, np.concatenate([np.zeros(SR), tone(500, 1.0)]), SR)
            y = alib.load(p, start=1.0, dur=0.5)
            self.assertAlmostEqual(len(y) / SR, 0.5, delta=0.002)
            self.assertGreater(np.sqrt(np.mean(y ** 2)), 0.3)

    def test_stereo(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "a.wav"
            sf.write(p, np.stack([tone(300, 0.5), 0 * tone(300, 0.5)], 1), SR)
            y = alib.load(p, mono=False)
            self.assertEqual(y.shape[1], 2)


class Filt(unittest.TestCase):
    def test_highpass(self):
        lo = alib.highpass(tone(30, 1.0), 90)
        hi = alib.highpass(tone(1000, 1.0), 90)
        rms = lambda z: np.sqrt(np.mean(z[SR // 4:-SR // 4] ** 2))
        self.assertLess(20 * np.log10(rms(lo) / rms(tone(30, 1.0))), -20)
        self.assertAlmostEqual(20 * np.log10(rms(hi) / rms(tone(1000, 1.0))), 0, delta=0.5)

    def test_highpass_is_zero_latency_for_onsets(self):
        x = np.zeros(SR)
        x[SR // 2] = 1
        y = alib.highpass(x, 60)
        self.assertLessEqual(abs(int(np.argmax(np.abs(y))) - SR // 2), 2)


class Shape(unittest.TestCase):
    def test_fades(self):
        y = alib.fade(np.ones(SR // 4), 0.003, 0.005)
        self.assertEqual(y[0], 0)
        self.assertAlmostEqual(y[-1], 0, delta=1e-6)
        self.assertTrue(np.all(np.diff(y[: int(0.003 * SR)]) >= 0))
        self.assertEqual(y[SR // 8], 1)

    def test_peak(self):
        y = alib.peak_norm(0.2 * tone(440, 0.3), -3.0)
        self.assertAlmostEqual(alib.dbfs_peak(y), -3.0, delta=0.05)


class Loop(unittest.TestCase):
    def test_seam(self):
        rng = np.random.default_rng(1)
        x = np.cumsum(rng.standard_normal(SR * 4)) * 0.0  # placeholder, replaced below
        x = alib.highpass(rng.standard_normal(SR * 4) * 0.1, 60)
        y = alib.make_loop(x, xfade=0.5)
        seam = abs(y[0] - y[-1])
        typical = np.percentile(np.abs(np.diff(y)), 99.5)
        self.assertLess(seam, typical)
        w = SR // 10
        join = np.concatenate([y[-w:], y[:w]])
        self.assertLess(abs(20 * np.log10(np.sqrt(np.mean(join ** 2)) / np.sqrt(np.mean(y ** 2)))), 1.5)
        self.assertLess(alib.seam_jump(y), 1.5)

    def test_seam_detects_bad_loop(self):
        t = np.linspace(0, 1, SR)
        bad = np.random.default_rng(0).standard_normal(SR) * (0.01 + 0.5 * t)
        self.assertGreater(alib.seam_jump(bad), 3.0)

    def test_periodicity(self):
        rng = np.random.default_rng(2)
        env = np.repeat(rng.uniform(0.2, 1.0, 20), SR // 20)
        one = rng.standard_normal(len(env)) * env * 0.1
        rep = np.tile(one, 8)
        rnd = np.concatenate([rng.standard_normal(SR) * np.repeat(rng.uniform(0.2, 1.0, 20), SR // 20) * 0.1 for _ in range(8)])
        self.assertGreater(alib.periodicity(rep)["peak"], 0.7)
        self.assertLess(alib.periodicity(rnd)["peak"], 0.5)


class Measure(unittest.TestCase):
    def test_centroid(self):
        self.assertAlmostEqual(alib.centroid(tone(1000, 1.0)), 1000, delta=60)

    def test_lufs(self):
        self.assertAlmostEqual(alib.lufs(tone(997, 3.0, amp=1.0)), -3.0, delta=0.4)

    def test_lufs_short(self):
        # shorter than one 400 ms block must still give a number
        self.assertTrue(np.isfinite(alib.lufs(tone(997, 0.15))))

    def test_onsets(self):
        x = np.random.default_rng(3).standard_normal(SR * 2) * 0.001
        for t in (0.5, 1.2):
            i = int(t * SR)
            n = int(0.05 * SR)
            x[i:i + n] += np.random.default_rng(4).standard_normal(n) * np.exp(-np.arange(n) / (0.008 * SR)) * 0.5
        on = alib.onsets(x)
        for t in (0.5, 1.2):
            self.assertTrue(any(abs(o - t) < 0.006 for o in on), (t, on))
        self.assertLessEqual(len(on), 4)

    def test_clipping(self):
        x = tone(200, 1.0, amp=1.4)
        self.assertGreater(alib.clip_runs(np.clip(x, -1, 1)), 10)
        self.assertEqual(alib.clip_runs(tone(200, 1.0, amp=0.7)), 0)


class Shelf(unittest.TestCase):
    def test_it_lifts_what_lies_over_it_and_leaves_the_rest(self):
        for f, want in ((150, 0.0), (400, 0.2), (6000, 8.0), (12000, 8.0)):
            x = tone(f, 1.0, 0.1)
            y = alib.shelf(x, 1500, 8.0)[SR // 4:]
            got = 20 * np.log10(np.std(y) / np.std(x[SR // 4:]))
            self.assertAlmostEqual(got, want, delta=0.4, msg="%d Hz" % f)

    def test_a_loop_stays_a_loop(self):
        n = SR
        x = 0.2 * np.sin(2 * np.pi * 100 * np.arange(n) / SR) + 0.02 * np.random.default_rng(1).standard_normal(n)
        y = alib.shelf(x, 1500, 9.0, loop=True)
        self.assertEqual(len(y), n)
        # the same as the middle of a long repetition
        z = alib.shelf(np.tile(x, 6), 1500, 9.0)[4 * n:5 * n]
        self.assertLess(np.max(np.abs(y - z)), 1e-4)


if __name__ == "__main__":
    unittest.main()
