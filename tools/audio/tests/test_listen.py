"""Tests for the listening model's command line. Written before listen.py.

Run: .venv/bin/python -m pytest -q tools/audio/tests/test_listen.py   (about a minute: loads three models)
"""
import json, subprocess, sys
from pathlib import Path
import numpy as np
import pytest
import soundfile as sf

ROOT = Path(__file__).resolve().parents[3]
PY = str(ROOT / ".venv/bin/python")


def run(*files, extra=()):
    p = subprocess.run([PY, "-I", str(ROOT / "tools/audio/listen.py"), "--json", "-", *extra, *map(str, files)], capture_output=True, text=True, timeout=1500)
    assert p.returncode == 0, p.stderr[-2000:]
    return json.loads(p.stdout)


@pytest.fixture(scope="module")
def results(tmp_path_factory):
    d = tmp_path_factory.mktemp("w")
    sr = 48000
    t = np.arange(3 * sr) / sr
    sf.write(d / "tone.wav", 0.3 * np.sin(2 * np.pi * 440 * t), sr)
    sf.write(d / "silence.wav", np.zeros(sr), sr)
    truth = json.load(open(ROOT / "work/audio/testset/truth.json"))
    real = next(h for h, v in truth.items() if v["note"].startswith("raw-mayhem-2021.mp4@90"))
    wav = ROOT / f"work/audio/testset/blind/{real}.wav"
    if not wav.exists():                              # (the wavs of the test set are made again when they are wanted)
        sys.path.insert(0, str(ROOT / "tools/audio"))
        import testset
        testset.again("raw-mayhem-2021.mp4@90")
    out = run(d / "tone.wav", d / "silence.wav", ROOT / f"work/audio/testset/blind/{real}.wav")
    return out


def test_one_result_per_file_in_order(results):
    assert [Path(r["file"]).name.split(".")[0] for r in results][:2] == ["tone", "silence"]
    assert len(results) == 3


def test_fields(results):
    for r in results:
        for k in ("file", "seconds", "tags", "p_real_skate", "p_other", "p_synth", "p_game", "verdict"):
            assert k in r, k
        assert abs(r["p_real_skate"] + r["p_other"] + r["p_synth"] + r["p_game"] - 1) < 1e-3


def test_tone_and_silence_are_not_skating(results):
    assert results[0]["p_real_skate"] < 0.5 and results[0]["verdict"] != "real skateboarding"
    assert results[1]["verdict"] != "real skateboarding"


def test_known_skating_scores_above_the_tone(results):
    assert results[2]["p_real_skate"] > results[0]["p_real_skate"]
