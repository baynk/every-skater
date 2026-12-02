"""record_all.sh: what it is given is made absolute or refused, and a recording that fails is told (six jobs were lost to a relative folder).

  .venv/bin/python -m pytest -q tools/measure/test_record_all.py
"""
import json
import os
import stat
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
SH = os.path.join(HERE, "record_all.sh")


def stub(tmp_path, code=0):
    """A godot that only writes down what it was told (and makes the file it should make)."""
    p = tmp_path / "godot"
    p.write_text("""#!/bin/zsh
print -r -- "$PWD :: $@" >> %s/told.txt
for i in {1..$#}; do [[ ${@[$i]} == --out ]] && print '{}' > ${@[$((i+1))]}.json; done
exit %d
""" % (tmp_path, code))
    p.chmod(p.stat().st_mode | stat.S_IEXEC)
    return str(p)


def run(tmp_path, args, code=0, cwd=None):
    g = stub(tmp_path, code)
    if code:
        open(g, "a")
    env = dict(os.environ, GODOT=g, HEAVY_HELD="1")
    return subprocess.run(["zsh", SH] + args, capture_output=True, text=True, cwd=cwd or tmp_path, env=env)


def game(tmp_path, name="game"):
    (tmp_path / name).mkdir()
    (tmp_path / name / "project.godot").write_text("")
    return name


def test_a_relative_folder_is_made_absolute(tmp_path):
    game(tmp_path)
    r = run(tmp_path, ["game", "out", "lot"])
    assert r.returncode == 0, r.stdout + r.stderr
    told = (tmp_path / "told.txt").read_text()
    assert "--path %s/game" % os.path.realpath(tmp_path) in told or "--path %s/game" % tmp_path in told
    assert "--out /" in told and (tmp_path / "out" / "lot_a.json").exists()


def test_a_folder_that_is_no_game_is_refused(tmp_path):
    r = run(tmp_path, ["nowhere", "out", "lot"])
    assert r.returncode != 0 and "no game" in (r.stdout + r.stderr)
    assert not (tmp_path / "told.txt").exists()


def test_what_fails_is_told_and_ends_with_a_code(tmp_path):
    game(tmp_path)
    r = run(tmp_path, ["game", "out", "lot"], code=3)
    assert r.returncode != 0 and "FAILED" in r.stdout


def test_a_copy_of_the_tapes_can_be_given(tmp_path):
    game(tmp_path)
    for d, n in (("ten", "s_x_s1_0.json"), ("critic", "run_01.json"), ("film", "film9.json")):
        (tmp_path / "tapes" / d).mkdir(parents=True)
        (tmp_path / "tapes" / d / n).write_text(json.dumps({}))
    r = run(tmp_path, ["--tapes", "tapes", "game", "out", "ten", "critic", "film"])
    assert r.returncode == 0, r.stdout + r.stderr
    told = (tmp_path / "told.txt").read_text()
    assert told.count("--run /") == 3 and "tapes/ten/s_x_s1_0.json" in told
    assert (tmp_path / "out" / "run_s_x.json").exists() and (tmp_path / "out" / "critic_run_01.json").exists() and (tmp_path / "out" / "film11a.json").exists()


def test_tapes_that_are_not_there_are_refused(tmp_path):
    game(tmp_path)
    r = run(tmp_path, ["--tapes", "nowhere", "game", "out", "ten"])
    assert r.returncode != 0 and "no tapes" in (r.stdout + r.stderr)
    (tmp_path / "empty" / "ten").mkdir(parents=True)
    r = run(tmp_path, ["--tapes", "empty", "game", "out", "ten"])
    assert r.returncode != 0 and "no tapes" in (r.stdout + r.stderr)


def test_what_is_there_is_not_recorded_again(tmp_path):
    game(tmp_path)
    (tmp_path / "out").mkdir()
    for k in "abcd":
        (tmp_path / "out" / ("lot_%s.json" % k)).write_text("{}")
    r = run(tmp_path, ["game", "out", "lot"])
    assert r.returncode == 0 and not (tmp_path / "told.txt").exists()
