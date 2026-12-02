"""The ten final sound pairs with one command (tools/audio/final_pairs.py). Written before it.
  .venv/bin/python -m pytest -q tools/audio/tests/test_final_pairs.py"""
import json, sys
from pathlib import Path
import numpy as np
import pytest
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import final_pairs as F

SR = alib.SR


def director(tmp, starts=None, drop=None, secs=None):
    d = tmp / "pairs_mX"
    (d / "tapes").mkdir(parents=True)
    (d / "films").mkdir()
    ps = []
    for k in range(1, 11):
        n = "q%02d_m%02d" % (k, k)
        if n != drop:
            json.dump(dict(tape="AAAA", secs=18.0), open(d / "tapes" / (n + ".json"), "w"))
        json.dump(dict(events=[dict(e="pop", frame=100 + k, t=1.6), dict(e="land", frame=150 + k, t=2.4), dict(e="_", frame=3, t=0.0)]), open(d / "films" / (n + "_log.json"), "w"))
        p = dict(id="q%02d" % k, what="what %d" % k, ours=dict(film="work/x/films/%s.mp4" % n, start=(starts or {}).get(k, 1.0 + k / 10)), theirs=dict(moment="M01"))
        if secs and k in secs:
            p["secs"] = secs[k]
        ps.append(p)
    json.dump(dict(pairs=ps), open(d / "spec.json", "w"))
    return d


def test_it_reads_the_directors_list(tmp_path):
    m = F.moments(director(tmp_path))
    assert [q["id"] for q in m] == ["s%02d" % k for k in range(1, 11)]
    assert m[2]["what"] == "what 3" and m[2]["start"] == pytest.approx(1.3) and m[2]["tape"].name == "q03_m03.json" and m[2]["film_log"].name == "q03_m03_log.json"


def test_a_missing_tape_is_said_and_nothing_is_made(tmp_path):
    with pytest.raises(SystemExit) as e:
        F.moments(director(tmp_path, drop="q04_m04"))
    assert "q04_m04" in str(e.value)


def test_six_pieces_of_theirs_and_each_pair_the_piece_it_had(tmp_path):
    m = F.moments(director(tmp_path))
    s = F.spec(m, "work/sound2/x")
    of = [p["theirs"]["stretch"] for p in s["pairs"]]
    assert of == list("EBFCCDAEBF")
    assert F.pieces(s) == dict(different=6, twice=4, used={"E": 2, "B": 2, "F": 2, "C": 2, "D": 1, "A": 1})
    assert all(Path(F.ROOT / p["theirs"]["file"]).name for p in s["pairs"])


def test_no_pair_is_longer_than_their_piece_or_than_the_directors_moment(tmp_path):
    m = F.moments(director(tmp_path, secs={8: 8.4, 5: 6.0}))
    s = {p["id"]: p["secs"] for p in F.spec(m, "x")["pairs"]}
    assert s["s01"] == 8.3 and s["s08"] == 8.3 and s["s03"] == 7.5 and s["s10"] == 7.5 and s["s02"] == 10.0 and s["s05"] == 6.0


def test_enough_is_rendered():
    assert F.render_secs(1.7, 10.0) >= 1.7 + 10.0 + 1.0 + 0.4
    assert F.render_secs(7.0, 10.0) <= 7.0 + 10.0 + 3.0


def test_a_render_is_made_again_when_the_tape_the_game_or_the_length_is_new():
    old = dict(tape="t1", game="g1", secs=13)
    assert not F.stale(old, dict(old))
    for k, v in (("tape", "t2"), ("game", "g2"), ("secs", 14)):
        assert F.stale(old, dict(old, **{k: v})), k
    assert F.stale(None, old)


def ev(e, t, frame):
    return dict(e=e, t=t, frame=frame)


def test_the_film_and_the_render_are_the_same_run():
    """By the simulation's time, not by the picture: the film has three pictures before the run that the render has not (measured on m55: in all ten), and every event of it has the same time to the last digit."""
    film = [ev("pop", 1.725, 109), ev("land", 3.3083, 204), ev("lock", 4.0, 247), ev("_", 0.1, 7)]
    ours = [ev("pop", 1.725, 106), ev("land", 3.3083, 201), ev("lock", 4.0, 244)]
    assert F.agree(film, ours) == dict(same=3, of=3, later=3, worst=0)
    other = F.agree(film, [ev("pop", 1.725, 106), ev("land", 3.4, 206)])
    assert other["same"] == 1 and other["of"] == 3
    # (an event that the film has twice needs two of the render)
    assert F.agree([ev("pop", 1.0, 60), ev("pop", 1.001, 60)], [ev("pop", 1.0, 60)])["same"] == 1
    # (a run of which one event lies apart is said: later by 3 pictures, the worst 4 off that)
    assert F.agree(film, [ev("pop", 1.725, 106), ev("land", 3.3083, 197), ev("lock", 4.0, 244)]) == dict(same=3, of=3, later=3, worst=4)


def test_only_what_is_in_the_seconds_of_the_pair_counts():
    film = [ev("pop", 0.4, 30), ev("pop", 9.9, 600), ev("land", 21.0, 1300)]
    r = F.agree(film, [ev("pop", 9.9, 597)], start=5.0, secs=10.0)
    assert r == dict(same=1, of=1, later=3, worst=0)


def test_the_seconds_of_a_pair_are_the_films(tmp_path):
    """The list's start is the film's; in the render the same moment lies `later` pictures earlier."""
    m = F.moments(director(tmp_path))
    s = F.spec(m, "x", {"s03": 3, "s04": 0})
    p = {q["id"]: q["ours"]["start"] for q in s["pairs"]}
    assert p["s03"] == pytest.approx(1.3 - 0.05) and p["s04"] == pytest.approx(1.4) and p["s01"] == pytest.approx(1.1)


def test_loudness_is_checked():
    r = np.random.default_rng(1)
    a = r.standard_normal(10 * SR) * 0.05
    a = a * 10 ** ((-23 - alib.lufs(a)) / 20)
    ok = F.loudness(a, a.copy())
    assert ok["ok"] and abs(ok["A"] + 23) < 0.2 and ok["peak"] < 0.95
    assert not F.loudness(a, a * 1.5)["ok"]             # 3.5 dB louder than the other
    assert not F.loudness(a * 0.5, a * 0.5)["ok"]       # both 6 dB under what they are to be, and nothing was near the top
    loud = a.copy()
    loud[1000] = 0.99
    assert not F.loudness(loud, a)["ok"]
    held = a * 10 ** (-3 / 20)
    held[2000] = 0.9499                                 # (both 3 dB under it because a blow would have gone over the top: allowed, and said)
    q = F.loudness(held, a * 10 ** (-3 / 20))
    assert q["ok"] and "top" in q["note"]


def test_the_verdicts_are_counted_from_the_key_and_never_from_the_order():
    key = {"s01": dict(ours="A", what="x", found=[7, 8]), "s02": dict(ours="B", what="y", found=[6, 6])}
    hear = {"s01": {"real skating": dict(A=4.0, B=-3.0), "music": [0.01, 0.02], "hits": [[7], [6]]}, "s02": {"real skating": dict(A=4.0, B=-3.0), "music": [0.01, 0.02], "hits": [[7], [6]]}}
    said = lambda values, music: {"real skating": dict(answer="A" if values["real skating"][0] > values["real skating"][1] else "B")}
    v = F.verdicts(key, hear, said)
    assert v["s01"]["real skating"] == "ours" and v["s02"]["real skating"] == "theirs"
    assert F.count(v, "real skating") == dict(ours=1, theirs=1)
    assert v["s01"]["p_ours"] > 0.97 and v["s02"]["p_ours"] < 0.1


def test_the_report_says_what_it_is_not():
    txt = F.caveats()
    for w in ("no one with ears", "six", "not ten independent", "timing", "fitted"):
        assert w in txt, w


def test_the_library_must_be_the_frozen_one(tmp_path):
    (tmp_path / "audio").mkdir()
    (tmp_path / "audio/a.wav").write_bytes(b"x")
    import hashlib
    s = tmp_path / "l.sha256"
    s.write_text("%s  game/audio/a.wav\n" % hashlib.sha256(b"x").hexdigest())
    assert F.library(tmp_path, s) == (1, 1)
    (tmp_path / "audio/a.wav").write_bytes(b"y")
    assert F.library(tmp_path, s) == (0, 1)


def test_what_the_model_heard_of_another_sound_is_not_kept():
    hear = {"s01": 1, "s02": 2, "s03": 3}
    assert F.still_true(hear, {"s01": "a", "s02": "b"}, {"s01": "a", "s02": "c", "s03": "d"}) == {"s01": 1}
    assert F.still_true(hear, {}, {"s01": "a"}) == {}


def test_the_same_run_is_known_by_its_buttons_not_by_its_file(tmp_path):
    json.dump(dict(tape="AAAB", secs=18.0), open(tmp_path / "a.json", "w"))
    json.dump(dict(tape="AAAB", plan=[1, 2]), open(tmp_path / "b.json", "w"))
    json.dump(dict(tape="AAAC"), open(tmp_path / "c.json", "w"))
    assert F.buttons(tmp_path / "a.json") == F.buttons(tmp_path / "b.json") != F.buttons(tmp_path / "c.json")


def test_it_waits_for_the_card_before_it_asks_for_a_slot():
    """(Nov 29: a job sat nine minutes in one of the gate's slots waiting for the card.)"""
    said = iter(["123 since 15:13:30: port 7966", "123 since 15:13:30: port 7966", "nobody"])
    slept = []
    assert F.card_free(lambda: next(said), slept.append, most=3600, every=20) and slept == [20, 20]
    slept = []
    assert not F.card_free(lambda: "123 since 15:13:30: somebody", slept.append, most=60, every=20) and sum(slept) <= 80
