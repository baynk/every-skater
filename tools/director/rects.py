#!/usr/bin/env python3
"""What is written in a stretch of a film, and what of it rectangles leave to be read: for the "writing" of a pair's picks.

    rects.py read FILM START SECS OUT.json [--fps 6]          everything this Mac's recogniser reads (from 6 pixels of 1080, sure of 0.15), with where (per cent of the picture) and when
    rects.py left OUT.json x,y,w,h x,y,w,h ...                what stands outside these rectangles (per cent): words that are sure of 0.4 and at least 12 pixels high, or sure of 0.3 in the lower part
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import words

SMALL, UNSURE = 6, 0.15


def read(film, start, secs, fps=6.0):
    """[{t (s from start), x, y, w, h (per cent), px (its height in pixels of 1080), conf, text}]"""
    got, orig, keep = [], words.parse, (words.LEAST, words.SURE)

    def parse(line):
        r = orig(line)
        got.extend((os.path.basename(line.split(" | ")[0]), q) for q in r)
        return r
    words.parse, words.LEAST, words.SURE = parse, SMALL, UNSURE
    try:
        words.read(film, start, secs, fps=fps, hud=False)
    finally:
        words.parse, (words.LEAST, words.SURE) = orig, keep
    return [{"t": round((int(f[:4]) - 1) / fps, 2), "x": round(100 * q["x"], 1), "y": round(100 * q["y"], 1), "w": round(100 * q["w"], 1), "h": round(100 * q["hh"], 1), "px": q["h"], "conf": q["conf"], "text": q["text"]} for f, q in got if q["h"] >= SMALL and q["conf"] >= UNSURE]


def covered(q, rects, slack=0.3):
    """Is it wholly inside one of the rectangles (or of two that lie beside each other)?"""
    def one(x, y):
        return any(a - slack <= x <= a + w + slack and b - slack <= y <= b + h + slack for a, b, w, h in rects)
    return all(one(q["x"] + q["w"] * i / 4.0, q["y"] + q["h"] * j) for i in range(5) for j in (0, 1))


def left(rows, rects):
    """What can still be read."""
    return [q for q in rows if len([c for c in q["text"] if c.isalnum()]) >= 2 and (q["conf"] >= 0.4 and q["px"] >= 12 or q["conf"] >= 0.3 and q["y"] > 72) and not covered(q, rects)]


def boxes_of(rows, rects):
    """{rectangle: what it covers, as the smallest box of it} (to see whether one is too large or too small)"""
    out = []
    for r in rects:
        c = [q for q in rows if covered(q, [r])]
        out.append([r, len(c), [min(q["x"] for q in c), min(q["y"] for q in c), max(q["x"] + q["w"] for q in c), max(q["y"] + q["h"] for q in c)] if c else None])
    return out


def main():
    a = sys.argv[1:]
    if a[0] == "read":
        fps = float(a[a.index("--fps") + 1]) if "--fps" in a else 6.0
        rows = read(a[1], float(a[2]), float(a[3]), fps)
        json.dump(rows, open(a[4], "w"))
        print(len(rows), "words in", a[4])
        return
    rows = json.load(open(a[1]))
    rects = [[float(v) for v in r.split(",")] for r in a[2:]]
    for q in left(rows, rects):
        print("%5.2f  %5.1f %5.1f %5.1f %5.1f  %2d px %.2f  %s" % (q["t"], q["x"], q["y"], q["w"], q["h"], q["px"], q["conf"], q["text"]))
    for r, n, b in boxes_of(rows, rects):
        print("rectangle", r, "covers", n, b)


if __name__ == "__main__":
    main()
