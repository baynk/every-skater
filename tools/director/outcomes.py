#!/usr/bin/env python3
"""What searches tried and what came of it, kind by kind; and what has changed from one simulation to another: outcomes.py --new A.json ... [--old B.json ...]
(outcome_*.json of find_runs.gd: how and obstacle -> tries, landed, why not)"""
import argparse
import json


def add(paths):
    out = {}
    for p in paths:
        for n, q in json.load(open(p))["outcome"].items():
            r = out.setdefault(n, {"tries": 0, "landed": 0, "why": {}})
            r["tries"] += q["tries"]
            r["landed"] += q["landed"]
            for w, k in q["why"].items():
                r["why"][w] = r["why"].get(w, 0) + k
    return out


def by_how(all_):
    out = {}
    for n, q in all_.items():
        r = out.setdefault(n.split(" ")[0], {"tries": 0, "landed": 0, "why": {}})
        r["tries"] += q["tries"]
        r["landed"] += q["landed"]
        for w, k in q["why"].items():
            r["why"][w] = r["why"].get(w, 0) + k
    return out


def share(q):
    return q["landed"] / q["tries"] if q["tries"] else 0.0


def changed(old, new, least=20, part=0.4):
    """What landed less than `part` as often as it did (both tried `least` times): [(name, old, new)], the worst first."""
    out = [(n, old[n], new[n]) for n in old if n in new and old[n]["tries"] >= least and new[n]["tries"] >= least and share(old[n]) > 0.15 and share(new[n]) < part * share(old[n])]
    return sorted(out, key=lambda q: share(q[2]) / share(q[1]) if share(q[1]) else 9)


def why(q, n=3):
    return ", ".join("%s %d %%" % (w, round(100 * k / q["tries"])) for w, k in sorted(q["why"].items(), key=lambda kv: -kv[1])[:n])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--new", nargs="+", required=True)
    ap.add_argument("--old", nargs="*", default=[])
    a = ap.parse_args()
    new, old = add(a.new), add(a.old)
    hn, ho = by_how(new), by_how(old)
    print("%-10s %22s %22s   why not (new)" % ("how", "new: tries, landed", "old: tries, landed"))
    for h in sorted(set(hn) | set(ho), key=lambda h: -hn.get(h, {"tries": 0})["tries"]):
        n, o_ = hn.get(h, {"tries": 0, "landed": 0, "why": {}}), ho.get(h, {"tries": 0, "landed": 0, "why": {}})
        print("%-10s %14d, %4.0f %% %14d, %4.0f %%   %s" % (h, n["tries"], 100 * share(n), o_["tries"], 100 * share(o_), why(n, 4)))
    for t, x, y in (("gone or going", old, new), ("come", new, old)):
        print("\n%s (landed less than 0.4 times as often, 20 tries in both):" % t)
        for n, o_, q in changed(x, y):
            print("  %-40s %3.0f %% of %d -> %3.0f %% of %d   %s" % (n, 100 * share(o_), o_["tries"], 100 * share(q), q["tries"], why(q)))
    if old:
        none = [(n, q) for n, q in new.items() if q["tries"] >= 25 and q["landed"] == 0]
        print("\nnever landed in the new one (25 tries and more):")
        for n, q in sorted(none, key=lambda kv: -kv[1]["tries"])[:40]:
            print("  %-40s %d tries%s   %s" % (n, q["tries"], "" if n not in old else " (before: %.0f %% of %d)" % (100 * share(old[n]), old[n]["tries"]), why(q)))
