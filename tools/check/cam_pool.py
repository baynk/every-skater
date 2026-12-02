#!/usr/bin/env python3
"""The tables of several cam_see.gd outputs (shards, other plays) in one: shares weighed by the pictures they are of, counts added.
    python3 tools/check/cam_pool.py OUT1.txt OUT2.txt ..."""
import re
import sys

# group -> the row that says of how many pictures it is, and its shares
GROUPS = {
    "APPROACH": ("  pictures", ["APPROACH seen %", "  behind him %", "  out of it %"]),
    "EDGE": ("  of pictures", ["EDGE seen %", "  behind him %", "  out of it %"]),
    "INDOORS": ("  of pictures", ["INDOORS large %"]),
    "WALL": ("  wall pictures", ["WALL > 90 deg/s %"]),
    "VERT": ("  vert pictures", ["VERT under 30 %", "  upright under 30 %", "  head and lip %", "  horizon at top %"]),
    "FALL": ("  lying pictures", ["  from the feet %"]),
}
ADDED = ["covered", "in front", "from the front", "from beside", "ahead", "near", "in his back", "lurch", "jolt", "steep", "drop", "BETWEEN > 10"]


def table(path):
    lines = open(path).read().split("\n")
    at = max(i for i, l in enumerate(lines) if re.match(r"^covered  ", l))
    cams = lines[at - 1].split()
    rows, group = {}, ""
    for l in lines[at:]:
        v = l.split()[-len(cams):]
        name = re.sub(r"(\s+-?[\d./]+){%d}$" % len(cams), "", l).rstrip()
        if not name or len(v) < len(cams):
            continue
        w = name.split()[0]
        if w.isupper() and not name.startswith(" "):
            group = w
        elif not name.startswith(" "):
            group = ""
        rows[(group, name)] = v
    return cams, rows


def pool(paths):
    tables = [table(p) for p in paths]
    cams = tables[0][0]
    out = {}
    for k in ADDED:
        g = k.split()[0] if k.split()[0].isupper() else ""
        out[k] = [sum(int(t[1].get((g, k), ["0"] * len(cams))[c]) for t in tables) for c in range(len(cams))]
    for g, (of, shares) in GROUPS.items():
        for s in shares:
            vals = []
            for c in range(len(cams)):
                n = k = 0.0
                for _, rows in tables:
                    if (g, s) in rows and (g, of) in rows:
                        m = float(rows[(g, of)][c])
                        n += m
                        k += m * float(rows[(g, s)][c])
                vals.append(round(k / n, 1) if n else 0.0)
            out[s if s.startswith(g) else g + " " + s.strip()] = vals
        if any((g, of) in t[1] for t in tables):
            out[g + " pictures"] = [int(sum(float(t[1][(g, of)][c]) for t in tables if (g, of) in t[1])) for c in range(len(cams))]
    return cams, out


if __name__ == "__main__":
    cams, rows = pool(sys.argv[1:])
    print("%-26s" % "" + "".join("%10s" % c for c in cams))
    for k, v in rows.items():
        print("%-26s" % k + "".join("%10s" % x for x in v))
