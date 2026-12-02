#!/usr/bin/env python3
"""What went through the trees' crowns in the rows of A (surf_*.jsonl) and the walls and falls (walls_*, falls_*): how thick is the wood of the trees there? Leaves and twigs give way (main, Nov 28): a board,
a hand or a head among them is not "passed through a surface"; trunks and boughs have to hold.   crowns.py FOLDER_OF_ROWS [--level DIR]
A hit is foliage when what it went through is less than TWIG thick (straight through from the hit, along its normal), a bough when it is more; what cannot be measured counts as a bough."""
import collections
import glob
import json
import os
import struct
import sys

TWIG = 0.05                         # m: thicker than a thumb has to hold
NAME = "Tree"
JUDGED = ("through board", "through body", "through legs", "went through: head", "went through: hips", "went through: chest", "went through: board", "through drawn board", "through drawn body", "inside")


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def vec(x):
    if isinstance(x, (list, tuple)):
        return tuple(float(v) for v in x)
    return tuple(float(v) for v in x.strip("()").split(","))


class Wood:
    def __init__(self, level):
        d = json.load(open(os.path.join(level, "col.json")))
        raw = open(os.path.join(level, "col.bin"), "rb").read()
        self.tris = []
        for o in d["objects"]:
            if o["name"] != NAME:
                continue
            for a, n in o["ranges"]:
                for k in range(a, a + n):
                    v = struct.unpack("<9f", raw[k * 36:k * 36 + 36])
                    self.tris.append((v[0:3], v[3:6], v[6:9]))

    def thick(self, at, n):
        """How far it is from a hit, straight in along the normal's back, to where that wood ends (None: nothing there)."""
        p = tuple(at[i] - n[i] * 0.002 for i in range(3))
        d = (-n[0], -n[1], -n[2])
        best = None
        for a, b, c in self.tris:
            e1, e2 = sub(b, a), sub(c, a)
            h = cross(d, e2)
            det = dot(e1, h)
            if abs(det) < 1e-12:
                continue
            s = sub(p, a)
            u = dot(s, h) / det
            if u < 0 or u > 1:
                continue
            q = cross(s, e1)
            v = dot(d, q) / det
            if v < 0 or u + v > 1:
                continue
            t = dot(e2, q) / det
            if t > 1e-4 and (best is None or t < best):
                best = t
        return None if best is None else best + 0.002


def count(rows, wood):
    out = {"hits": 0, "foliage": collections.Counter(), "boughs": collections.Counter(), "told": collections.Counter(), "unknown": 0, "thinnest": None, "looked_at": 0}
    for r in rows:
        for key, f in r["faults"].items():
            who = f.get("object") or (key.split("|") + ["", ""])[1]
            if not who.endswith("/" + NAME):
                continue
            chk = f.get("check") or key.split("|")[0]
            n = int(f["n"])
            if chk.startswith("tree's top: "):
                out["hits"] += n
                out["told"][chk] += n
                continue
            if chk not in JUDGED:
                continue
            out["hits"] += n
            ex = (f.get("examples") or [{}])[0]
            fa = ex.get("fault", ex)
            t = None
            if fa.get("n") is not None and (fa.get("at_hit") or fa.get("at")):
                t = wood.thick(vec(fa.get("at_hit") or fa.get("at")), vec(fa["n"]))
                out["looked_at"] += 1
            if t is None:
                out["unknown"] += n
            elif t >= TWIG and (out["thinnest"] is None or t < out["thinnest"]):
                out["thinnest"] = t
            (out["foliage"] if t is not None and t < TWIG else out["boughs"])[chk] += n
    for k in ("foliage", "boughs", "told"):
        out[k] = dict(out[k])
    return out


def sentence(c):
    n = lambda d: ", ".join("%s %d" % kv for kv in d.items()) or "none"
    judged = sum(c["foliage"].values()) + sum(c["boughs"].values())
    return ("foliage, accepted: %d of %d hits of a board, body or head in the trees' crowns (leaves and twigs give way: thinner than %.0f cm; found: %s), boughs and trunks, counted as passed through: %s (the thinnest %s); "
            "pictures and legs there, told: %s%s" % (sum(c["foliage"].values()), judged, TWIG * 100, n(c["foliage"]), n(c["boughs"]), "%.2f m" % c["thinnest"] if c["thinnest"] is not None else "not measured", n(c["told"]),
                                                     "; %d not measured, taken as boughs" % c["unknown"] if c["unknown"] else ""))


def rows_in(folder, kinds=("surf", "walls", "falls")):
    out = []
    for k in kinds:
        for f in sorted(glob.glob(os.path.join(folder, k + "_*.jsonl"))):
            for line in open(f):
                try:
                    out.append(json.loads(line))
                except ValueError:
                    pass
    return out


def main(argv):
    level = argv[argv.index("--level") + 1] if "--level" in argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "level")
    folder = argv[0]
    print(sentence(count(rows_in(folder), Wood(level))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]) if len(sys.argv) > 1 else (print(__doc__) or 2))
