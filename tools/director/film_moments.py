#!/usr/bin/env python3
"""The ten moments as they are filmed for the pairs: the tapes cut to what is seen, and the spec of tools/critic/pairs.py.

    film_moments.py MOMENTS.json OUT --theirs rounds/02/pairs_3/spec.json [--secs 10]

Writes OUT/tapes/qNN_<tape>.json (the tape up to a second after what is seen; a run that falls is left whole), OUT/spec.json (our films: OUT/films/qNN_<tape>.mp4, beginning at the moment's start + 0.1 s,
that is how much later than the tape a film begins; theirs: as they were, by the order of the moments) and OUT/films.txt: a line for each film, "TAPE OUT.mp4" for tools/film/film_game.sh.
The pairs are made by: pairs.py make OUT/spec.json DIR --key KEY.json   (the key says which is ours: not where the judges look).
"""
import argparse
import base64
import json
import os
import sys

LEAD = 0.1           # s of film before the run's first tick (the films of Nov 27)
AFTER = 1.0          # s of tape that is kept after what is seen


def cut(d, secs):
    """The tape up to that second (nothing else is changed)."""
    if int(d.get("falls", 0)) > 0:
        return d
    b = base64.b64decode(d["tape"])
    n = int(round(secs * 120)) * 3
    if len(b) > n:
        d["tape"] = base64.b64encode(b[:n]).decode()
    return d


def name(i, m):
    return "q%02d_%s" % (i + 1, os.path.basename(m["tape"])[:-5])


def spec(moments, old, films):
    if len(moments) != len(old["pairs"]):
        sys.exit("%d moments and %d pairs" % (len(moments), len(old["pairs"])))
    out = []
    for i, (m, p) in enumerate(zip(moments, old["pairs"])):
        q = {"id": p["id"], "what": p["what"], "ours": {"film": "%s/%s.mp4" % (films, name(i, m)), "start": round(float(m["start"]) + LEAD, 3)}, "theirs": p["theirs"]}
        if "secs" in p:
            q["secs"] = p["secs"]
        out.append(q)
    return {"pairs": out}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("moments")
    ap.add_argument("out")
    ap.add_argument("--theirs", required=True)
    ap.add_argument("--secs", type=float, default=10.0)
    ap.add_argument("--films", default="", help="how the films are called in the spec (from the project's root); OUT/films")
    a = ap.parse_args()
    moments = json.load(open(a.moments))
    s = spec(moments, json.load(open(a.theirs)), a.films or os.path.join(a.out, "films"))
    os.makedirs(os.path.join(a.out, "tapes"), exist_ok=True)
    os.makedirs(os.path.join(a.out, "films"), exist_ok=True)
    lines = []
    for i, m in enumerate(moments):
        t = cut(json.load(open(m["tape"])), float(m["start"]) + a.secs + AFTER)
        p = os.path.abspath(os.path.join(a.out, "tapes", name(i, m) + ".json"))
        json.dump(t, open(p, "w"))
        lines.append("%s %s" % (p, os.path.abspath(os.path.join(a.out, "films", name(i, m) + ".mp4"))))
    json.dump(s, open(os.path.join(a.out, "spec.json"), "w"), indent=1)
    open(os.path.join(a.out, "films.txt"), "w").write("\n".join(lines) + "\n")
    print("%d tapes, spec.json and films.txt in %s" % (len(lines), a.out))


if __name__ == "__main__":
    main()
