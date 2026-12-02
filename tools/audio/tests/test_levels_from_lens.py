import sys, re
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))
import levels_from_lens as L


def game_curve():
    s = (ROOT / "game/src/audio/skate_sound.gd").read_text()
    m = re.search(r"const HEARS: Array\[Vector2\] = \[(.*?)\]\s", s)
    return [tuple(map(float, q)) for q in re.findall(r"Vector2\(([\d.]+), ([\d.]+)\)", m.group(1))]


def test_a_curve_is_what_the_game_has():
    k = game_curve()
    f = L.curve(" ".join("%g/%g" % q for q in k[1:]))
    for d, h in k:
        assert abs(float(f(np.array([d]))[0]) - h) < 1e-9
    assert float(f(np.array([30.0]))[0]) == 30.0
    assert (np.diff(f(np.arange(0.3, 15, 0.01))) > 0).all()


def test_none_is_the_lens_itself():
    d = np.array([0.5, 2.7, 4.7])
    assert (L.curve("-")(d) == d).all()


def test_twice_as_far_is_six_softer_and_the_ceiling_holds():
    assert abs(float(L.ear(np.array(4.0)) - L.ear(np.array(8.0))) - 6.02 - 20 * np.log10((1 - 4 / 90) / (1 - 8 / 90))) < 0.05
    assert float(L.ear(np.array(0.1))) <= 6.0 - 3.0


def test_the_gain_is_laid_on_where_the_picture_is():
    x = np.ones(48000)
    g = np.r_[np.zeros(30), np.full(30, 6.0206)]
    y = L.moved(x, 48000, g)
    assert abs(y[1000] - 1) < 1e-6 and abs(y[40000] - 2) < 1e-3


if __name__ == "__main__":
    n = 0
    for k, f in list(globals().items()):
        if k.startswith("test_"):
            f(); n += 1
    print(n, "tests OK")
