#!/usr/bin/env python3
"""The ten moments of rounds/03/pairs/spec.json filmed again, from a frozen copy of the game, without the HUD (no words, no score, no bars): for judges that are as blind as can be.

    pairs_films.py OUT --game GAME [--spec rounds/03/pairs/spec.json] [--moments rounds/02/director/moments_m51.json] [--start q01=2.5 ...]
    then, through the gate (a turn of ten minutes; it goes on where it was left when it is called again; 3: some are still missing):
        python3 tools/heavy.py run --what "pairs" -- timeout 590 zsh OUT/films.sh 560

Writes OUT/tapes (the tapes up to a second after what is seen), OUT/spec.json (the old spec, theirs as it was, our films new; starts are the old ones unless moved with --start, by at most 3 s: words.py says
where names of the place are read), OUT/films.txt and OUT/films.sh. Films are 1920x1080 with the game's sound. Afterwards: words.py OUT/spec.json --nohud .
"""
import argparse
import base64
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import film_moments as m

MOVE = 3.0


def spec(old, moments, films, moved):
    """The old spec with our films where they will lie; `moved`: {pair id: start in the film}."""
    out = []
    for p, q in zip(old["pairs"], moments):
        s = float(p["ours"]["start"])
        n = float(moved.get(p["id"], s))
        if abs(n - s) > MOVE:
            sys.exit("%s is moved by %.1f s (at most %.1f)" % (p["id"], n - s, MOVE))
        c = {"id": p["id"], "what": p["what"], "ours": {"film": "%s/%s_%s.mp4" % (films, p["id"], os.path.basename(q["tape"])[:-5]), "start": round(n, 3)}, "theirs": p["theirs"]}
        for k in ("secs", "hide", "via"):
            if k in p:
                c[k] = p[k]
        out.append(c)
    return {"pairs": out}


def tape_seconds(p, q, start):
    """How long the tape has to be for the film that is seen from `start` (a film's second is the tape's and LEAD more) to the end of the window, and AFTER."""
    return round(start - m.LEAD + float(p.get("secs", 10.0)) + m.AFTER, 3)


def takes(secs):
    """Seconds a film of so many seconds takes at the most (drawn and encoded: 3 s for one, measured on Nov 30)."""
    return int(40 + secs * 3.4)


def films(rows, game):
    """The shell lines that draw them one after another: rows of (pair, tape, film, seconds of the tape)."""
    body = "\n".join('[ -s "%s" ] && ffprobe -v error "%s" >/dev/null 2>&1 || { [ $(( end - $(date +%%s) )) -gt %d ] && { timeout $(( end - $(date +%%s) )) bash tools/film/film_game.sh "%s" "%s" "%s" --hud=0 || rm -f "%s" } }' % (o, o, takes(n), t, o, game, o) for _, t, o, n in rows)
    check = "\n".join('[ -s "%s" ] || exit 3' % o for _, _, o, _ in rows)
    return "#!/bin/zsh\n# the films of the pairs that are still missing, one after another, for as long as this turn has time: films.sh SECONDS   (3: some are still missing)\ncd %s\nend=$(( $(date +%%s) + ${1:-560} ))\n%s\n%s\nexit 0\n" % (ROOT, body, check)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--game", required=True)
    ap.add_argument("--spec", default=os.path.join(ROOT, "rounds/03/pairs/spec.json"))
    ap.add_argument("--moments", default=os.path.join(ROOT, "rounds/02/director/moments_m51.json"))
    ap.add_argument("--films", default="", help="how the films are called in the spec (from the project's root): OUT/films")
    ap.add_argument("--start", action="append", default=[])
    a = ap.parse_args()
    old = json.load(open(a.spec))
    moments = json.load(open(a.moments))
    if len(old["pairs"]) != len(moments):
        sys.exit("%d pairs and %d moments" % (len(old["pairs"]), len(moments)))
    moved = {k: float(v) for k, v in (x.split("=") for x in a.start)}
    project = os.path.join(".")
    films_in_spec = a.films or os.path.relpath(os.path.abspath(os.path.join(a.out, "films")), project)
    s = spec(old, moments, films_in_spec, moved)
    os.makedirs(os.path.join(a.out, "tapes"), exist_ok=True)
    os.makedirs(os.path.join(a.out, "films"), exist_ok=True)
    rows, lines = [], []
    for p, q in zip(s["pairs"], moments):
        name = os.path.basename(p["ours"]["film"])[:-4]
        t = m.cut(json.load(open(q["tape"])), tape_seconds(p, q, p["ours"]["start"]))
        tape = os.path.abspath(os.path.join(a.out, "tapes", name + ".json"))
        json.dump(t, open(tape, "w"))
        film = os.path.abspath(os.path.join(a.out, "films", name + ".mp4"))
        rows.append((p["id"], tape, film, len(base64.b64decode(t["tape"])) / 360.0))
        lines.append("%s %s" % (tape, film))
    json.dump(s, open(os.path.join(a.out, "spec.json"), "w"), indent=1)
    open(os.path.join(a.out, "films.txt"), "w").write("\n".join(lines) + "\n")
    open(os.path.join(a.out, "films.sh"), "w").write(films(rows, os.path.abspath(a.game)))
    print("%d tapes, spec.json and films.sh in %s; draw: python3 tools/heavy.py run --what pairs -- timeout 590 zsh %s/films.sh 560" % (len(rows), a.out, a.out))


if __name__ == "__main__":
    main()
