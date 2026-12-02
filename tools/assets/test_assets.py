"""Tests of tools/assets/assets.py.   python3 tools/assets/test_assets.py"""
import json
import os
import subprocess
import sys
import tarfile
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import assets as a


class T(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        for p, t in (("game/art/x.res", "1"), ("game/audio/y.ogg", "22"), ("game/.godot/z", "3"), ("game/tests/_try.gd", "4"), ("game/src/a.gd", "5"), ("game/level/col.bin", "6")):
            os.makedirs(os.path.join(self.d, os.path.dirname(p)), exist_ok=True)
            open(os.path.join(self.d, p), "w").write(t)
        open(os.path.join(self.d, ".gitignore"), "w").write("game/art/\ngame/audio/\ngame/.godot/\ngame/tests/_*.gd\ngame/level/col.bin\n")
        subprocess.run(["git", "init", "-q", self.d], check=True)

    def test_what_belongs_to_it(self):
        self.assertEqual(a.files(self.d), ["game/art/x.res", "game/audio/y.ogg", "game/level/col.bin"])

    def test_the_lock_says_every_file_and_a_changed_one_is_told(self):
        lock = a.lock_of(self.d, a.files(self.d))
        self.assertEqual(a.differs(self.d, lock), [])
        open(os.path.join(self.d, "game/art/x.res"), "w").write("other")
        os.remove(os.path.join(self.d, "game/audio/y.ogg"))
        open(os.path.join(self.d, "game/art/new.res"), "w").write("n")
        self.assertEqual(a.differs(self.d, lock), [("changed", "game/art/x.res"), ("missing", "game/audio/y.ogg"), ("not in the bundle", "game/art/new.res")])

    def test_packed_and_unpacked_it_is_the_same(self):
        t = os.path.join(self.d, "b.tar")
        lock = a.pack(self.d, t, "v1")
        self.assertEqual(lock["bundle"]["sha256"], a.sha(t))
        e = tempfile.mkdtemp()
        a.unpack(t, e, lock)
        self.assertEqual(a.differs(e, lock, extra=False), [])

    def test_a_bundle_that_is_not_the_locked_one_is_refused(self):
        t = os.path.join(self.d, "b.tar")
        lock = a.pack(self.d, t, "v1")
        open(t, "ab").write(b"x")
        with self.assertRaises(SystemExit):
            a.unpack(t, tempfile.mkdtemp(), lock)

    def test_a_path_that_leaves_the_folder_is_refused(self):
        t = os.path.join(self.d, "b.tar")
        open(os.path.join(self.d, "evil"), "w").write("x")
        with tarfile.open(t, "w") as f:
            f.add(os.path.join(self.d, "evil"), arcname="../evil")
        with self.assertRaises(SystemExit):
            a.unpack(t, tempfile.mkdtemp(), {"bundle": {"sha256": a.sha(t)}, "files": {"../evil": a.sha(os.path.join(self.d, "evil"))}})


if __name__ == "__main__":
    unittest.main()
