"""Sound pairs for a critic who reads pictures (tools/audio/sound_pairs.py)."""
import json
import sys
from pathlib import Path
import numpy as np
import pytest
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import sound_pairs as P

SR = alib.SR


def clip(seed, hits=(1.0, 3.0, 6.5), level=0.01, secs=14, bright=True):
    r = np.random.default_rng(seed)
    x = level * r.standard_normal(secs * SR)
    for t in hits:
        i = int(t * SR)
        n = 4000
        h = 0.5 * r.standard_normal(n) * np.exp(-np.arange(n) / 700)
        x[i:i + n] += h if bright else alib.lowpass(h, 500)
    return x


@pytest.fixture(scope="module")
def made(tmp_path_factory):
    d = tmp_path_factory.mktemp("pairs")
    sf.write(d / "ours.wav", np.stack([clip(1), clip(1)], axis=1), SR)
    sf.write(d / "theirs.wav", 0.05 * clip(2, hits=(0.6, 2.2, 4.4, 8.0)), SR)
    (d / "ours.json").write_text(json.dumps({"events": [{"e": "pop", "frame": 60, "pow": 0.5, "surf": "brick"}, {"e": "land", "frame": 180, "kind": "pop", "impact": 3.5, "surf": "brick", "vert": False, "drop": 0.0, "air": 1.0},
                                                          {"e": "push", "frame": 390}, {"e": "_", "frame": 400, "v": 5.0, "surf": "brick"}]}))
    spec = {"pairs": [{"id": "s%02d" % k, "what": "x", "ours": {"wav": str(d / "ours.wav"), "log": str(d / "ours.json"), "start": 0.0}, "theirs": {"file": str(d / "theirs.wav"), "start": 0.0}} for k in range(1, 9)]}
    (d / "spec.json").write_text(json.dumps(spec))
    P.make(d / "spec.json", d / "out", d / "key" / "key.json", salt="0123456789abcdef")
    return d


def test_both_sides_come_out_as_loud_and_as_wide_and_nothing_tells_them_apart(made):
    for p in sorted((made / "out").iterdir()):
        a, b = (sf.read(p / (s + ".wav"))[0] for s in "AB")
        assert a.ndim == 1 and len(a) == len(b) == 10 * SR
        assert abs(alib.lufs(a) - alib.lufs(b)) < 0.3 and max(np.abs(a).max(), np.abs(b).max()) <= 0.96
        for x in (a, b):
            S = np.abs(np.fft.rfft(x)) ** 2
            f = np.fft.rfftfreq(len(x), 1 / SR)
            assert S[f > 16000].sum() < 1e-3 * S.sum()          # (white noise through a filter of order 8: 2.6e-4; my first 1e-5 asked of it what no filter of this conditioning does)
        assert not list(p.glob("*.mp4"))


def test_the_order_is_hidden_and_the_key_is_somewhere_else(made):
    k = json.load(open(made / "key" / "key.json"))["pairs"]
    sides = {v["ours"] for v in k.values()}
    assert sides == {"A", "B"}
    assert not any("ours" in f.read_text().lower() or "theirs" in f.read_text().lower() for f in (made / "out").rglob("*.md"))
    assert "key" not in {p.name for p in (made / "out").iterdir()}
    # (the same spec with another salt is another order, sooner or later)
    P.make(made / "spec.json", made / "out2", made / "key2.json", salt="fedcba9876543210")
    assert [v["ours"] for v in json.load(open(made / "key2.json"))["pairs"].values()] != [v["ours"] for v in k.values()]


def test_hits_are_found_where_they_are_with_the_same_eyes_on_both_sides(made):
    x = clip(3, hits=(1.0, 2.5, 5.0, 9.0))[:10 * SR]
    t = [h["t"] for h in P.hits_of(x)]
    assert len(t) == 4 and all(abs(a - b) < 0.02 for a, b in zip(t, (1.0, 2.5, 5.0, 9.0)))
    assert all(h["bright"] for h in P.hits_of(x))
    y = clip(4, hits=(1.0, 2.5, 5.0, 9.0), bright=False)[:10 * SR]
    assert not any(h["bright"] for h in P.hits_of(y))


def test_the_blind_tables_have_the_same_columns_and_no_names(made):
    p = made / "out" / "s01"
    body = (p / "table.md").read_text()
    assert "A" in body and "B" in body and body.count("|") > 20
    assert "brick" not in body and "pop" not in body.lower().split("pops")[0]
    assert (p / "sheet.jpg").exists() and (p / "what.txt").exists()


def test_the_key_has_the_log_and_how_many_of_its_sounds_the_eyes_found(made):
    log = (made / "key" / "log_s01.md").read_text()
    assert "pop" in log and "land" in log and "brick" in log and "push" in log
    j = json.load(open(made / "key" / "key.json"))["pairs"]["s01"]
    assert j["found"] == [2, 2]                   # (a pop and a landing, both where it was heard)


def test_shares_of_energy_are_shares():
    s = P.shares(clip(5)[:10 * SR])
    assert abs(sum(s.values()) - 1.0) < 1e-6 and len(s) == len(P.BANDS)


def test_a_hit_in_the_first_third_of_a_second_is_found_too():
    x = clip(6, hits=(0.1, 1.5), secs=12)
    pre = 0.01 * np.random.default_rng(9).standard_normal(int(0.6 * SR))
    t = [h["t"] for h in P.hits_of(x, pre)]
    assert len(t) == 2 and abs(t[0] - 0.1) < 0.02
    # (alone, without what was before it, the same eyes do not: that is why it is given)
    assert 0.1 not in [round(h["t"], 1) for h in P.hits_of(x)]
