"""joints.py on ways over the ground whose joints are known."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import joints as J

ZONES = [{"name": "forecourt", "area": [[100, 100], [120, 100], [120, 120], [100, 120]]}, {"name": "plaza", "area": [[-50, -50], [50, -50], [50, 50], [-50, 50]]}]


def way(x0, z0, vx, vz, secs, surf="smooth", state=0):
    v = float(np.hypot(vx, vz))
    return [dict(frame=f, x=round(x0 + vx * f / 60, 2), z=round(z0 + vz * f / 60, 2), v=v, surf=surf, state=state, y=1.0) for f in range(0, int(secs * 60) + 1, 6)]


def test_poured_concrete_has_a_joint_every_5_2_m_along_x_only():
    c = J.crossings(way(0.5, 3.0, 2.6, 0.0, 6.0), ZONES)
    front = [q for q in c if q["axle"] == 0]
    back = [q for q in c if q["axle"] == 1]
    # from 0.5 to 16.1: joints at 5.2, 10.4, 15.6
    assert len(front) == 3 and len(back) == 3
    assert abs(front[0]["t"] - (5.2 - 0.5 - 0.19) / 2.6) < 0.02
    assert abs((front[1]["t"] - front[0]["t"]) * 2.6 - 5.2) < 0.05
    assert abs((back[0]["t"] - front[0]["t"]) * 2.6 - 0.38) < 0.04
    assert J.crossings(way(0.5, 3.0, 0.0, 2.6, 6.0), ZONES) == []


def test_slabs_are_three_metres_both_ways():
    c = J.crossings(way(101.0, 101.0, 0.0, 3.0, 5.0), ZONES)
    front = [q for q in c if q["axle"] == 0]
    assert {q["of"] for q in c} == {"slab"}
    assert len(front) == 5 and abs((front[1]["t"] - front[0]["t"]) * 3.0 - 3.0) < 0.05


def test_none_in_the_air_on_a_wall_or_on_other_ground():
    assert J.crossings(way(0.5, 3.0, 2.6, 0.0, 6.0, state=1), ZONES) == []
    assert J.crossings(way(0.5, 3.0, 2.6, 0.0, 6.0, surf="brick"), ZONES) == []
    t = way(0.5, 3.0, 2.6, 0.0, 6.0)
    for q in t:
        q["y"] = 0.5
    assert J.crossings(t, ZONES) == []


def test_clicks_are_told_from_those_at_no_joint():
    c = J.crossings(way(0.5, 3.0, 2.6, 0.0, 6.0), ZONES)
    played = [dict(cat="crack_one", t=q["t"] + 0.01) for q in c[:-1]] + [dict(cat="crack_one", t=0.2), dict(cat="push", t=c[-1]["t"])]
    more = J.match(c, played)
    assert len(more) == 1
    assert [q["dt"] is not None for q in c] == [True] * (len(c) - 1) + [False]
    assert all(abs(q["dt"] - 0.01) < 1e-6 for q in c[:-1])
