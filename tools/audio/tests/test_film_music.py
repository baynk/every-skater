"""Tests for tools/audio/film_music.py (no model). Run: .venv/bin/python -I tools/audio/tests/test_film_music.py"""
import sys, unittest
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import film_music as fm

SR = fm.SR


class Facts(unittest.TestCase):
    def test_share_alike_is_told_from_the_rest(self):
        self.assertTrue(fm.free({"licence": "CC BY 4.0"}))
        self.assertTrue(fm.free({"licence": "CC BY 3.0 (4.0 on Bandcamp)"}))
        self.assertFalse(fm.free({"licence": "CC BY-SA 4.0"}))
        self.assertFalse(fm.free({"licence": "CC BY 4.0 (BY-SA 4.0 on Bandcamp)"}))

    def test_settings_to_decibels(self):
        self.assertAlmostEqual(fm.setting_db(10), 0.0, 3)
        self.assertAlmostEqual(fm.setting_db(7), -6.2, 1)
        self.assertAlmostEqual(fm.setting_db(5), -12.04, 1)

    def test_the_start_puts_the_last_hit_at_the_end(self):
        self.assertAlmostEqual(fm.start_for(185.18, 120.0), 65.18)
        self.assertEqual(fm.start_for(100.0, 120.0), 0.0)

    def test_the_last_hit_is_found_and_not_its_ring(self):
        # a click every half second until 8.0, the last one rings on
        x = np.zeros(11 * SR)
        rng = np.random.default_rng(1)
        for i in range(1, 17):
            a = int(i * 0.5 * SR)
            x[a:a + int(0.08 * SR)] += 0.3 * rng.standard_normal(int(0.08 * SR)) * np.exp(-np.linspace(0, 4, int(0.08 * SR)))
        a = int(8.0 * SR)
        x[a:] += 0.1 * np.sin(2 * np.pi * 220 * np.arange(len(x) - a) / SR) * np.exp(-np.arange(len(x) - a) / SR * 1.5)
        self.assertAlmostEqual(fm.last_hit(x), 8.0, delta=0.06)

    def test_levels_over_time(self):
        x = np.concatenate([0.01 * np.ones(SR * 10), 0.1 * np.ones(SR * 10)]) * np.sign(np.random.default_rng(2).standard_normal(SR * 20))
        v = fm.profile(x, 10.0)
        self.assertEqual(len(v), 2)
        self.assertAlmostEqual(v[1] - v[0], 20.0, delta=1.0)

    def test_the_table_of_answers(self):
        q = lambda t, lev, p, m: {"track": t, "level": lev, "at": "a@1", "p": [p, 0.0, 0.0, 1 - p], "music": m, "rest": -26.0}
        t = fm.table([q("", 0, 0.9, None), q("erik", 7, 0.8, -36.0), q("erik", 7, 0.4, -34.0)])
        self.assertIn("| no music | - | - | 1 | 0.90 | 0.90 | 0 | 0.10 |", t)
        self.assertIn("| erik | 7 | 9.0 | 2 | 0.60 | 0.40 | 1 | 0.40 |", t)

    def test_how_much_a_hit_is_lowered(self):
        rng = np.random.default_rng(3)
        x = 0.01 * rng.standard_normal(SR * 4)
        for t in (1.0, 2.0, 3.0):
            a = int(t * SR)
            x[a:a + 480] += 0.5 * np.exp(-np.linspace(0, 5, 480))
        y = x * 2.0
        a = int(2.0 * SR)
        y[a:a + 960] *= 0.5                       # the second one is held down by 6 dB
        low = fm.lowered(x, y, [1.0, 2.0, 3.0], 6.0206)
        self.assertEqual(len(low), 3)
        self.assertAlmostEqual(low[0], 0.0, delta=0.05)
        self.assertAlmostEqual(low[1], 6.02, delta=0.1)

    def test_a_gain_alone_changes_nothing_and_a_limiter_only_what_is_too_loud(self):
        x = 0.05 * np.random.default_rng(4).standard_normal(SR * 3)
        x[SR:SR + 200] += 0.6
        y = fm.louder(x, 0.0)
        self.assertEqual(len(y), len(x))
        self.assertLess(np.max(np.abs(y - x)), 1e-3)
        z = fm.louder(x, 9.0)
        self.assertLess(20 * np.log10(np.max(np.abs(z))), -0.9)
        quiet = slice(2 * SR, 3 * SR)
        self.assertAlmostEqual(20 * np.log10(np.std(z[quiet]) / np.std(x[quiet])), 9.0, delta=0.1)


if __name__ == "__main__":
    unittest.main()
