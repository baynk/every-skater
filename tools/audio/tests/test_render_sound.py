"""Tests for tools/audio/render_sound.py: how the game is started (the rendering itself is heard by mix_check.py and listening_round2.py). Run:
  .venv/bin/python -I tools/audio/tests/test_render_sound.py"""
import sys, unittest
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import render_sound as rs


class Command(unittest.TestCase):
    def test_a_film_in_a_window(self):
        c = rs.command(["godot", "--path", "/g"], "/t/m.avi", ["--tape=/t/tape.json"])
        self.assertEqual(c[:3], ["godot", "--path", "/g"])
        self.assertEqual(c[c.index("--write-movie") + 1], "/t/m.avi")
        self.assertIn("--windowed", c[:c.index("--")])
        self.assertNotIn("--headless", c)
        self.assertEqual(c[c.index("--") + 1:], ["--tape=/t/tape.json"])

    def test_where_no_window_opens_it_is_drawn_without_one(self):
        c = rs.command(["godot", "--path", "/g", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy"], "/t/m.avi", ["--tape=/t/tape.json"])
        self.assertEqual(c[3:8], ["--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy"])
        self.assertIn("--write-movie", c)

    def test_live_there_is_no_film_and_nothing_is_drawn(self):
        c = rs.command(["godot", "--path", "/g", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy"], "/t/m.avi", ["--tape=/t/tape.json"], live=True)
        self.assertEqual(c[:6], ["godot", "--path", "/g", "--headless", "--max-fps", "60"])
        self.assertNotIn("--write-movie", c)
        self.assertNotIn("--embedded", c)
        self.assertEqual(c[c.index("--") + 1:], ["--tape=/t/tape.json", "--mix=1"])


class Heard(unittest.TestCase):
    def test_the_stems_are_put_together_with_the_settings(self):
        import soundfile as sf, tempfile
        with tempfile.TemporaryDirectory() as d:
            for k, v in (("skate", 0.1), ("place", 0.2), ("music", 0.4)):
                sf.write(Path(d) / (k + ".wav"), np.full((480, 2), v), 48000, subtype="FLOAT")
            x, sr = rs.heard(d)
        self.assertEqual(sr, 48000)
        self.assertAlmostEqual(float(x[0, 0]), 0.1 * 10 ** (-1.8 / 20) + 0.2 * 10 ** (-1.8 / 20) + 0.4 * 10 ** (-6.2 / 20), places=5)


if __name__ == "__main__":
    unittest.main()


def test_ours_without_music_is_the_skating_and_the_place_as_the_settings_have_them(tmp_path):
    import numpy as np
    import soundfile as sf
    import render_sound as R
    r = np.random.default_rng(0)
    a, b = 0.2 * r.standard_normal((48000, 2)), 0.1 * r.standard_normal((47000, 2))
    sf.write(tmp_path / "x_skate.wav", a, 48000)
    sf.write(tmp_path / "x_place.wav", b, 48000)
    p = R.bare(tmp_path, "x")
    assert p.name == "x_bare.wav"
    y, sr = sf.read(p)
    n = 47000
    want = (a[:n] * 10 ** (R.SETTINGS["skate"] / 20) + b[:n] * 10 ** (R.SETTINGS["place"] / 20))
    assert sr == 48000 and len(y) == n and np.abs(y - want).max() < 1e-3


def test_what_is_too_loud_is_turned_down_as_a_whole(tmp_path):
    import numpy as np
    import soundfile as sf
    import render_sound as R
    x = np.ones((4800, 2)) * 0.9
    sf.write(tmp_path / "x_skate.wav", x, 48000)
    sf.write(tmp_path / "x_place.wav", x, 48000)
    y, _ = sf.read(R.bare(tmp_path, "x"))
    assert np.abs(y).max() <= 0.99 and np.abs(y[100] - y[2000]).max() < 1e-3
