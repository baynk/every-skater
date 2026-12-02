#!/usr/bin/env python3
"""tools/film/one_run.py: the song's last blow comes when the last trick lands, in what is drawn (the run begins LEAD s into that)."""
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "film"))
import one_run as o


class OneRun(unittest.TestCase):
    D = {"seconds": 120, "tricks": [{"t0": 100.0, "t1": 101.0, "full": 400, "name": "early"}, {"t0": 116.0, "t1": 117.5, "full": 600, "name": "big"}, {"t0": 118.0, "t1": 118.4, "full": 12, "name": "small"}]}

    def test_the_blow_meets_the_landing(self):
        p = o.plan(self.D, "write-it-down")
        self.assertEqual(p["trick"], "big")
        blow = o.SONGS["write-it-down"][1]
        # second of what is drawn at which the blow is heard, and at which he lands
        self.assertAlmostEqual(blow - p["from"], 117.5 + o.LEAD, places=2)

    def test_the_lead_is_what_the_films_say(self):
        # (5.5 to 6 frames: measured on r2_*_log.json, rounds/02/director/r2/README.md)
        self.assertTrue(5.0 / 60 <= o.LEAD <= 6.5 / 60)

    def test_in_two_parts(self):
        a = o.parse(["/x/run.json", "/y/film.mp4", "--app", "/z/T.app", "--part", "draw"])
        d = o.draw_command(a, {"song": "write-it-down", "from": 67.5}, 123.0, 120.0, ["godot", "--main-pack", "/z/T.pck", "--embedded"])
        s = " ".join(d)
        self.assertIn("--write-movie /y/film_raw.avi", s)
        self.assertIn("--fixed-fps 60", s)
        self.assertIn("--tape=/x/run.json", s)
        self.assertIn("--track=write-it-down@67.50@0.0", s)
        self.assertIn("gpu.py run", s)
        self.assertIn("--tape_tail=3.50", s)
        e = " ".join(o.encode_command(a, 0.1, 123.0))
        self.assertIn("-ss 0.1000 -i /y/film_raw.avi", e)
        self.assertIn("afade=t=out:st=121.500:d=1.5", e)
        self.assertNotIn("alimiter", e)                # (main, Nov 29: no limiter that changes the mix; the whole program is made quieter by what is measured)
        self.assertTrue(e.endswith("/y/film.mp4"))

    def test_how_loud(self):
        a = o.parse(["/x/run.json", "/y/film.mp4"])
        e = " ".join(o.encode_command(a, 0.1, 123.0, -1.45))
        self.assertIn("volume=-1.45dB", e)

    def test_the_loudest_that_is_quiet_enough(self):
        # (measured: the overshoot of the encoder is not the same for every gain, so it is tried in steps from 0 down)
        tries = {0.0: -0.1, -0.15: -0.4, -0.30: -0.8, -0.45: -1.1, -0.6: -1.4, -0.75: -0.7}
        self.assertEqual(o.loudest(lambda g: {"lufs": -19.3 + g, "tp": tries[round(g, 2)]})[0], -0.45)
        self.assertEqual(o.loudest(lambda g: {"lufs": -20.0, "tp": -3.0})[0], 0.0)

    def test_colours_as_players_expect_them(self):
        # the drawn film is full range with the coefficients of 601 (an AVI of JPEGs); what is handed in is limited range and 709, told so
        a = o.parse(["/x/run.json", "/y/film.mp4"])
        e = " ".join(o.encode_command(a, 0.1, 123.0))
        self.assertIn("in_range=full:out_range=limited:in_color_matrix=bt601:out_color_matrix=bt709", e)
        self.assertIn("-color_range tv -colorspace bt709", e)
        self.assertIn("-pix_fmt yuv420p", e)
        b = o.parse(["/x/run.json", "/y/film.mp4", "--bitrate", "14200k"])
        for c in o.encode_commands(b, 0.1, 123.0):
            self.assertIn("out_color_matrix=bt709", " ".join(c))

    def test_two_passes_when_a_size_is_asked_for(self):
        a = o.parse(["/x/run.json", "/y/film.mp4", "--bitrate", "14200k"])
        one, two = o.encode_commands(a, 0.1, 123.0, -0.45)
        self.assertIn("-pass 1", " ".join(one))
        self.assertIn("-b:v 14200k", " ".join(one))
        self.assertIn("-f null", " ".join(one))
        self.assertNotIn("-c:a", " ".join(one))
        self.assertIn("-pass 2", " ".join(two))
        self.assertIn("volume=-0.45dB", " ".join(two))
        self.assertTrue(" ".join(two).endswith("/y/film.mp4"))
        self.assertEqual(len(o.encode_commands(o.parse(["/x/run.json", "/y/film.mp4"]), 0.1, 123.0, 0.0)), 1)

    def test_the_size_is_asked_for(self):
        a = o.parse(["/x/run.json", "/y/film.mp4", "--crf", "19", "--maxrate", "14M"])
        e = " ".join(o.encode_command(a, 0.1, 123.0))
        self.assertIn("-crf 19", e)
        self.assertIn("-maxrate 14M -bufsize 28M", e)
        self.assertIn("-preset slow", e)
        self.assertNotIn("-maxrate", " ".join(o.encode_command(o.parse(["/x/run.json", "/y/film.mp4"]), 0.1, 123.0)))

    def test_what_is_measured_is_read_from_what_ffmpeg_says(self):
        said = """[Parsed_ebur128_0 @ 0x1] Summary:
  Integrated loudness:
    I:         -16.7 LUFS
  True peak:
    Peak:        0.2 dBFS
"""
        self.assertEqual(o.measured(said), {"lufs": -16.7, "tp": 0.2})

    def test_where_the_run_begins(self):
        ev = [{"frame": 6 + k * 30, "t": k * 0.5} for k in range(10)]
        self.assertAlmostEqual(o.lead_of(ev), 0.1)


if __name__ == "__main__":
    unittest.main()
