"""How a start goes, by the clock (from gd/firsts.gd with --there, or any other run of it).   loading.py FILE.json [--over MS]
When each page came, when the place was there, how far the bar was, and every picture that took longer than MS (100): in it nothing answers."""
import json
import sys

a = sys.argv[1:]
over = float(a[a.index("--over") + 1]) if "--over" in a else 100.0
d = json.load(open(a[0]))
c = {n: i for i, n in enumerate(d["columns"])}
R = d["rows"]
at = lambda i: (R[i][0] - R[0][0]) / 1e6 + R[0][0] / 1e6
K = ("canvas", "mesh", "surface", "draw", "special")
mode = None
for i, r in enumerate(R):
    if r[c["mode"]] != mode:
        mode = r[c["mode"]]
        print("%7.2f s  %s" % (at(i), mode or "(nothing yet)"))
W = lambda r: r[c["warmed"]] if "warmed" in c else -1.0
w = [i for i, r in enumerate(R) if W(r) >= 1.0]
if w:
    print("%7.2f s  the place is there" % at(w[0]))
last = 0.0
for i, r in enumerate(R):
    if "progress" in c and r[c["progress"]] < last - 1e-6 and r[c["progress"]] > 0:
        print("the bar went back at %.2f s: %.3f to %.3f" % (at(i), last, r[c["progress"]]))
    last = r[c["progress"]] if "progress" in c else 0.0
n = {}
for i, r in enumerate(R):
    if i and r[c["ms"]] > over:
        m = R[i - 1][c["mode"]] or "start"
        n.setdefault(m, []).append(r[c["ms"]])
        print("  %6.2f s %6.0f ms on %-6s scripts %5.0f drawing %6.0f  %s  warmed %.3f bar %.2f" % (at(i), r[c["ms"]], m, r[c["scripts_ms"]], r[c["draw_ms"]], " ".join("%s+%d" % (k, r[c[k]] - R[i - 1][c[k]]) for k in K if r[c[k]] != R[i - 1][c[k]]), W(r), r[c["progress"]] if "progress" in c else 0.0))
for m, v in n.items():
    print("%s: %d pictures over %.0f ms, %.1f s in all, the longest %.0f" % (m, len(v), over, sum(v) / 1000.0, max(v)))
