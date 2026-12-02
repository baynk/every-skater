"""cold.py, firsts.py: a first start is one; a picture that is late by drawing counts, one that is late by scripts is named and left to its owner."""
import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cold

COLUMNS = ["us", "ms", "canvas", "mesh", "surface", "draw", "special", "process_ms", "cpu_ms", "gpu_ms", "scripts_ms", "draw_ms", "wait_ms", "sim_ms", "ticks", "tex_mb", "buf_mb", "mode", "state", "x", "y", "z"]


def run(late):
    """late: {picture: (ms, scripts)}"""
    rows, t = [], 0
    for i in range(60):
        ms, scripts = late.get(i, (11.0, 2.0))
        t += int(ms * 1000)
        rows.append([t, ms, 0, 0, 0, 0, 0, 0, 0, 0, scripts, ms - scripts - 1, 1, 0.2, 2, 100.0, 1.0, "title" if i < 10 else "run", 0, 0.0, 0.0, 0.0])
    with tempfile.TemporaryDirectory() as d:
        f = pathlib.Path(d) / "a.json"
        f.write_text(json.dumps({"columns": COLUMNS, "rows": rows}))
        return subprocess.run([sys.executable, str(HERE / "firsts.py"), str(f), "--late", "18", "--most", "25"], capture_output=True, text=True)


class Cold(unittest.TestCase):
    def test_every_shader_gets_one_new_name(self):
        with tempfile.TemporaryDirectory() as d:
            g = pathlib.Path(d)
            (g / "a").mkdir()
            (g / "a/x.gdshader").write_text("shader_type spatial;\nvoid fragment() {\n}\n")
            (g / "y.gdshader").write_text("shader_type sky;\n")
            for w in ("one_1", "two_2"):
                self.assertEqual(cold.salt(g, w), 2)
                for f in g.rglob("*.gdshader"):
                    s = f.read_text()
                    self.assertEqual(s.count("never_seen_"), 1)
                    self.assertIn("never_seen_" + w, s)
            self.assertTrue((g / "a/x.gdshader").read_text().startswith("shader_type spatial;\nvoid fragment() {\n}\n"))

    def test_the_game_itself_is_refused(self):
        r = subprocess.run([sys.executable, str(HERE / "cold.py"), "none", "--game", str(HERE.parents[1] / "game")], capture_output=True, text=True)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("a frozen copy", r.stderr)

    def test_late_by_drawing_fails(self):
        self.assertEqual(run({}).returncode, 0)
        self.assertEqual(run({5: (90.0, 2.0)}).returncode, 0, "before the run")
        r = run({30: (40.0, 2.0)})
        self.assertEqual(r.returncode, 1)
        self.assertIn("over 25 ms: 1 pictures, 1 of them", r.stdout)

    def test_late_by_scripts_is_named(self):
        r = run({30: (40.0, 34.0)})
        self.assertEqual(r.returncode, 0)
        self.assertIn("over 25 ms: 1 pictures, 0 of them", r.stdout)
        self.assertIn("scripts  34.0", r.stdout)


if __name__ == "__main__":
    unittest.main()
