"""Where the game hears water fall is where the world has it fall (game/src/audio/place_sound.gd: INTAKE, UPPER; tools/art/dam.py: DAMS)."""
import re
from pathlib import Path
import numpy as np
import pytest

ROOT = Path(__file__).resolve().parents[3]
DAM = ROOT / "tools/art/dam.py"


def spill(name):
    """The two ends of where water comes down, (x, z), on the crest's chord."""
    t = DAM.read_text()
    m = re.search(r'dict\(name="%s", a=\(([-\d., ]+)\), b=\(([-\d., ]+)\)' % name, t)
    s = re.search(r"spill=\(([\d.]+), ([\d.]+)\)", t[m.start():])
    a, b = (np.array([float(v) for v in m.group(i).split(",")]) for i in (1, 2))
    return [a + (b - a) * float(s.group(i)) for i in (1, 2)]


@pytest.mark.skipif(not DAM.exists(), reason="the dams are not here yet")
@pytest.mark.parametrize("name,const", [("intake", "INTAKE"), ("upper", "UPPER")])
def test_the_dams_are_heard_where_they_stand(name, const):
    g = (ROOT / "game/src/audio/place_sound.gd").read_text()
    m = re.search(const + r' := \{"a": Vector2\(([-\d., ]+)\), "b": Vector2\(([-\d., ]+)\)\}', g)
    ours = [np.array([float(v) for v in m.group(i).split(",")]) for i in (1, 2)]
    theirs = spill(name)
    d = min(max(np.linalg.norm(ours[0] - theirs[0]), np.linalg.norm(ours[1] - theirs[1])), max(np.linalg.norm(ours[0] - theirs[1]), np.linalg.norm(ours[1] - theirs[0])))
    assert d < 12.0, (ours, theirs)
