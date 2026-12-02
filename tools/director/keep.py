#!/usr/bin/env python3
"""Keeps what a round has found for the next one: for every route the best plans (by their own value) go into a folder of plans, and the book beside it.

    keep.py OUT [--most 2] [--plans tools/director/plans] [--book tools/director/book.bin] [--quiet]

OUT: a folder of runs (or with a folder "runs" in it). A plan is kept as <route>_s<seed>_<sha of its tape>.json, without the long lists; those that
are no longer among the best go. Values of different judges, simulations or levels ("judged_by") are not compared: those that OUT was
judged by come first (the plans of before went along in that search, so nothing of them is lost)."""
import argparse, hashlib, json, os, shutil

here = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("--most", type=int, default=2)
ap.add_argument("--plans", default=os.path.join(here, "plans"))
ap.add_argument("--book", default=os.path.join(here, "book.bin"))
ap.add_argument("--quiet", action="store_true")
a = ap.parse_args()
plans = a.plans
os.makedirs(plans, exist_ok=True)
runs = os.path.join(a.out, "runs") if os.path.isdir(os.path.join(a.out, "runs")) else a.out
best = {}
now = {}
for d in (plans, runs):
    for f in sorted(os.listdir(d)):
        if not f.endswith(".json") or f.startswith(("outcome", "moments")):
            continue
        j = json.load(open(os.path.join(d, f)))
        if not j.get("plan") or j.get("falls", 0) or j.get("stumbles", 0):
            continue
        name = j["route"]["name"]
        sha = hashlib.sha1(j["tape"].encode()).hexdigest()[:8]
        if d == runs:
            now[name] = j.get("judged_by", "")
        best.setdefault(name, {})[sha] = j
for name, q in sorted(best.items()):
    top = sorted(q.items(), key=lambda kv: (-(kv[1].get("judged_by", "") == now.get(name, kv[1].get("judged_by", ""))), -float(kv[1].get("value", 0))))
    for i, (sha, j) in enumerate(top):
        p = os.path.join(plans, "%s_s%s_%s.json" % (name, j.get("seed", 0), sha))
        if i < a.most:
            small = {k: j[k] for k in ("at", "seconds", "total", "lines", "tape", "plan", "route", "seed", "value", "falls", "goals_done", "judged_by") if k in j}
            json.dump(small, open(p, "w"))
        elif os.path.exists(p):
            os.remove(p)
        if not a.quiet or i == 0:
            print("%-10s %s value %7.1f  %7d points  goals %s  %s" % (name, sha, float(j.get("value", 0)), j["total"], j.get("goals_done", ""), "kept" if i < a.most else ""))
b = os.path.join(a.out, "book.bin")
if os.path.exists(b):
    shutil.copy(b, a.book)
    print("book: %d bytes" % os.path.getsize(b))
