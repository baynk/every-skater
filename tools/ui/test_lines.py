"""Does lines.py choose lines that are different from one another, long, and all over the place? On what is made here, and on what is in the game."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lines  # noqa: E402

META = {"groups": {str(i): {"name": "O%d" % i, "zone": "a" if i < 10 else "b", "kind": "ledge"} for i in range(1, 30)}}


def line(*seq, value=100):
    return {"seq": list(seq), "value": value, "secs": 5.0}


def test_each_obstacle_once_in_the_order_they_come():
    assert lines.places(line(3, 4, 3, 5, 5, 6), META) == [3, 4, 5, 6]
    assert lines.places(line(3, 4, 10007, 99, 5, 6), META) == [3, 4, 5, 6], "what has no name of its own is not asked for"


def test_short_ones_and_the_same_again_are_left():
    got = lines.choose([line(1, 2, 3), line(1, 2, 3, 4, 5), line(1, 2, 3, 4), line(2, 3, 4, 5, 6), line(11, 12, 13, 14)], META)
    assert [g["places"] for g in got] == [[1, 2, 3, 4, 5], [11, 12, 13, 14]], got


def test_not_all_from_one_district():
    many = [line(*[1 + (k * 3 + j) % 9 for j in range(4)], value=k) for k in range(9)] + [line(*[10 + (k * 4 + j) % 18 for j in range(5)], value=k) for k in range(6)]
    got = lines.choose(many, META, each=2)
    assert len([g for g in got if g["zone"] == "a"]) <= 2 and len([g for g in got if g["zone"] == "b"]) <= 2, got
    assert len({tuple(g["places"]) for g in got}) == len(got)
    assert len({g["id"] for g in got}) == len(got)


def test_what_is_in_the_game_is_there():
    d = json.load(open(lines.OUT))
    meta = json.load(open(os.path.join(lines.ROOT, "game", "level", "meta.json")))
    assert 16 <= len(d["lines"]) <= 30, len(d["lines"])
    for g in d["lines"]:
        assert len(g["places"]) >= 4 and len(set(g["places"])) == len(g["places"])
        for p in g["places"]:
            assert meta["groups"][str(p)]["name"], p
    assert len({g["zone"] for g in d["lines"]}) >= 6
