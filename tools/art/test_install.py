"""Test of install.sh.  .venv/bin/python tools/art/test_install.py"""
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))


def put(root, files):
    for f, s in files.items():
        p = os.path.join(root, f)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w").write(s)


def read(root):
    out = {}
    for d, _, ff in os.walk(root):
        for f in ff:
            p = os.path.join(d, f)
            out[os.path.relpath(p, root)] = open(p).read()
    return out


class Install(unittest.TestCase):
    OLD = {"art/light/lightmap.res": "old", "art/world/world.res": "old", "art/props/far.res": "same", "art/sky/sky.res": "old", "art/shaders/mark.gdshader": "old", "art/shaders/cloth.gdshader": "theirs",
           "art/shaders/world.gdshaderinc": "old", "src/art/look.gd": "old", "src/art/materials.gd": "old", "src/art/follow.gd": "newer", "src/sim/skater_sim.gd": "newer", "level/col.bin": "old", "level/meta.json": "old",
           "level/smoke.gd": "theirs", "level/vis/plaza.glb": "old", "level/vis/plaza.glb.import": "theirs", "project.godot": "theirs"}
    NEW = {k: "new" for k in OLD} | {"art/props/far.res": "same", "art/tex/new.res": "new", "level/vis/bounds.glb": "new", "art/light/wet.res": "new", "level/col.bin": "new", "art/world/world.res.import": "new", "level/vis/plaza.glb.import": "new"}
    MINE = {"art/light/lightmap.res", "art/light/wet.res", "art/world/world.res", "art/sky/sky.res", "art/tex/new.res", "art/shaders/mark.gdshader", "art/shaders/world.gdshaderinc", "src/art/look.gd", "src/art/materials.gd"}
    LEVEL = {"level/col.bin", "level/meta.json", "level/vis/plaza.glb", "level/vis/bounds.glb"}

    def run_it(self, *more):
        with tempfile.TemporaryDirectory() as d:
            a, b = os.path.join(d, "from"), os.path.join(d, "to")
            put(a, self.NEW)
            put(b, self.OLD)
            r = subprocess.run(["zsh", os.path.join(HERE, "install.sh"), a, b, *more], capture_output=True, text=True)
            self.assertEqual(r.returncode, 0, r.stderr)
            after = read(b)
            changed = {k for k in after if after[k] != self.OLD.get(k)}
            return r.stdout, changed

    def test_art_alone(self):
        said, changed = self.run_it()
        self.assertEqual(changed, self.MINE)
        for f in self.MINE:
            self.assertIn(f, said)
        self.assertNotIn("far.res", said)                                  # the same already

    def test_with_the_level(self):
        self.assertEqual(self.run_it("--level")[1], self.MINE | self.LEVEL)

    def test_only_said(self):
        said, changed = self.run_it("--level", "--dry")
        self.assertEqual(changed, set())
        self.assertIn("level/col.bin", said)

    def test_no_such_folder(self):
        r = subprocess.run(["zsh", os.path.join(HERE, "install.sh"), "/nowhere", "/nowhere2"], capture_output=True, text=True)
        self.assertNotEqual(r.returncode, 0)


if __name__ == "__main__":
    unittest.main()
