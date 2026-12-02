#!/usr/bin/env python3
"""Two tables of game/tests/cases/t43_ledges.gd side by side, per grind and kind of edge.

    ledges_compare.py BEFORE.json AFTER.json [OUT.txt] [--only EDGE]

deep: the deepest of any part in the solid (mm); >5: share of the pictures deeper than 5 mm; seat: how far off what it should lie on is
(mm, from 0.10 s after the lock on); gap: nothing of the board nearer than that; jump: one picture that does not fit between its neighbours (mm).
"""
import json
import sys

args = [a for a in sys.argv[1:] if not a.startswith("--")]
A = json.load(open(args[0]))
B = json.load(open(args[1]))


def rows(d):
    return {(r["edge"], r["type"]): r for r in d["table"]}


a, b = rows(A), rows(B)
out = []
out.append("%-9s %-9s | %6s %6s | %6s %6s | %6s %6s | %6s %6s | %6s %6s | %s" % ("edge", "grind", "deep", "", ">5 %", "", "gap", "", "seat", "", "jump", "", "not locked, part now"))
out.append("%-9s %-9s | %6s %6s | %6s %6s | %6s %6s | %6s %6s | %6s %6s |" % ("", "", "before", "after", "before", "after", "before", "after", "before", "after", "before", "after"))
tot = {"cells": 0, "deep": [0, 0], "gap": [0, 0], "seat": [0, 0], "jump": [0, 0], "n": [0, 0], "n5": [0, 0], "n15": [0, 0], "max": [0, 0], "plays": [0, 0], "missed": [0, 0]}
for k in a:
    if k not in b:
        continue
    x, y = a[k], b[k]
    out.append("%-9s %-9s | %6.1f %6.1f | %6.1f %6.1f | %6.1f %6.1f | %6.1f %6.1f | %6.1f %6.1f | %d %d %s %s" % (
        k[0], k[1], x["deep"], y["deep"], 100.0 * x["n5"] / max(x["n"], 1), 100.0 * y["n5"] / max(y["n"], 1),
        x["gap"], y["gap"], x["seat"], y["seat"], x["jump"], y["jump"], x["missed"], y["missed"],
        y["part"] if y["deep"] > 5 else "", y["phase"] if y["deep"] > 5 else ""))
    tot["cells"] += 1
    for i, r in enumerate((x, y)):
        tot["deep"][i] += r["deep"] > A["deep_mm"]
        tot["gap"][i] += r["gap"] > A["gap_mm"]
        tot["seat"][i] += r["seat"] > A["gap_mm"]
        tot["jump"][i] += r["jump"] > A["jump_mm"]
        tot["n"][i] += r["n"]
        tot["n5"][i] += r["n5"]
        tot["n15"][i] += r["n15"]
        tot["max"][i] = max(tot["max"][i], r["deep"])
        tot["plays"][i] += r["plays"]
        tot["missed"][i] += r["missed"]
out.append("")
out.append("of %d (grind on a kind of edge):            before  after" % tot["cells"])
for key, what in (("deep", "with a part deeper than %g mm" % A["deep_mm"]), ("gap", "floating (nothing within %g mm)" % A["gap_mm"]), ("seat", "what it should lie on over %g mm off" % A["gap_mm"]), ("jump", "with a jump over %g mm" % A["jump_mm"])):
    out.append("  %-42s %6d %6d" % (what, tot[key][0], tot[key][1]))
out.append("  %-42s %6.1f %6.1f" % ("deepest of all, mm", tot["max"][0], tot["max"][1]))
out.append("  %-42s %5.1f%% %5.1f%%" % ("pictures deeper than 5 mm", 100.0 * tot["n5"][0] / max(tot["n"][0], 1), 100.0 * tot["n5"][1] / max(tot["n"][1], 1)))
out.append("  %-42s %5.1f%% %5.1f%%" % ("pictures deeper than 15 mm", 100.0 * tot["n15"][0] / max(tot["n"][0], 1), 100.0 * tot["n15"][1] / max(tot["n"][1], 1)))
out.append("  %-42s %6d %6d" % ("plays", tot["plays"][0], tot["plays"][1]))
out.append("  %-42s %6d %6d" % ("of them not locked as asked", tot["missed"][0], tot["missed"][1]))
text = "\n".join(out) + "\n"
print(text)
if len(args) > 2:
    open(args[2], "w").write(text)
