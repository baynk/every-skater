"""Tests of the pictures of a sound pair (tools/audio/pair_pictures.py) and of what the listening model is asked (tools/audio/heard.py). Written before either.

Run: .venv/bin/python -m pytest -q tools/audio/tests/test_pair_pictures.py
"""
import re, sys
from pathlib import Path
import numpy as np
import pytest
import soundfile as sf
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))
import pair_pictures as P
import heard as H

SR = 48000


@pytest.fixture(scope="module")
def pair(tmp_path_factory):
    d = tmp_path_factory.mktemp("secret_ours_theirs_place") / "s01"
    d.mkdir()
    r = np.random.default_rng(3)
    n = int(8.4 * SR)
    for s, at in (("A", 3.1), ("B", 5.55)):
        x = 0.01 * r.standard_normal(n)
        k = int(at * SR)
        x[k:k + 2400] += 0.5 * r.standard_normal(2400) * np.exp(-np.arange(2400) / 300)
        sf.write(d / (s + ".wav"), x, SR)
    P.pictures(d)
    return d


def test_every_picture_is_there_and_large(pair):
    for s in "AB":
        im = Image.open(pair / (s + "_spec.jpg"))
        assert im.width == 2200 and im.height >= 800
        # (8.4 s: five of two seconds, the last of 0.4)
        assert sorted(p.name for p in pair.glob(s + "_s?.jpg")) == ["%s_s%d.jpg" % (s, i) for i in range(5)]
        for i in range(5):
            assert Image.open(pair / ("%s_s%d.jpg" % (s, i))).width >= 1400
    assert Image.open(pair / "levels.jpg").width == 2200


def test_a_hit_is_seen_where_it_is(pair):
    """The picture of 2 to 4 s of A has a bright line at 3.1 s, that of 0 to 2 s none; B's is in 4 to 6 s."""
    def bright(name):
        x = np.asarray(Image.open(pair / name).convert("L"), float)
        # (inside the picture: the page around it is white)
        col = x[int(0.15 * x.shape[0]):int(0.6 * x.shape[0]), int(0.10 * x.shape[1]):int(0.96 * x.shape[1])].mean(axis=0)
        return col.max() - np.median(col)
    assert bright("A_s1.jpg") > bright("A_s0.jpg") + 10
    assert bright("B_s2.jpg") > bright("B_s0.jpg") + 10


def test_both_sides_have_one_scale(pair):
    """The same loudness is the same colour on both sides: one scale for the pair (a quiet side is not made as bright as a loud one)."""
    S = P.sides(pair)
    a, b = P.scale(S)
    assert a == b or (a, b) == P.scale(S)
    x = P.image(S["A"], *P.scale(S)[:2], SR)
    y = P.image(S["A"] * 0.1, *P.scale(S)[:2], SR)
    assert x.mean() > y.mean() + 10.0


def test_nothing_says_whose_it_is(pair):
    """No path, no name of a file that says which side is whose, in any picture's bytes."""
    for p in list(pair.glob("*.jpg")):
        b = p.read_bytes()
        assert not re.search(rb"secret|ours|theirs|sound_|final|rounds|Users|matplotlib|/work/", b), p.name


def test_the_text_of_the_listener_is_the_same_for_both_sides():
    """heard_A.txt and heard_B.txt: the same three questions, the same words of what the machine is worth, the side's letter and nothing else about it."""
    tags = [("Skateboard", 0.61), ("Music", 0.22), ("Vehicle", 0.05)]
    two = [(0.0, 2.0, [("a skateboard landing on concrete", 0.31), ("music", 0.12)]), (2.0, 4.0, [("footsteps", 0.2), ("static", 0.1)])]
    groups = {"board": 0.61, "music": 0.22, "voices": 0.03, "wind, water, traffic": 0.04}
    a = H.text("A", tags, two, groups)
    b = H.text("B", tags, two, groups)
    assert a.replace("A", "B", 1) == b or a.replace("side A", "side B") == b
    for q in ("What sounds are in it", "What is heard in each two seconds", "How much of it is"):
        assert q in a
    assert "not an ear" in a and "0.0 to 2.0 s" in a and "2.0 to 4.0 s" in a
    assert not re.search(r"ours|theirs|game", a, re.I)


def test_the_groups_are_of_the_labels_the_model_has():
    """Every label of the groups is one that the tagger knows (a typing mistake would make a group empty and nobody would see it)."""
    import models
    lab = H.labels()
    for g, names in H.GROUPS.items():
        assert names and all(n in lab for n in names), (g, [n for n in names if n not in lab])
