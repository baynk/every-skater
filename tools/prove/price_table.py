#!/usr/bin/env python3
"""price_table.py BY.jsonl...: what price_try.gd counted, a row a kind of player, a column a rule: the middle of its runs, points a second, and that as a
share of the varied skater's middle under the same rule; below, what a beginner (varied@0.55) gets: first minute, best line, lines of five tricks and three places."""
import collections, json, statistics as st, sys
rows = {}
for p in sys.argv[1:]:
    for l in open(p):
        r = json.loads(l)
        rows[r["key"]] = r
by = collections.defaultdict(list)
for r in rows.values():
    by[r["bot"]].append(r)
rules = list(next(iter(rows.values()))["by"])
pps = lambda r, k: r["by"][k][0] / max(1.0, r["secs"])
print("%d runs: %s" % (len(rows), ", ".join("%s %d" % (b, len(v)) for b, v in sorted(by.items()))))
print("\n%-18s %8s %8s | low skill: middle of its runs as %% of varied's middle (best place in brackets)" % ("rule", "varied", "vs now"))
low = ["poor timing, flicking", "linker", "seeker", "poor timing", "POP and LOCK held, flicking", "POP and LOCK held, at things, flicking", "POP held, at things", "stumble to bank", "tiny pops", "mash pop and flip", "flips and turns, slowly"]
skilled = ["within 12 m", "three obstacles, everything", "two obstacles, everything", "one obstacle, everything"]
beg = [b for b in by if b.startswith("varied@")]
v0 = st.median(pps(r, "as it is") for r in by["varied"])
for k in rules:
    v = st.median(pps(r, k) for r in by["varied"])
    cells = []
    for b in low + skilled:
        if b in by:
            m = st.median(pps(r, k) for r in by[b])
            place = collections.defaultdict(list)
            for r in by[b]:
                place[r["at"]].append(pps(r, k))
            top = max(st.median_low(x) for x in place.values())
            cells.append("%s %.0f(%.0f)" % ("".join(w[0] for w in b.replace(",", "").split())[:6], 100 * m / v, 100 * top / v))
    print("%-18s %8.0f %7.0f%% | %s" % (k, v, 100 * v / v0, "  ".join(cells)))
for b in beg:
    print("\n%s (%d runs): middle of: points, first minute, best line, share of runs with a line of five tricks and three places" % (b, len(by[b])))
    for k in rules:
        print("%-18s %7.0f %7.0f %7.0f %5.0f%%" % (k, st.median(r["by"][k][0] for r in by[b]), st.median(r["by"][k][4] for r in by[b]), st.median(r["by"][k][1] for r in by[b]), 100 * st.mean(int(r["by"][k][3] > 0) for r in by[b])))
