#!/usr/bin/env python3
"""The same fixed set of lines played twice (jitter_set.gd), beside each other: the lines that are in both.
  tools/prove/beside.py FOLDER_WITHOUT FOLDER_WITH [--names "the hands alone" "through the game's help"] [--out FILE.txt]
  tools/prove/beside.py FOLDER FOLDER --same      are the numbers the same in every line? (what took time and what only one of them has is not asked)"""
import argparse, collections, glob, json, os, re, sys

HANDS = (("by place", "sight"), ("by the clock", "steered"))
NOT_ASKED = {"windows", "help", "took", "bars", "practised", "of"}


def read(folder):
    """{key: row} of the newest version of the programs."""
    by = collections.defaultdict(list)
    for f in glob.glob(os.path.join(folder, "jitter_*_v*_*of*.jsonl")):
        if os.path.getsize(f):
            by[re.search(r"_v([0-9a-f]+)_\d+of\d+\.jsonl$", f).group(1)].append(f)
    if not by:
        return {}
    v = max(by, key=lambda k: max(os.path.getmtime(f) for f in by[k]))
    rows = {}
    for f in by[v]:
        for l in open(f):
            try:
                r = json.loads(l)
            except ValueError:
                continue
            rows[r["key"]] = r
    return rows


def compare(a, b):
    keys = [k for k in sorted(a, key=lambda k: a[k]["i"]) if k in b]
    r = {"lines": len(keys), "unmoved": [sum(1 for k in keys if x[k].get("still", {}).get("sight") and x[k]["still"].get("steered")) for x in (a, b)],
         "gave": {"lines": sum(1 for k in keys if b[k].get("help", {}).get("gave")), "ticks": sum(int(b[k].get("help", {}).get("gave", 0)) for k in keys)}, "each": []}
    for name, h in HANDS:
        q = {"plays": [0, 0], "n": 0, "mostly": [0, 0], "gained": [], "lost": [], "better": 0, "worse": 0, "same": 0}
        for k in keys:
            got = [x[k].get("line_" + h) for x in (a, b)]
            if not all(got):
                # (a line that is dropped has no plays: it lands in none)
                q["same"] += 1
                continue
            q["n"] += got[0][1]
            most = [2 * g[0] > g[1] for g in got]
            for i in (0, 1):
                q["plays"][i] += got[i][0]
                q["mostly"][i] += most[i]
            if most[1] and not most[0]:
                q["gained"].append(k)
            if most[0] and not most[1]:
                q["lost"].append(k)
            q["better" if got[1][0] > got[0][0] else ("worse" if got[1][0] < got[0][0] else "same")] += 1
        r[name] = q
    for k in keys:
        r["each"].append([k, a[k]["i"]] + [x[k].get("line_" + h, ["-"])[0] for _, h in HANDS for x in (a, b)] + [b[k].get("help", {}).get("gave", 0)])
    return r


def differences(a, b):
    """[what differs] of the lines in both; what is in one only is not asked."""
    keys = [k for k in sorted(a, key=lambda k: a[k]["i"]) if k in b]
    if not keys:
        return ["no line in both"]
    out = []
    for k in keys:
        what = [x for x in sorted((set(a[k]) | set(b[k])) - NOT_ASKED) if a[k].get(x) != b[k].get(x)]
        if what:
            out.append("%s: %s" % (k, ", ".join(what)))
    return out


def of(a, b):
    return "%d of %d (%.0f%%)" % (a, b, 100.0 * a / b) if b else "none"


def text(r, names=("the hands alone", "through the game's help")):
    t = ["%d lines, each the same plays (the same presses off by the same) %s and %s" % (r["lines"], names[0], names[1]),
         "not moved at all, the line lands: %d and %d" % tuple(r["unmoved"]),
         "the help gave something else than the hands in %d lines, %d ticks of all their plays" % (r["gave"]["lines"], r["gave"]["ticks"])]
    for name, _ in HANDS:
        q = r[name]
        t.append("%s: plays that land %s, %s; lines that land in more than half of theirs %s, %s; better in %d lines, worse in %d, the same in %d; gained %d, lost %d" % (
            name, of(q["plays"][0], q["n"]), of(q["plays"][1], q["n"]), of(q["mostly"][0], r["lines"]), of(q["mostly"][1], r["lines"]), q["better"], q["worse"], q["same"], len(q["gained"]), len(q["lost"])))
    t.append("line by line: key, number, by place (without, with), by the clock (without, with), ticks given")
    t += ["  " + "  ".join(str(x) for x in e) for e in r["each"]]
    return t


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("without")
    ap.add_argument("with_")
    ap.add_argument("--names", nargs=2, default=["the hands alone", "through the game's help"])
    ap.add_argument("--same", action="store_true")
    ap.add_argument("--out")
    a = ap.parse_args(argv)
    x, y = read(a.without), read(a.with_)
    if a.same:
        d = differences(x, y)
        print("%d lines in both: %s" % (len([k for k in x if k in y]), "the same numbers in every one" if not d else "\n".join(["not the same:"] + d)))
        return 1 if d else 0
    t = text(compare(x, y), a.names)
    print("\n".join(t))
    if a.out:
        if os.path.exists(a.out):
            print("%s is there already" % a.out)
            return 1
        open(a.out, "w").write("\n".join(t) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
