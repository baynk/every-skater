#!/usr/bin/env python3
"""What the pairs of round 4 show: the picks of a critic (PICKS.json: theirs, and what is written in their picture in per cent of it) as the spec of pairs.py.

    pairs_spec.py PICKS.json OUT.json [--told TOLD.json]

For every pair the whole frame with the written rectangles painted over on both sides, or the crop as before (pairs.py CROPS) with what reaches into it painted over: whichever shows more of the picture; the same for
both sides. A film of theirs that is smaller than 1280 wide makes the other side as small first (via). The title of a pair (KINDS) says neither side.
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MAIN = "."
sys.path.insert(0, os.path.join(ROOT, "tools", "critic"))
import pairs

W, H = 1280, 720
KINDS = {"p01": "big vert airs", "p02": "a pool", "p03": "a long grind down stairs", "p04": "a street line with flips", "p05": "a line with manuals", "p06": "a long grind and a drop",
         "p07": "speed through a place", "p08": "a wall, indoors", "p09": "grinds, one after another", "p10": "a fall",
         "r01": "vert airs, one after another", "r02": "a pool, and a fall", "r03": "a line of grinds", "r04": "a whole line", "r05": "one long combination", "r06": "a street line", "r07": "one big gap",
         "r08": "ledges, flips in and out", "r09": "street spots", "r10": "pushing at speed, and one trick"}


def boxes(writing, size, crop):
    """The rectangles that are painted over, in pixels of what is shown (the crop as 1280x720): writing in per cent of the whole picture."""
    out = []
    fx, fy = W / crop[2], H / crop[3]
    for x, y, w, h in writing:
        x0, y0 = max(0.0, (x / 100.0 * size[0] - crop[0]) * fx), max(0.0, (y / 100.0 * size[1] - crop[1]) * fy)
        x1, y1 = min(float(W), ((x + w) / 100.0 * size[0] - crop[0]) * fx), min(float(H), ((y + h) / 100.0 * size[1] - crop[1]) * fy)
        if x1 - x0 >= 2.0 and y1 - y0 >= 2.0:
            a, b = int(x0), int(y0)
            out.append([a, b, min(W, int(x1 + 0.999)) - a, min(H, int(y1 + 0.999)) - b])
    return out


def shown(hide, step=4):
    """What part of what is shown is not painted over."""
    n = k = 0
    for y in range(step // 2, H, step):
        for x in range(step // 2, W, step):
            n += 1
            k += not any(b[0] <= x < b[0] + b[2] and b[1] <= y < b[1] + b[3] for b in hide)
    return k / n


def frame(film, size, writing):
    """("whole" or "crop", the crop, what is painted over, {what: part of their whole picture that is seen})"""
    whole = pairs.whole(size)
    crop = next((c for k, c in pairs.CROPS.items() if k in os.path.basename(film)), whole)
    part = lambda c: c[2] * c[3] / float(size[0] * size[1])
    hw, hc = boxes(writing, size, whole), boxes(writing, size, crop)
    shares = {"whole": round(part(whole) * shown(hw), 4), "crop": round(part(crop) * shown(hc), 4)}
    # (the whole with its rectangles never shows less; where it shows no more to speak of, the crop shows the same larger)
    if shares["crop"] >= shares["whole"] - 0.005 and crop != whole:
        return "crop", list(crop), hc, shares
    return "whole", whole, hw, shares


def spec(picks, kinds, sizes):
    out, told = [], []
    for p in picks["pairs"]:
        film = p["theirs"]["film"]
        size = sizes[os.path.basename(film)]
        which, crop, hide, shares = frame(film, size, p.get("writing", []))
        q = {"id": p["id"], "what": p.get("title") or kinds[p["id"]], "theirs": {"film": film, "start": p["theirs"]["start"], "crop": crop}, "hide": hide}
        secs = float(p["theirs"].get("seconds", p.get("secs", 10.0)))
        if secs != 10.0:
            q["secs"] = secs
        if size[0] < W:
            q["via"] = list(size)
        out.append(q)
        told.append({"id": p["id"], "frame": which, "shows": shares, "painted_over": hide, "via": q.get("via")})
    return {"pairs": out}, told


def main():
    picks = json.load(open(sys.argv[1]))
    sizes = {}
    for p in picks["pairs"]:
        f = p["theirs"]["film"]
        sizes[os.path.basename(f)] = pairs.size(os.path.join(MAIN, f))
    s, told = spec(picks, KINDS, sizes)
    json.dump(s, open(sys.argv[2], "w"), indent=1)
    if "--told" in sys.argv:
        json.dump(told, open(sys.argv[sys.argv.index("--told") + 1], "w"), indent=1)
    for t in told:
        print("%s %-5s shows %.1f %% of their picture (the other way %.1f %%), %d rectangles painted over on both sides%s" % (t["id"], t["frame"], 100 * t["shows"][t["frame"]], 100 * t["shows"]["crop" if t["frame"] == "whole" else "whole"], len(t["painted_over"]), ", both through %dx%d" % tuple(t["via"]) if t["via"] else ""))


if __name__ == "__main__":
    main()
