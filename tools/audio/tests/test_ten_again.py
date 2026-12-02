"""Tests of the one command for the ten sound pairs again (tools/audio/ten_again.py): what it decides by itself, without a game. Run: .venv/bin/python -m pytest -q tools/audio/tests/test_ten_again.py"""
import argparse, hashlib, json, random, sys
from pathlib import Path
import pytest

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))
import ten_again as T


def test_they_are_the_ten_of_round_four():
    """The same ten stretches of theirs and the same moments of ours as rounds/04/sound/final_ten/spec.json, and their music is on and off as it was there."""
    old = json.load(open(ROOT / "rounds/04/sound/final_ten/spec.json"))["pairs"]
    now = [(q[0], q[2], list(q[3]), q[4], T.F.SECS.get(q[0], 10.0)) for q in T.F.TEN]
    assert now == [(p["id"], p["ours"]["moment"], [p["theirs"]["file"], p["theirs"]["start"]], p["theirs"]["music"], p["secs"]) for p in old]


def test_no_song_is_left_to_chance():
    """Every pair with music has its song, and it is the one that round 4 had (songs.txt)."""
    had = {l.split()[1]: l.split()[2] for l in (ROOT / "rounds/04/sound/final_ten/songs.txt").read_text().splitlines() if l.strip()}
    assert set(T.SONGS) == set(T.MUSIC) == set(had)
    for i, s in T.SONGS.items():
        assert had[i].startswith(s.split("-orbiting")[0]) and (s in had[i] or had[i].startswith(s)), (i, s, had[i])
    for s in set(T.SONGS.values()):
        assert (ROOT / "game/audio/music").exists() is False or list((ROOT / "game/audio/music").glob(s + "*.ogg")), s


def test_the_sides_are_balanced_and_not_those_of_round_four():
    for k in range(20):
        s = T.salt_for()
        m = {i: random.Random(hashlib.sha256((s + "s%02d" % i).encode()).hexdigest()).random() < 0.5 for i in range(1, 11)}
        assert sum(m.values()) == 5 and sum(m[i] for i in (2, 3, 4, 5, 8, 9, 10)) in (3, 4)


def test_what_a_judge_gets(tmp_path):
    D = dict(round=tmp_path)
    w = T.wanted(D)
    for i in T.IDS:
        names = [f for j, f in w if j == i]
        for f in ("A.wav", "B.wav", "sheet.jpg", "table.md", "what.txt", "A_spec.jpg", "B_spec.jpg", "levels.jpg", "A_s0.jpg", "B_s4.jpg"):
            assert f in names, (i, f)
        assert not any("key" in f or "log" in f or "spec.json" in f for f in names)
        assert len(names) == len(set(names))


def test_missing_frozen_copy_stops_it():
    a = argparse.Namespace(snap="no_such_copy_of_a_game", round="5", blind="snd8", key="")
    with pytest.raises(SystemExit):
        T.check(a, T.dirs(a))


def test_what_is_asked_of_the_renderer(tmp_path, monkeypatch):
    """Without a game and without the card: each of the ten is asked for once, from the frozen copy's clone, to a second behind its window, with its song or without any music at all."""
    if not T.F.INDEX.exists():
        pytest.skip("no index here")
    asked = []
    monkeypatch.setattr(T.F.R, "render", lambda tape, out, name, **k: asked.append((name, str(tape), k)) or [])
    monkeypatch.setattr(T.F.R, "bare", lambda out, name: asked.append((name, "bare", {})))
    D = dict(out=tmp_path, game=Path("/the/clone"))
    T.render_some(None, D, T.IDS)
    by = {n: k for n, t, k in asked if t != "bare"}
    assert sorted(by) == T.IDS
    for i, what, ours, theirs, music, pick in T.F.TEN:
        k = by[i]
        assert k["game"] == Path("/the/clone") and k["bare_"] == (not music) and k["track"] == T.SONGS.get(i, "")
        assert abs(k["secs"] - (float(ours.rsplit(":", 1)[1]) + T.F.SECS.get(i, 10.0) + 1.0)) < 1e-9
        assert Path([t for n, t, _ in asked if n == i and t != "bare"][0]).exists(), ours
    assert sorted(n for n, t, _ in asked if t == "bare") == sorted(set(T.IDS) - set(T.MUSIC))
    # what is there already is not made again
    (tmp_path / "s01_played.json").write_text("[]")
    asked.clear()
    T.render_some(None, D, ["s01", "s02"])
    assert [n for n, _, _ in asked] == ["s02"]


def test_waiting_for_the_card_ends(monkeypatch):
    """It ends as soon as a turn can be had (nothing is drawn with it), and after its time if it cannot."""
    said, asked = iter([75, 75, 0]), []
    class R: pass
    def run(cmd, **k):
        asked.append(cmd)
        r = R(); r.returncode = next(said, 75); r.stdout = ""; return r
    monkeypatch.setattr(T.subprocess, "run", run)
    assert T.wait_for_the_card(60, 1) is True and len(asked) == 3
    assert asked[0][-1] == "true" and "--wait" in asked[0]
    t = iter(range(0, 100000, 50))
    monkeypatch.setattr(T.time, "time", lambda: next(t))
    assert T.wait_for_the_card(120, 1) is False


def test_a_round_may_have_a_letter_and_its_key_a_name_of_its_own():
    """Round 7b: rounds/07b, its renders beside round 7's and not over them, the key where it is asked for; round 7 stays where it was."""
    a = argparse.Namespace(snap="final8", round="7b", blind="snd12", key="sound_final8")
    D = T.dirs(a)
    assert D["round"] == T.ROOT / "rounds/07b/sound_final" and D["key"] == T.ROOT / "work/arms_key/sound_final8/key.json" and D["blind"] == T.ROOT / "work/blind/snd12"
    b = T.dirs(argparse.Namespace(snap="final7", round="7", blind="snd11", key=""))
    assert b["round"] == T.ROOT / "rounds/07/sound_final" and b["key"] == T.ROOT / "work/arms_key/sound_final7/key.json"
    for k in ("out", "pairs", "salt", "round", "key", "blind"):
        assert D[k] != b[k], k
    # what a job of it is called with says all of it again
    w = T.again(a)
    assert w[w.index("--round") + 1] == "7b" and w[w.index("--key") + 1] == "sound_final8" and w[w.index("--snap") + 1] == "final8" and w[w.index("--blind") + 1] == "snd12"
