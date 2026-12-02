"""The blind wavs made again from the truth that is there (tools/audio/testset.py again): the saved features belong to it."""
import json
import sys
from pathlib import Path
import numpy as np
import pytest
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import testset as T


def test_again_writes_under_the_old_names_and_leaves_the_truth_alone(tmp_path, monkeypatch):
    monkeypatch.setattr(T, "OUT", tmp_path)
    (tmp_path / "truth.json").write_text(json.dumps({"aaa": dict(truth="real", kind="long", group="g", note="one"), "bbb": dict(truth="other", kind="long", group="g", note="two"), "ccc": dict(truth="other", kind="long", group="g", note="gone")}))
    before = (tmp_path / "truth.json").read_bytes()
    x = 0.1 * np.random.default_rng(0).standard_normal(48000)
    # (a source that came later stands before them: the old names do not depend on the order)
    monkeypatch.setattr(T, "items", lambda want=None: [(x, "real", "long", "g", "new"), (x, "other", "long", "g", "two"), (x, "real", "long", "g", "one")])
    monkeypatch.setattr(T, "prep", lambda y: y)
    made, missing = T.again()
    assert made == 2 and missing == ["gone"]
    assert sorted(p.name for p in (tmp_path / "blind").glob("*.wav")) == ["aaa.wav", "bbb.wav"]
    assert (tmp_path / "truth.json").read_bytes() == before


def test_only_what_is_wanted_and_not_what_is_there(tmp_path, monkeypatch):
    monkeypatch.setattr(T, "OUT", tmp_path)
    (tmp_path / "truth.json").write_text(json.dumps({"aaa": dict(truth="real", kind="long", group="g", note="one@90"), "bbb": dict(truth="other", kind="long", group="g", note="two")}))
    asked = []
    def items(want=None):
        asked.append(want)
        return [(np.ones(48000) * 0.1, "real", "long", "g", "one@90"), (np.ones(48000) * 0.1, "other", "long", "g", "two")]
    monkeypatch.setattr(T, "items", items)
    monkeypatch.setattr(T, "prep", lambda y: y)
    assert T.again("one")[0] == 1 and (tmp_path / "blind/aaa.wav").exists() and not (tmp_path / "blind/bbb.wav").exists()
    assert T.again("one")[0] == 0


def test_the_truth_is_never_written_over(tmp_path, monkeypatch):
    monkeypatch.setattr(T, "OUT", tmp_path)
    (tmp_path / "truth.json").write_text("{}")
    with pytest.raises(SystemExit):
        T.main()
