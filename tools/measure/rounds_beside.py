#!/usr/bin/env python3
"""Two rounds' tables of every target beside each other, by Ryan's rule (DECISIONS.md, condition 6).

  rounds_beside.py OLD/compare_all.json NEW/compare_all.json [names of both, "6" "7"]
  rounds_beside.py --about camera.,picture_height.,derived.camera OLD/compare_all.json NEW/compare_all.json [names]

Counts, the rows whose verdict changed, the rows not met now (worst first), and the rows whose number changed by more than two in a hundred.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compare_all as C  # noqa: E402

WORDS = ("met", "not met", "not asked")
MUCH = 0.02


def count(rows):
    own = [r["ryan"] for r in rows if not r["derived"]]
    c = {w: own.count(w) for w in WORDS}
    c["asked"] = c["met"] + c["not met"]
    d = [r["ryan"] for r in rows if r["derived"]]
    c["by arithmetic"] = {w: d.count(w) for w in WORDS}
    return c


def mean(r):
    return r["ours"]["mean"] if r.get("ours") else None


def changes(a, b, much=MUCH):
    """(verdicts that changed, numbers that did with the same verdict, rows that are gone, rows that are new)"""
    A, B = {r["id"]: r for r in a}, {r["id"]: r for r in b}
    v, n = [], []
    for i, r in A.items():
        if i not in B:
            continue
        s = B[i]
        if r["ryan"] != s["ryan"]:
            v.append((i, r["ryan"], s["ryan"], mean(r), mean(s)))
        elif mean(r) is not None and mean(s) is not None and abs(mean(s) - mean(r)) > much * max(abs(mean(r)), 1e-9):
            n.append((i, s["ryan"], mean(r), mean(s)))
    return v, n, [i for i in A if i not in B], [i for i in B if i not in A]


def about(a, b, starts):
    """Every row whose name begins with one of `starts`: both verdicts and numbers, the games', people's, which way is better and why (the rule it stands under)."""
    A = {r["id"]: r for r in a}
    out = []
    for s in b:
        r = A.get(s["id"])
        if r is None or not s["id"].startswith(tuple(starts)):
            continue
        re = s.get("real")
        out.append({"id": s["id"], "changed": r["ryan"] != s["ryan"], "ryan": (r["ryan"], s["ryan"]), "ours": (mean(r), mean(s)), "games": {k: v["mean"] for k, v in (s.get("games") or {}).items()},
                    "real": (re["min"], re["max"], re["n"]) if re else None, "better": s.get("better"), "why": s.get("why", ""), "close_and_low": "close and low" in s.get("why", ""),
                    "games_mean": (r.get("games_mean"), s.get("games_mean")), "real_verdict": (r.get("real_verdict"), s.get("real_verdict"))})
    return out


WAY = {"less": "less is better", "more": "more is better", "real": "nearer to people is better", None: "neither way is better"}


def told(r):
    g = ", ".join("%s %s" % (k, f(v)) for k, v in r["games"].items()) or "-"
    p = "%s to %s, n=%d" % (f(r["real"][0]), f(r["real"][1]), r["real"][2]) if r["real"] else "not measured"
    return ["%s%s  %s -> %s   ours %s -> %s" % ("CHANGED " if r["changed"] else "", r["id"], r["ryan"][0], r["ryan"][1], f(r["ours"][0]), f(r["ours"][1])),
            "    games: %s (%s -> %s); people: %s (%s -> %s)" % (g, r["games_mean"][0], r["games_mean"][1], p, r["real_verdict"][0], r["real_verdict"][1]),
            "    %s; rule: %s%s" % (WAY.get(r["better"], r["better"]), r["why"], "   <- PROMPT's close and low" if r["close_and_low"] else "")]


def f(x):
    return "-" if x is None else "%.3g" % x


def main():
    starts = None
    if sys.argv[1:2] == ["--about"]:
        starts = sys.argv[2].split(",")
        del sys.argv[1:3]
    a, b = (json.load(open(p))["rows"] for p in sys.argv[1:3])
    na, nb = sys.argv[3:5] if len(sys.argv) >= 5 else ("old", "new")
    if starts:
        L = about(a, b, starts)
        print("round %s -> round %s: %d rows, %d with another verdict (%d of them under PROMPT's close and low)\n" % (na, nb, len(L), sum(r["changed"] for r in L), sum(r["changed"] and r["close_and_low"] for r in L)))
        for r in sorted(L, key=lambda r: not r["changed"]):
            print("\n".join(told(r)))
        return
    for k, rows in ((na, a), (nb, b)):
        c = count(rows)
        d = c["by arithmetic"]
        print("round %s: %d of %d met, %d not met (%d not asked; by arithmetic %d, %d, %d)" % (k, c["met"], c["asked"], c["not met"], c["not asked"], d["met"], d["not met"], d["not asked"]))
    v, n, gone, new = changes(a, b)
    print("\nverdict changed: %d" % len(v))
    for i, o, w, x, y in v:
        print("  %-52s %-9s -> %-9s %s -> %s" % (i, o, w, f(x), f(y)))
    print("\nnot met in round %s, worst first:" % nb)
    for r in C.not_met(b):
        print("  %.1f times  %-48s %s%s" % (C.how_far(r), r["id"], C.by_how_much(r) or C.num(r["ours"]["mean"]), " (by arithmetic)" if r["derived"] else ""))
    print("\nnumber changed by more than %d in a hundred, verdict the same: %d" % (round(100 * MUCH), len(n)))
    for i, w, x, y in n:
        print("  %-52s %-9s %s -> %s" % (i, w, f(x), f(y)))
    if gone or new:
        print("\ngone: %s; new: %s" % (", ".join(gone) or "none", ", ".join(new) or "none"))


if __name__ == "__main__":
    main()
