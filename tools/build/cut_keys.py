"""The first FRAMES frames of saved keys (rounds/NN/player/keys.json), every key that is down then let go: one whole run out of ten minutes, for what opens a window.

    python3 tools/build/cut_keys.py IN.json OUT.json FRAMES        python3 tools/build/cut_keys.py --self
"""
import json
import sys


def cut(d, n):
    ev = [list(e) for e in d["events"] if e[0] < n]
    down = {}
    for f, k, on in ev:
        down[k] = on
    ev += [[n - 1, k, False] for k in sorted(down) if down[k]]
    return {"frames": n, "events": ev}


def self_test():
    d = {"frames": 100, "events": [[1, "w", True], [5, "a", True], [6, "a", False], [40, "w", False], [60, "j", True]]}
    assert cut(d, 30) == {"frames": 30, "events": [[1, "w", True], [5, "a", True], [6, "a", False], [29, "w", False]]}
    assert cut(d, 50) == {"frames": 50, "events": d["events"][:4]}
    print("cut_keys: 2 tests, 0 red")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self"]:
        self_test()
    else:
        json.dump(cut(json.load(open(sys.argv[1])), int(sys.argv[3])), open(sys.argv[2], "w"))
