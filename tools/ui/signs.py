"""Where there are lamps and signs, for words on the picture to keep off them.

  .venv/bin/python tools/ui/signs.py            writes game/plan/signs.json: {"signs": [[x, y, z, how far it reaches], ...]}, in metres

Read from what the world was dressed with (tools/art: work/art/geo/{dress,paint,lamps,world}.json). Run it again when that was made anew.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GEO = os.path.join(ROOT, "work", "art", "geo")
OUT = os.path.join(ROOT, "game", "plan", "signs.json")
LEAST = 0.15          # m: what reaches less far nobody reads from where the camera is
LAMP = 0.30


def gather(dress, paint, lamps, world):
    out = []
    for f in dress["fixed"]:
        if f["kind"] in ("plate", "lamp"):
            out.append(f["p"] + [max(f["w"], f["h"]) / 2])
    out += [list(p) + [LAMP] for p in dress.get("lamps", [])]
    out += [list(w["p"]) + [w["r"]] for w in paint["words"]]
    out += [list(p["p"]) + [LAMP] for p in lamps]
    for p in world["info"]["lamps"]:
        out.append([p["pos"][0], p["pos"][1] + p["h"], p["pos"][2], LAMP])
    return [[round(v, 3) for v in x] for x in out if x[3] >= LEAST]


def main():
    s = gather(*[json.load(open(os.path.join(GEO, n + ".json"))) for n in ("dress", "paint", "lamps", "world")])
    with open(OUT, "w") as f:
        f.write('{"signs": [\n' + ",\n".join(json.dumps(x) for x in s) + "\n]}\n")
    print("%d signs and lamps: %s" % (len(s), OUT))


if __name__ == "__main__":
    main()
