"""Asking an audio-language model (tools/audio/ask_lm.py): what does not need one."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import ask_lm as A

SR = alib.SR


def test_an_answer_is_read_off_the_first_words_chances():
    top = [{"token": "A", "logprob": np.log(0.6)}, {"token": " B", "logprob": np.log(0.2)}, {"token": "a", "logprob": np.log(0.05)}, {"token": "The", "logprob": np.log(0.15)}]
    assert abs(A.chance(top, "A", "B") - 0.65 / 0.85) < 1e-6
    assert A.chance([{"token": "The", "logprob": -0.1}], "A", "B") is None
    top = [{"token": "Yes", "logprob": np.log(0.7)}, {"token": "no", "logprob": np.log(0.1)}]
    assert abs(A.chance(top, "Yes", "No") - 0.875) < 1e-6


def test_right_means_right_in_both_orders():
    # p: chance it gives to A; good is A first, then B
    assert A.right(0.9, 0.2) == "right"
    assert A.right(0.9, 0.7) == "order"           # it likes A whatever A is
    assert A.right(0.1, 0.8) == "wrong"
    assert A.right(None, 0.2) == "no answer"


def test_hits_that_come_late_are_the_same_hits():
    r = np.random.default_rng(4)
    x = 0.01 * r.standard_normal(4 * SR)
    for t in (0.5, 1.5, 2.5):
        i = int(t * SR)
        x[i:i + 4800] += 0.5 * r.standard_normal(4800) * np.exp(-np.arange(4800) / 500)
    y = A.late(x, 0.15)
    e = lambda z, t: np.sum(z[int(t * SR):int((t + 0.06) * SR)] ** 2)
    for t in (0.5, 1.5, 2.5):
        assert e(y, t + 0.15) > 5 * e(y, t) and e(y, t + 0.15) > 0.4 * e(x, t)
    assert len(y) == len(x)


def test_every_question_has_sets_whose_answer_is_known():
    for q, v in A.QUESTIONS.items():
        assert v["must"] and set(v["must"]) <= set(v["sets"]) <= set(A.SETS)
        assert v["ask"].endswith("?")


def test_a_question_passes_only_if_its_own_sets_do():
    res = {"being there": {s: dict(right=9, n=10) for s in A.QUESTIONS["being there"]["sets"]}}
    assert A.passes(res, "being there")
    res["being there"][A.QUESTIONS["being there"]["must"][0]] = dict(right=7, n=10)
    assert not A.passes(res, "being there")


def test_one_clip_at_a_time_is_right_if_the_better_one_gets_the_higher_chance():
    assert A.right_one(0.9, 0.2) == "right"
    assert A.right_one(0.2, 0.9) == "wrong"
    assert A.right_one(0.5, 0.5) == "order"       # it cannot tell
    assert A.right_one(None, 0.5) == "no answer"
    for v in A.QUESTIONS.values():
        assert v["one"].endswith("?")


def test_both_ways_of_asking_are_counted_the_same_way():
    two = {"mix|dull|%d" % k: dict(good_first=0.9, bad_first=0.1, words=["A", "B"]) for k in range(10)}
    one = {"mix|dull|%d" % k: dict(good=0.9, bad=0.1) for k in range(10)}
    assert A.table(two) == A.table(one)
    assert A.table(one)["mix"]["dull"]["right"] == 10


def test_no_model_over_what_this_mac_may_hold_is_started(tmp_path, monkeypatch):
    import pytest
    for n, gb in (("m-Q4.gguf", 5), ("mmproj-big.gguf", 3), ("mmproj-small.gguf", 1)):
        with open(tmp_path / n, "wb") as f:
            f.truncate(int(gb * 1000))
    monkeypatch.setattr(A, "MOST_GB", 0.5 + 6.5e-6)
    assert [p.name for p in A.files_of(tmp_path)] == ["m-Q4.gguf", "mmproj-small.gguf"]
    monkeypatch.setattr(A, "MOST_GB", 0.5 + 5.5e-6)
    with pytest.raises(SystemExit):
        A.files_of(tmp_path)


def test_a_question_that_cannot_pass_any_more_is_left_off():
    m = A.QUESTIONS["mix"]["must"][0]
    assert not A.lost({"mix": {m: dict(right=6, n=8)}}, "mix")
    assert A.lost({"mix": {m: dict(right=6, n=9)}}, "mix")
    o = next(s for s in A.QUESTIONS["mix"]["sets"] if s not in A.QUESTIONS["mix"]["must"])
    assert not A.lost({"mix": {o: dict(right=0, n=9)}}, "mix")


def test_the_server_keeps_nothing_it_does_not_need():
    c = A.command(Path("m.gguf"), Path("mm.gguf"), 1234)
    has = lambda *w: any(c[i:i + len(w)] == list(w) for i in range(len(c)))
    assert has("-c", "1024") and has("-b", "256") and has("-ub", "256") and has("--parallel", "1")
    assert has("--cache-ram", "0") and has("--ctx-checkpoints", "0") and has("--no-warmup") and has("-ctk", "q8_0") and has("-ctv", "q8_0") and has("--fit", "off")


def test_how_much_memory_a_process_has_is_asked_of_the_system():
    import os
    x = np.ones(60_000_000)
    res, foot = A.memory(os.getpid())
    assert 0.4 < foot < 8 and 0.4 < res < 8
    del x
    assert A.memory(999999) == (0.0, 0.0)


def test_every_clip_is_written_down_before_the_next_is_asked(tmp_path, monkeypatch):
    import json
    import pytest
    monkeypatch.setattr(A, "KEEP", tmp_path)
    monkeypatch.setattr(A, "QUESTIONS", {"mix": A.QUESTIONS["mix"]})
    monkeypatch.setattr(A, "known", lambda s: [("good", "bad")] * 10)
    monkeypatch.setattr(A, "ready", lambda x: x)
    monkeypatch.setattr(A, "tight", lambda: "")
    n = []
    class M:
        def __init__(self, name): pass
        def __enter__(self): return self
        def __exit__(self, *a): pass
        def check(self): pass
        def one(self, x, ask):
            n.append(x)
            if len(n) == 2:
                raise RuntimeError("the Mac went down")
            return 0.9, "Yes"
    monkeypatch.setattr(A, "Server", M)
    with pytest.raises(RuntimeError):
        A.run("m", "test1", 100)
    d = json.load(open(tmp_path / "m_test1.json"))
    assert len(d) == 1 and list(d.values())[0]["good"] == 0.9 and "bad" not in list(d.values())[0]
    assert A.table(d) == {}                       # (half a pair is no pair)
    n.clear()
    def again(self, x, ask):
        n.append(x)
        raise KeyError("enough")
    M.one = again
    with pytest.raises(KeyError):                 # it goes on with the other half
        A.run("m", "test1", 100)
    assert n == ["bad"]


def test_it_stops_before_the_next_clip_when_memory_is_tight(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(A, "KEEP", tmp_path)
    monkeypatch.setattr(A, "known", lambda s: [("good", "bad")] * 10)
    monkeypatch.setattr(A, "ready", lambda x: x)
    monkeypatch.setattr(A, "tight", lambda: "memory is tight: a test")
    class M:
        def __init__(self, name): raise AssertionError("started")
    monkeypatch.setattr(A, "Server", M)
    A.run("m", "test1", 100)
    assert "memory is tight" in capsys.readouterr().out


def test_the_server_goes_when_we_are_told_to_go(tmp_path):
    import os
    import signal
    import subprocess
    import time
    code = ("import sys; sys.path.insert(0, %r)\nimport ask_lm as A, time\nA.command = lambda m, mm, port: ['sleep', '60']\nA.files_of = lambda d: (None, None)\nA.KEEP = __import__('pathlib').Path(%r)\n"
            "A.Server.up = lambda self: True\nwith A.Server('x') as s:\n    print(s.p.pid, flush=True)\n    time.sleep(60)\n") % (str(Path(A.__file__).parent), str(tmp_path))
    p = subprocess.Popen([sys.executable, "-c", code], stdout=subprocess.PIPE, text=True)
    child = int(p.stdout.readline())
    os.kill(child, 0)
    p.send_signal(signal.SIGTERM)
    p.wait(20)
    time.sleep(0.2)
    try:
        os.kill(child, 0)
        assert False, "it is still there"
    except ProcessLookupError:
        pass
