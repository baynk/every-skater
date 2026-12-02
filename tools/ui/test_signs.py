"""Does signs.py find what there is to keep words away from? On what is made here, and on what the world was dressed with."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import signs  # noqa: E402

DRESS = {"fixed": [{"kind": "plate", "p": [1, 2, 3], "w": 1.2, "h": 0.4}, {"kind": "tie", "p": [9, 9, 9], "w": 0.38, "h": 0.38}, {"kind": "lamp", "p": [4, 5, 6], "w": 0.5, "h": 0.6},
                   {"kind": "plate", "p": [7, 7, 7], "w": 0.14, "h": 0.1}], "lamps": [[2.0, 10.0, -14.0]]}
PAINT = {"words": [{"text": "LIGHTS", "p": [67, 8, -26], "r": 2.0, "cap": 1.05}, {"text": "1", "p": [0, 0, 0], "r": 0.05, "cap": 0.1}]}
LAMPS = [{"p": [17.0, 5.3, -25.0]}]
WORLD = {"info": {"lamps": [{"pos": [-4.6, 4.95, -29.2], "h": 4.25}]}}


def test_signs_lamps_and_words_are_in_it():
    s = signs.gather(DRESS, PAINT, LAMPS, WORLD)
    at = {tuple(x[:3]): x[3] for x in s}
    assert at[(1, 2, 3)] == 0.6, "a plate is as large as its longer half"
    assert at[(67, 8, -26)] == 2.0, "painted words"
    assert (4, 5, 6) in at and (2.0, 10.0, -14.0) in at and (17.0, 5.3, -25.0) in at, "lamps"
    top = [x for x in s if abs(x[0] + 4.6) < 0.01 and abs(x[2] + 29.2) < 0.01]
    assert top and abs(top[0][1] - (4.95 + 4.25)) < 0.5, "a street lamp is where its lantern hangs: %s" % top


def test_what_nobody_reads_is_not():
    s = signs.gather(DRESS, PAINT, LAMPS, WORLD)
    at = {tuple(x[:3]) for x in s}
    assert (9, 9, 9) not in at, "a tie plate is no sign"
    assert (7, 7, 7) not in at and (0, 0, 0) not in at, "nor is a small mark"


def test_the_games_file_is_what_the_world_was_dressed_with():
    d = json.load(open(signs.OUT))
    assert len(d["signs"]) > 150
    assert all(len(x) == 4 and 0.1 < x[3] < 6.0 for x in d["signs"])
