#!/usr/bin/env python3
"""Tests of pairs.py: what is hidden is hidden at the same place on both sides (two little films are made and cut): python3 tools/critic/test_pairs.py"""
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pairs


class Boxes(unittest.TestCase):
    def test_a_rectangle_of_the_score_board_in_the_picture_that_is_shown(self):
        # thps34: read on a 1280x720 dump, the file is 2560x1440, shown is [482, 234, 1596, 898] as 1280x720
        (x, y, w, h), = pairs.boxes(["grind balance arc"], "x/thps34-pc-b.mp4", (2560, 1440), [482, 234, 1596, 898])
        self.assertAlmostEqual(x, (520 * 2 - 482) * 1280 / 1596, delta=2)
        self.assertAlmostEqual(y, (198 * 2 - 234) * 720 / 898, delta=2)
        self.assertAlmostEqual(w, 242 * 2 * 1280 / 1596, delta=4)
        self.assertAlmostEqual(h, 82 * 2 * 720 / 898, delta=4)

    def test_what_lies_outside_is_no_box(self):
        self.assertEqual(pairs.boxes(["total score"], "x/thps34-pc-b.mp4", (2560, 1440), [482, 234, 1596, 898]), [])

    def test_what_reaches_in_is_cut_at_the_edge(self):
        (x, y, w, h), = pairs.boxes(["trick score and string, up to 3"], "x/thps34-pc-b.mp4", (2560, 1440), [482, 234, 1596, 898])
        self.assertGreaterEqual(x, 0)
        self.assertEqual(y + h, 720)

    def test_rectangles_of_ones_own(self):
        self.assertEqual(pairs.boxes([[100, 200, 50, 60]], "x/skate3.mp4", (640, 360), [0, 0, 640, 360]), [(100, 200, 50, 60)])

    def test_a_rectangle_may_have_its_times(self):
        """[x, y, w, h, from, to]: painted over only from that second of the stretch to that one."""
        self.assertEqual(pairs.boxes([[100, 200, 50, 60, 1.25, 3.5]], "x/skate3.mp4", (640, 360), [0, 0, 640, 360]), [(100, 200, 50, 60, 1.25, 3.5)])

    def test_a_word_that_names_nothing_is_refused(self):
        with self.assertRaises(SystemExit):
            pairs.boxes(["no such thing"], "x/thps34-pc-b.mp4", (2560, 1440), [482, 234, 1596, 898])


class Draw(unittest.TestCase):
    """Which side is ours is drawn; by chance it was the same side in all ten once (Dec 1): who sees the first three then knows the rest."""

    def test_it_is_never_nearly_all_of_one_side(self):
        ids = ["q%02d" % i for i in range(1, 11)]
        seen = set()
        for k in range(300):
            salt, first = pairs.draw(ids)
            self.assertEqual(sorted(first), ids)
            self.assertIn(sum(first.values()), (4, 5, 6))
            seen.add(tuple(first[i] for i in ids))
        self.assertGreater(len(seen), 150, "and it is drawn anew every time")

    def test_the_salt_gives_the_same_draw_again(self):
        ids = ["q%02d" % i for i in range(1, 11)]
        salt, first = pairs.draw(ids)
        self.assertEqual({i: pairs.side(salt, i) for i in ids}, first)

    def test_a_single_pair_can_be_drawn(self):
        self.assertIn(pairs.draw(["p01"])[1]["p01"], (True, False))


class Crops(unittest.TestCase):
    def test_a_film_of_another_shape_loses_top_and_bottom_and_is_not_stretched(self):
        self.assertEqual(pairs.whole((640, 480)), [0, 60, 640, 360])
        self.assertEqual(pairs.whole((1920, 1080)), [0, 0, 1920, 1080])
        x, y, w, h = pairs.whole((2560, 1080))
        self.assertEqual((y, h), (0, 1080))
        self.assertEqual((w, x), (1920, 320))


class Via(unittest.TestCase):
    """A film that is small: the other side is made as small first, by the same scaling, and both are then shown as large."""

    def test_both_go_through_the_same_size(self):
        d = tempfile.mkdtemp()
        f = os.path.join(d, "a.mp4")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc2=s=1920x1080:r=60:d=0.2", "-c:v", "libx264", "-crf", "8", "-pix_fmt", "yuv420p", f], check=True)
        looks = []
        for via in (None, [640, 360]):
            o = os.path.join(d, "cut%s.mp4" % (via[0] if via else ""))
            pairs.cut(f, 0.0, 0.1, [0, 0, 1920, 1080], o, (), via)
            self.assertEqual(pairs.size(o), (1280, 720))
            looks.append(subprocess.run(["ffmpeg", "-loglevel", "error", "-i", o, "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "gray", "-"], capture_output=True, check=True).stdout)
        # (what went through 640x360 has less in it: smaller steps from one line to the next but one)
        step = lambda raw: sum(abs(raw[i] - raw[i + 1]) for i in range(0, len(raw) - 1, 7))
        self.assertLess(step(looks[1]), 0.9 * step(looks[0]))


class Length(unittest.TestCase):
    """A film of theirs at 59.94 pictures a second gives one picture more than one of ours: who counts them knows which is which."""

    def test_both_have_the_same_number_of_pictures(self):
        d = tempfile.mkdtemp()
        n = []
        for r in ("60", "60000/1001", "30000/1001"):
            f = os.path.join(d, r.replace("/", "_") + ".mp4")
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc2=s=640x360:r=%s:d=3" % r, "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", f], check=True)
            for start in (0.0, 0.301, 1.017):
                o = os.path.join(d, "o.mp4")
                pairs.cut(f, start, 1.5, [0, 0, 640, 360], o)
                n.append(subprocess.run(["ffprobe", "-v", "error", "-count_frames", "-select_streams", "v", "-show_entries", "stream=nb_read_frames", "-of", "csv=p=0", o], capture_output=True, text=True).stdout.strip())
        self.assertEqual(set(n), {"90"})


class Films(unittest.TestCase):
    def test_both_sides_lose_the_same_rectangle_and_nothing_else(self):
        d = tempfile.mkdtemp()
        looks = []
        for n, src in (("a", "testsrc2=s=1280x720:r=60:d=0.3"), ("b", "smptebars=s=1280x720:r=60:d=0.3")):
            f = os.path.join(d, n + ".mp4")
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", src, "-c:v", "libx264", "-crf", "10", "-pix_fmt", "yuv420p", f], check=True)
            o = os.path.join(d, n + "_cut.mp4")
            pairs.cut(f, 0.0, 0.2, [0, 0, 1280, 720], o, [(400, 100, 200, 80)])
            raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", o, "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "gray", "-"], capture_output=True, check=True).stdout
            looks.append(raw)
        at = lambda raw, x, y: raw[y * 1280 + x]
        inside = [(x, y) for x in range(410, 592, 13) for y in range(108, 174, 9)]
        for x, y in inside:
            self.assertLess(abs(at(looks[0], x, y) - at(looks[1], x, y)), 6)
            self.assertLess(abs(at(looks[0], x, y) - at(looks[0], 500, 140)), 6)
        outside = [(x, y) for x in range(5, 1275, 97) for y in range(5, 715, 53) if not (390 < x < 610 and 90 < y < 190)]
        self.assertGreater(sum(abs(at(looks[0], x, y) - at(looks[1], x, y)) > 20 for x, y in outside), len(outside) // 3)

    def test_a_rectangle_with_times_is_painted_only_then(self):
        d = tempfile.mkdtemp()
        f = os.path.join(d, "a.mp4")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=white:s=1280x720:r=60:d=1.2", "-c:v", "libx264", "-crf", "10", "-pix_fmt", "yuv420p", f], check=True)
        o = os.path.join(d, "cut.mp4")
        pairs.cut(f, 0.0, 1.0, [0, 0, 1280, 720], o, [(400, 100, 200, 80, 0.5, 0.75), (0, 0, 100, 50)])
        raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", o, "-f", "rawvideo", "-pix_fmt", "gray", "-"], capture_output=True, check=True).stdout
        n = 1280 * 720
        dark = [raw[k * n + 140 * 1280 + 500] < 170 for k in range(60)]
        self.assertEqual([k for k in range(60) if dark[k]], list(range(30, 45)))
        self.assertTrue(all(raw[k * n + 20 * 1280 + 50] < 170 for k in range(60)), "the other one all the time")


if __name__ == "__main__":
    unittest.main()
