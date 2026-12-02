"""The trees' bark is a ground of its own ("bark"), so that the simulation knows a tree from timber (nobody skates a tree).

    python3 tools/level/bark.py [--level game/level]                 writes it into col.json: the surf of the colliders that are trees, nothing else
    python3 tools/level/bark.py --check OLD_col.json [--level ...]   proves that: every other byte of col.json is OLD's; prints the sums of the other files

export.py calls own() as it writes col.json, so a build says the same. The triangles keep the order they have as "wood" (col.bin, the prover's key of the level and meta.json stay byte for byte).
"""
import argparse
import hashlib
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAME, WAS, IS = "Tree", "wood", "bark"


def own(chunks, objects):
    """Gives the trees' objects and chunks their own surf, in place. A chunk is all tree or not at all."""
    of = [r for o in objects if o["name"] == NAME and o["surf"] == WAS for r in o["ranges"]]
    n = 0
    for c in chunks:
        a, b = c["start"], c["start"] + c["count"]
        t = sum(max(0, min(b, s + k) - max(a, s)) for s, k in of)
        assert t in (0, c["count"]), "chunk from %d is %d of %d triangles of a tree" % (a, t, c["count"])
        if t:
            assert c["surf"] == WAS
            c["surf"] = IS
            n += 1
    for o in objects:
        if o["name"] == NAME and o["surf"] == WAS:
            o["surf"] = IS
    return n


def text(js):
    return json.dumps(js, separators=(",", ":"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--level", default=os.path.join(ROOT, "game", "level"))
    ap.add_argument("--check", default="")
    a = ap.parse_args()
    fn = os.path.join(a.level, "col.json")
    if a.check:
        old = json.load(open(a.check))
        assert text(old) == open(a.check).read(), "OLD is not written as export.py writes"
        n = own(old["chunks"], old["objects"])
        same = text(old) == open(fn).read()
        print("col.json is OLD's with %d chunks of the trees named %s and nothing else: %s" % (n, IS, same))
        tris = sum(c["count"] for c in old["chunks"] if c["surf"] == IS)
        print("triangles of bark %d of %d, bodies %d" % (tris, old["tris"], len(old["chunks"])))
        for f in ("col.bin", "edges.json", "meta.json"):
            print(f, hashlib.md5(open(os.path.join(a.level, f), "rb").read()).hexdigest())
        raise SystemExit(0 if same else 1)
    js = json.load(open(fn))
    assert text(js) == open(fn).read(), "col.json is not written as export.py writes"
    n = own(js["chunks"], js["objects"])
    if n:
        open(fn, "w").write(text(js))
    print("%d chunks are %s now" % (n, IS))


if __name__ == "__main__":
    main()
