"""The probe without what it is asked about (tools/audio/fair_probe.py): what does not need the models."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import fair_probe as F

SR = alib.SR


def test_nothing_of_ours_of_the_games_or_of_the_tapes_is_left():
    y = np.array([0, 0, 0, 1, 1, 2, 3, 0])
    g = np.array(["fs:ann", "fs:bob", "raw-hi8.mp4", "fs:cyd", "raw-hi8.mp4", "synth1", "thps.mp4", "fs:dan"])
    keep = F.left(y, g, ours={"fs:ann", "fs:cyd"})
    assert list(np.nonzero(keep)[0]) == [1, 5, 7]          # bob and dan skating, our imitations; a game, the tapes, ann (in the library) and cyd (a bed of the library) are out


def test_our_recordists_come_from_the_library_and_its_beds():
    a = F.our_authors()
    assert len(a) > 30 and all(x.startswith("fs:") or x.startswith("other:") for x in a)
    assert "fs:klankbeeld" in a                             # (a bed)


def test_music_is_laid_over_as_loud_as_it_says():
    r = np.random.default_rng(1)
    x, m = 0.05 * r.standard_normal(6 * SR), 0.2 * r.standard_normal(6 * SR)
    for db in (-6.0, 0.0, 6.0):
        y = F.over(x, m, db)
        assert abs(alib.lufs(y - x * (np.dot(y, x) / np.dot(x, x))) - (alib.lufs(x) + db)) < 0.8
    assert np.array_equal(F.over(x, m, None), x)


def test_a_clip_is_found_in_a_longer_one():
    r = np.random.default_rng(2)
    x = 0.01 * r.standard_normal(30 * SR)
    for t in (4.1, 9.7, 12.2, 13.0, 17.4, 21.1):
        i = int(t * SR)
        x[i:i + 4800] += 0.5 * r.standard_normal(4800) * np.exp(-np.arange(4800) / 600)
    clip = x[int(9.0 * SR):int(19.0 * SR)] + 0.005 * r.standard_normal(10 * SR)
    assert abs(F.where(x, clip, near=8.2, within=2.0) - 9.0) < 0.012


def test_tapes_against_games_it_has_never_heard_split_by_music():
    p = np.array([0.9, 0.8, 0.7, 0.2, 0.1, 0.85])
    y = np.array([0, 0, 0, 3, 3, 3])
    music = np.array([0.0, 0.1, 0.0, 0.6, 0.0, 0.05])
    r = F.unseen(p, y, np.array(["raw-a.mp4", "raw-a.mp4", "fs:x", "g1", "g2", "g2"]), music)
    assert r["tapes"]["n"] == 2 and r["games with music"]["n"] == 1 and r["games without music"]["n"] == 2
    assert r["auc"]["all games"] == 0.833 and r["auc"]["games without music"] == 0.75


def test_the_probe_is_tested_on_the_known_pairs_as_every_listener_is():
    out = {}
    for k in range(10):
        out["known no hits|%d|good" % k] = dict(side="known", pair="", fair=0.8, old=0.9)
        out["known no hits|%d|bad" % k] = dict(side="known", pair="", fair=0.3 if k < 8 else 0.95, old=0.99)
    t = F.known_table(out, "fair")
    assert t["no hits"] == dict(right=8, order=0, wrong=2, none=0, n=10)
    assert F.known_table(out, "old")["no hits"]["wrong"] == 10


def test_what_has_been_heard_is_listed_also_when_the_renders_are_gone(tmp_path, monkeypatch):
    monkeypatch.setattr(F, "KEEP", tmp_path)
    monkeypatch.setattr(F, "STEMS", tmp_path / "stems")
    (tmp_path / "feats").mkdir()
    assert not any(n.startswith(("ours bare", "known bad mix")) for n in F.clips())
    for n in ["ours bare p01 None", "known bad mix|0|good"]:
        F.spot(n).write_bytes(b"x")
    C = F.clips()
    assert "ours bare p01 None" in C and "ours bare p01 6.0" in C and not any(n.startswith("ours bare p02") for n in C)
    assert sum(n.startswith("known bad mix") for n in C) == 20


def test_its_mistakes_on_clips_it_has_not_heard_are_counted_class_by_class():
    p = np.array([0.9, 0.4, 0.8, 0.7, 0.2, 0.1])
    y = np.array([0, 0, 1, 2, 1, 2])
    e = F.mistakes(p, y)
    assert e["real called not real"] == [1, 2] and e["other called real"] == [1, 2] and e["synth called real"] == [1, 2]
