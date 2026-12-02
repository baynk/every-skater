"""Tests for tools/audio/mix_check.py. Run:
  .venv/bin/python -I tools/audio/tests/test_mix_check.py
Written before mix_check.py."""
import sys, unittest
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import mix_check as mc

SR = 48000
RNG = np.random.default_rng(3)


def noise(secs, db):
    x = RNG.standard_normal(int(secs * SR))
    return x * 10 ** (db / 20)


def burst(x, t, secs, db):
    a = int(t * SR)
    n = int(secs * SR)
    x[a:a + n] += RNG.standard_normal(n) * 10 ** (db / 20)
    return x


class Over(unittest.TestCase):
    def test_a_burst_twenty_over_the_bed(self):
        x = burst(noise(4, -50), 2.0, 0.06, -30)
        e = mc.envelope(x)
        self.assertAlmostEqual(mc.over_bed(e, 2.0), 20, delta=2.0)

    def test_nothing_there_is_near_nothing(self):
        e = mc.envelope(noise(4, -40))
        self.assertLess(mc.over_bed(e, 2.0), 3.0)

    def test_a_little_late_is_still_found(self):
        x = burst(noise(4, -50), 2.05, 0.06, -25)
        self.assertGreater(mc.over_bed(mc.envelope(x), 2.0), 20)

    def test_early_noise_is_not_it(self):
        x = burst(noise(4, -50), 1.80, 0.06, -20)
        self.assertLess(mc.over_bed(mc.envelope(x), 2.0), 4.0)


class Air(unittest.TestCase):
    def test_wheels_stop_in_the_air(self):
        x = noise(4, -60)
        a, b = int(1.0 * SR), int(2.0 * SR)
        x[:a] += RNG.standard_normal(a) * 10 ** (-36 / 20)
        e = mc.envelope(x)
        self.assertAlmostEqual(mc.air_drop(e, 1.0, 1.6), 24, delta=2.5)


class Gaps(unittest.TestCase):
    def test_late_is_measured(self):
        x = burst(noise(4, -60), 2.030, 0.05, -20)
        self.assertAlmostEqual(mc.lag(mc.envelope(x), 2.0), 0.030, delta=0.008)

    def test_on_time(self):
        x = burst(noise(4, -60), 2.0, 0.05, -20)
        self.assertLess(abs(mc.lag(mc.envelope(x), 2.0)), 0.008)


class Films(unittest.TestCase):
    """A run of ours is measured as the films are: rolling, a pop, nothing in the air, a landing, a push."""

    def test_pop_air_and_landing(self):
        x = noise(8, -60)
        for a, b in ((0.0, 3.0), (3.5, 8.0)):
            x[int(a * SR):int(b * SR)] += RNG.standard_normal(int(b * SR) - int(a * SR)) * 10 ** (-40 / 20)
        burst(x, 3.0, 0.05, -20)
        burst(x, 3.5, 0.05, -16)
        burst(x, 6.2, 0.10, -34)
        ev = [{"e": "pop", "frame": 180, "surf": "smooth"}, {"e": "land", "frame": 210, "surf": "smooth", "impact": 3.9}, {"e": "push", "frame": 360}]
        rows = mc.film_rows(mc.envelope(x), mc.band_env(x), ev)
        pop = next(r for r in rows if r["kind"] == "pop")
        self.assertAlmostEqual(pop["pop_over"], 20, delta=2.5)
        self.assertAlmostEqual(pop["land_over_roll"], 24, delta=2.5)
        self.assertAlmostEqual(pop["air_drop"], 20, delta=3.0)
        self.assertAlmostEqual(next(r for r in rows if r["kind"] == "land")["land_over_after"], 24, delta=2.5)
        self.assertAlmostEqual(next(r for r in rows if r["kind"] == "push")["push_over"], 8, delta=2.5)

    def test_a_grind_against_the_rolling(self):
        x = noise(8, -60)
        for a, b, db in ((0.0, 3.0, -40), (3.4, 4.6, -30), (5.0, 8.0, -40)):
            x[int(a * SR):int(b * SR)] += RNG.standard_normal(int(b * SR) - int(a * SR)) * 10 ** (db / 20)
        burst(x, 3.0, 0.05, -20)
        burst(x, 3.4, 0.05, -22)
        ev = [{"e": "pop", "frame": 180}, {"e": "lock", "frame": 204, "surf": "steel", "kind": "rail"}, {"e": "grind_end", "frame": 276}, {"e": "land", "frame": 300}]
        row = next(r for r in mc.film_rows(mc.envelope(x), mc.band_env(x), ev) if r["kind"] == "pop")
        self.assertAlmostEqual(row["grind_over_roll"], 10, delta=1.5)
        self.assertAlmostEqual(row["lock_over"], 18, delta=2.5)


if __name__ == "__main__":
    unittest.main()
