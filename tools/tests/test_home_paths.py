"""tools/check/home_paths.py tells programs, notes, records and links that name a home folder, and nothing else."""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PROG = os.path.join(HERE, "..", "check", "home_paths.py")


def run(root, *more):
    return subprocess.run([sys.executable, "-I", PROG, "--home", "/Users/somebody", "--root", str(root), *more], capture_output=True, text=True, check=True).stdout


def part(text, name):
    return [l.split("\t")[0] for l in text.split("## " + name)[1].split("##")[0].splitlines()[1:] if l]


def test_it_tells_each_kind(tmp_path):
    (tmp_path / "a.py").write_text("X = '/Users/somebody/b'\n")
    (tmp_path / "b").write_text("#!/bin/zsh\ncd /Users/somebody\n")
    (tmp_path / "c.md").write_text("see /Users/somebody/x and /Users/somebody/y\n")
    (tmp_path / "d.log").write_text("/Users/somebody/z\n")
    (tmp_path / "e.py").write_text("X = '/Users/else'\n")
    (tmp_path / "f.png").write_bytes(b"/Users/somebody")
    (tmp_path / "g.bin").write_bytes(b"\0\0/Users/somebody")
    (tmp_path / ".git").mkdir()
    (tmp_path / ".git" / "h.py").write_text("/Users/somebody\n")
    os.symlink("/Users/somebody/t", tmp_path / "l")
    os.symlink("a.py", tmp_path / "m")
    t = run(tmp_path)
    assert part(t, "links") == ["l"]
    assert part(t, "programs") == ["a.py", "b"]
    assert part(t, "notes") == ["c.md"]
    assert part(t, "logs") == ["d.log"]
    assert "c.md\t2" in t


def test_out_is_a_file(tmp_path):
    (tmp_path / "a.sh").write_text("/Users/somebody\n")
    o = tmp_path / "o.txt"
    assert run(tmp_path, "--out", str(o)) == ""
    assert "a.sh\t1" in o.read_text()
