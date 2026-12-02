#!/usr/bin/env python3
"""Which words can be read in films of moments (with this Mac's own recogniser, words.swift), in the rectangle that the pairs show: so that a judge is as blind as can be.

    words.py SPEC.json [--only q01|q02] [--out OUT.json]     every pair of the spec: second by second what is read in the crop, and the ten seconds near the chosen start with the fewest names of the place
    words.py --film FILM.mp4 START SECS [--crop x,y,w,h]     one film (crop in shares)

Two pictures a second. A word counts when it is at least 14 pixels high and sure of 0.4; a name of the place is told by the list NAMES (signs and paint of the place, from the level and tools/art), a letter may be
another one. Films drawn with the HUD have its words too: they lie outside the crop, or are told by where they are (HUD).
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
BIN = os.path.join(ROOT, "work", "director2", "words", "words")
LEAST = 14                       # pixels of a picture that is 1080 high
SURE = 0.4
NAMES = set("""MORROW WEIR FOREBAY OUTFALL TAILRACE HAUL ROAD LANDING STAGE PENSTOCK INTAKE FISH PASS FISHPASS SPILLWAY LEVEE SUMP TUBE TURBINE HALL YARD DRAFT BASIN BATHING RIVER MILL POWER POWERHOUSE
LIGHTWATER SUBWAY CHANNEL TRENCH UNDERCROFT GATEHOUSE""".split())
GENERIC = {"NO", "SWIMMING", "SLOW", "STOP", "KEEP", "OUT", "THE", "AND", "HOME", "WATER", "LIGHT", "DANGER", "DEEP", "CLEAR", "STAND", "RUN", "ROAD", "HALL", "YARD", "STAGE", "CHANNEL", "BASIN"}
TITLES = {"TAILRACE", "MORROW"}      # the game's own name, and that of the works: who reads one of them knows at once which it is
HUD = [(0.0, 0.66, 0.36, 1.0), (0.84, 0.0, 1.0, 0.3), (0.0, 0.0, 0.12, 0.13)]      # (x0, y0, x1, y1) of the score, the clock and the song, for pictures drawn with the HUD


def parse(line):
    out = []
    for part in line.split(" | ")[1:]:
        q = part.split(" ", 6)
        if len(q) < 7:
            continue
        out.append({"x": float(q[0]), "y": float(q[1]), "w": float(q[2]), "hh": float(q[3]), "h": int(q[4]), "conf": float(q[5]), "text": q[6]})
    return out


def inside(q, c):
    cx, cy = q["x"] + q["w"] / 2, q["y"] + q["hh"] / 2
    return c[0] <= cx <= c[0] + c[2] and c[1] <= cy <= c[1] + c[3]


def in_hud(q):
    cx, cy = q["x"] + q["w"] / 2, q["y"] + q["hh"] / 2
    return any(a <= cx <= b and t <= cy <= u for a, t, b, u in HUD)


def near(a, b):
    """Words of the same length with at most one letter other (a recogniser's), for what is five letters or more."""
    return len(a) == len(b) and len(a) >= 5 and sum(x != y for x, y in zip(a, b)) <= 1


def is_name(text, names=NAMES):
    for t in "".join(ch if ch.isalpha() else " " for ch in text.upper()).split():
        if t in GENERIC:
            continue
        if t in names or any(near(t, n) for n in names):
            return True
    return False


def is_title(text):
    return any(t in TITLES or any(near(t, n) for n in TITLES) for t in "".join(ch if ch.isalpha() else " " for ch in text.upper()).split())


def best_window(bad, length, secs, want, near):
    """(start, seconds with a name in it): whole half seconds from 0 to length - secs within `near` of `want`, the one with the fewest, then the one nearest to what was chosen."""
    best = None
    s = 0.0
    while s + secs <= length + 1e-6:
        if abs(s - want) <= near + 1e-6:
            n = len([k for k in bad if s <= k < s + secs])
            q = (n, abs(s - want), s)
            if best is None or q < best:
                best = q
        s += 0.5
    return (best[2], best[0]) if best else (want, len([k for k in bad if want <= k < want + secs]))


def read(film, start, secs, fps=2.0, crop=None, hud=True):
    """{half second of the film: [words]}"""
    with tempfile.TemporaryDirectory() as t:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", "%.3f" % start, "-t", "%.3f" % secs, "-i", film, "-vf", "fps=%g" % fps, "-q:v", "2", os.path.join(t, "%04d.jpg")], check=True)
        fs = sorted(os.listdir(t))
        out = {}
        said = subprocess.run([BIN] + [os.path.join(t, f) for f in fs], capture_output=True, text=True).stdout.splitlines()
        for f, l in zip(fs, said):
            at = round(start + (int(f[:4]) - 1) / fps, 2)
            ws = [q for q in parse(l) if q["h"] >= LEAST and q["conf"] >= SURE and (crop is None or inside(q, crop)) and not (hud and in_hud(q))]
            out[at] = [{"text": q["text"], "h": q["h"], "name": is_name(q["text"])} for q in ws]
        return out


def crop_of(p, root, theirs_sizes):
    """The rectangle that the pair shows (shares of the picture), as pairs.py cuts it."""
    import pairs
    tf, ts, c = pairs.theirs(p["theirs"])
    w, h = pairs.size(tf)
    return (c[0] / w, c[1] / h, c[2] / w, c[3] / h)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("spec", nargs="?")
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--film", nargs=3)
    ap.add_argument("--crop", default="")
    ap.add_argument("--near", type=float, default=3.0)
    ap.add_argument("--nohud", action="store_true", help="the films were drawn without the HUD: nothing is left out where it stood")
    a = ap.parse_args()
    if a.film:
        crop = tuple(float(x) for x in a.crop.split(",")) if a.crop else None
        for k, ws in sorted(read(a.film[0], float(a.film[1]), float(a.film[2]), crop=crop).items()):
            print("%6.2f %s" % (k, "; ".join("%s%s (%d)" % ("*" if q["name"] else "", q["text"], q["h"]) for q in ws)))
        return
    sys.path.insert(0, os.path.join(ROOT, "tools", "critic"))
    spec = json.load(open(a.spec))
    out = []
    for p in spec["pairs"]:
        if a.only and p["id"] not in a.only.split("|"):
            continue
        film = p["ours"]["film"] if os.path.isabs(p["ours"]["film"]) else os.path.join(".", p["ours"]["film"])
        start, secs = float(p["ours"]["start"]), float(p.get("secs", 10.0))
        dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", film], capture_output=True, text=True).stdout)
        crop = crop_of(p, ROOT, None)
        seen = read(film, 0.0, dur, crop=crop, hud=not a.nohud)
        bad = sorted({k for k, ws in seen.items() if any(q["name"] for q in ws)})
        title = sorted({k for k, ws in seen.items() if any(is_title(q["text"]) for q in ws)})
        any_ = sorted({k for k, ws in seen.items() if ws})
        now = len([k for k in bad if start <= k < start + secs])
        b, n = best_window(bad, dur, secs, start, a.near)
        tb, tn = best_window(title, dur, secs, start, a.near)
        names = sorted({q["text"] for k in seen for q in seen[k] if q["name"] and start <= k < start + secs})
        others = sorted({q["text"] for k in seen for q in seen[k] if not q["name"] and start <= k < start + secs})
        print("%s start %.1f: %d of %d half seconds with a name of the place (%s); other words %s; titles %d; best near by for titles: start %.1f with %d, for names: start %.1f with %d" % (p["id"], start, now, int(secs * 2), ", ".join(names) or "none", ", ".join(others)[:140] or "none", len([k for k in title if start <= k < start + secs]), tb, tn, b, n))
        out.append({"pair": p["id"], "start": start, "secs": secs, "half_seconds_with_a_name": now, "names": names, "other_words": others, "titles": len([k for k in title if start <= k < start + secs]), "title_start": tb, "title_n": tn, "best_start": b, "best_n": n, "seen": {str(k): v for k, v in seen.items() if v}})
    if a.out:
        json.dump(out, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
