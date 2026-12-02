#!/usr/bin/env python3
"""The tables of several shards of cam_pilot.gd (--json) in one:
    python3 tools/check/pilot_pool.py A_0.json A_1.json ..."""
import json
import sys


def pool(files):
    out = {}
    for f in files:
        for nm, r in json.load(open(f)).items():
            o = out.setdefault(nm, {})
            for k, v in r.items():
                o[k] = o.get(k, [] if isinstance(v, list) else 0.0) + v
    return out


def q(a, p):
    b = sorted(a)
    return b[min(max(int(p * (len(b) - 1)), 0), len(b) - 1)] if b else float("nan")


def table(r):
    g = lambda k: r.get(k, 0.0)
    sh = lambda a, b: 100.0 * g(a) / max(g(b), 1.0)
    off, rate = r.get("off", []), r.get("rate", [])
    t = [("trials", "%d" % g("trials")), ("there in 1.5 of the true time %", "%.0f" % sh("there", "trials"))]
    t += [("  %s %%" % k, "%.0f" % sh("there " + k, "trials " + k)) for k in ("ahead", "aside", "behind")]
    t += [("  on open ground %", "%.0f" % sh("there open", "trials open")), ("  (so many)", "%d" % g("trials open"))]
    t += [("there in 2 of it %", "%.0f" % sh("ever", "trials")), ("slower p50", "%.2f" % q(r.get("slower", []), 0.5)), ("fell", "%d" % g("fell")),
          ("steers the wrong way %", "%.1f" % sh("wrong", "wrong of")), ("  s a trial", "%.2f" % (g("wrong") / 60.0 / max(g("trials"), 1))),
          ("presses", "%d" % g("presses")), ("picture against the press %", "%.1f" % sh("against presses", "presses")), ("  s a minute of riding", "%.2f" % (60.0 * g("against") / max(g("ride"), 1))),
          ("  of its own accord %", "%.1f" % sh("own presses", "presses")), ("  of its own, s a minute", "%.2f" % (60.0 * g("own") / max(g("ride"), 1))),
          ("steers, picture > 60 deg off %", "%.1f" % sh("elsewhere", "steers")), ("he is out of it, s a minute", "%.2f" % (60.0 * g("outside") / max(g("s"), 1)) if "outside" in r else "-"), ("off his way p50", "%.0f" % q(off, 0.5)), ("off his way p95", "%.0f" % q(off, 0.95)),
          ("  over 35 deg %", "%.1f" % (100.0 * sum(x > 35 for x in off) / max(len(off), 1))),
          ("pan p50", "%.0f" % q(rate, 0.5)), ("pan p95", "%.0f" % q(rate, 0.95)), ("pan p99", "%.0f" % q(rate, 0.99))]
    return t


if __name__ == "__main__":
    p = pool(sys.argv[1:])
    print("%-34s" % "" + "".join("%10s" % n for n in p))
    ts = [table(r) for r in p.values()]
    for i, (k, _) in enumerate(ts[0]):
        print("%-34s" % k + "".join("%10s" % t[i][1] for t in ts))
