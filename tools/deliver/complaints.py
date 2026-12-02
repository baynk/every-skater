#!/usr/bin/env python3
"""The five things that research/complaints.md says are to be the first to fix, with the number that decides each, where it is from, and whether it is met: rounds/04/complaints.md.

  .venv/bin/python -I tools/deliver/complaints.py [--prover DIR] [--out rounds/04/complaints.md] [--print]

Every number is read out of a file of evidence each time (tools/deliver/test_complaints.py). What is asked for is the proposal of research/complaints.md, not a bar of ours; a number that nobody
has measured is said to be missing. DIR: the prover's reports (rounds/03/prover/after_c when they are merged, else the branch's, in work/).
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAPS = "rounds/04/briefs/gaps_fresh_readers.json"
E = {
    "session": "rounds/03/prover/after_s/falls_and_session.txt",
    "glance": "rounds/03/prover/after_c/glance.txt",
}


def read(p):
    return (ROOT / p).read_text(encoding="utf-8")


def find(pattern, text, what):
    m = re.search(pattern, text, re.S)
    if not m:
        sys.exit("%s is not as it was: no %s" % (what, pattern))
    return m


def rows(prover):
    """[(complaint, what decides it, number, file, met)]"""
    glance, session = (prover / "after_c/glance.txt").read_text(encoding="utf-8"), (prover / "after_s/falls_and_session.txt").read_text(encoding="utf-8")
    gaps = json.loads(read(GAPS))
    texts = json.dumps(gaps)
    g = find(r"nothing stops, turns or holds down anybody who cannot see why\s+(.*)", glance, "glance.txt").group(1).split("\n")[0].strip()
    n = dict((k, int(v)) for k, v in re.findall(r"(turned at once|turned in passing|stopped|swallowed lip|lost the ground) (\d+)", g))
    s = find(r"down for ([\d.]+) s in the middle, 95 in 100 no longer than ([\d.]+) s, the longest ([\d.]+) s", session, "falls_and_session.txt")
    fell = find(r"up by himself (\d+), by POP (\d+)", session, "falls_and_session.txt")
    of = find(r"(\d+) falls with the body", session, "falls_and_session.txt").group(1)
    bots = find(r"linker (\d+) %, poor timing with flicking (\d+) %, pump (\d+) %, within 12 m (\d+) %, two obstacles (\d+) %, one obstacle (\d+) %, three (\d+) %", texts, GAPS)
    cam = json.loads(read("rounds/03/measured/camera.json"))["result"]
    lips = read("rounds/02/play/lips_of_the_level.txt")
    lip = find(r'"held": \[(\d+), (\d+)\], "popped": \[(\d+), (\d+)\], "drop": \[(\d+), (\d+)\]', lips, "lips_of_the_level.txt")
    bowl = find(r"three airs of 1.5 m: (\d+) of (\d+); out by W within three walls: (\d+) of (\d+)", read("rounds/02/play/step2_bowls.txt"), "step2_bowls.txt")
    where = prover.relative_to(ROOT).as_posix() if prover.is_relative_to(ROOT) else str(prover)
    return [
        ("1. Ramps that go where they point", "every lip, five speeds, nine angles: no landing more than 0.35 m from the arc",
         "that was never measured. Lips held at by LOCK %s of %s, popped %s of %s, dropped in %s of %s (simulation of 27 November); three airs of 1.5 m in a row with Space alone in %s of %s bowls and ramps, out by W within three walls in %s of %s (simulation of 27 November, evening); %d lips swallow him in the sweep (final)"
         % (lip.group(1), lip.group(2), lip.group(3), lip.group(4), lip.group(5), lip.group(6), bowl.group(1), bowl.group(2), bowl.group(3), bowl.group(4), n["swallowed lip"]),
         "rounds/02/play/lips_of_the_level.txt; rounds/02/play/step2_bowls.txt; %s/after_c/glance.txt" % where, "not shown"),
        ("2. Falls that are fair, named, heavy and quick", "light 0.9 s, heavy 1.8 s before he is up by himself; below 2.5 m/s never a fall; a cause in words",
         "up by himself %s times and by POP %s times of %s falls in whole runs: %s s in the middle, 95 in 100 within %s s, the longest %s s. Causes are named; a critic who played it calls the bodies wrong, and a light touch costs half of the line. How many falls came below 2.5 m/s was not measured on the frozen game" % (fell.group(1), fell.group(2), of, s.group(1), s.group(2), s.group(3)),
         "%s/after_s/falls_and_session.txt; rounds/03/critic/verdict.md" % where, "not met"),
        ("3. Nothing stops you without a visible reason, proven by sweep", "a sweep in which every stop has a visible cause",
         "%d stopped, %d turned in passing, %d turned at once, %d lost the ground, %d lip swallowed, in runs driven at 47,608 places" % (n["stopped"], n["turned in passing"], n["turned at once"], n["lost the ground"], n["swallowed lip"]),
         "%s/after_c/glance.txt" % where, "not met"),
        ("4. A score a bot could not loop", "no program earns 40 % of a good varied run of the same hands without skating",
         "linker %s %%, poor timing with flicking %s %%, pump %s %%, within 12 m %s %%, two obstacles %s %%, one %s %%, three %s %%; 2,518 runs, 1,113 bred, on the simulation before the last two changes. On the frozen game it was not run" % tuple(bots.groups()),
         GAPS, "not met"),
        ("5. A low camera that still shows the landing", "he and where he will land in the picture in 95 % of the pictures of an air; no turn over 120 degrees a second",
         "landing in the picture in %.1f %% of %d pictures of airs (a random program, 12 s from each of 18 starts); the turn %.0f degrees a second in the 99th of 100, %.0f at the most; %.2f m behind, %.2f m above the ground. A critic who played it says that he leaves the top of the picture at the height of an air" % (
             100 * cam["landing_in_frame"], cam["air_frames"], cam["yaw_p99"], cam["yaw_max"], cam["distance"], cam["height"]),
         "rounds/03/measured/camera.json; rounds/03/critic/verdict.md", "partly met"),
    ]


def text(rs):
    out = ["# The five complaints that were to be fixed first", "",
           "Written by `tools/deliver/complaints.py` from the files named; `research/complaints.md`, \"First to fix\". Of the app of round 3 (commit a43255d2) unless it says otherwise.", "",
           "| complaint | what was asked | the number | from | met |", "|---|---|---|---|---|"]
    out += ["| %s | %s | %s | %s | **%s** |" % r for r in rs]
    met = sum(r[4] == "met" for r in rs)
    out += ["", "%d of 5 met, %d partly met, %d not met, %d not shown." % (met, sum(r[4] == "partly met" for r in rs), sum(r[4] == "not met" for r in rs), sum(r[4] == "not shown" for r in rs))]
    return "\n".join(out) + "\n"


def prover_dir(given):
    for p in ([Path(given)] if given else []) + [ROOT / "rounds/03/prover", ROOT / "work/wt/prover/rounds/03/prover"]:
        if (p / "after_c/glance.txt").exists():
            return p
    sys.exit("no prover's reports (after_c/glance.txt)")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--prover", default="")
    ap.add_argument("--out", default="rounds/04/complaints.md")
    ap.add_argument("--print", action="store_true", dest="show")
    a = ap.parse_args()
    t = text(rows(prover_dir(a.prover)))
    if a.show:
        sys.stdout.write(t)
    else:
        (ROOT / a.out).write_text(t, encoding="utf-8")
        print(ROOT / a.out)
