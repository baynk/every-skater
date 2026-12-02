#!/usr/bin/env python3
"""Everything of the director, again, by one command that can be stopped and started again (what is there is not done again):

    tools/director/run_all.py OUT --snap SNAP [--hours 3.5] [--procs 2] [--only "pools|stairs"] [--app PATH.app] [--upto STAGE]

SNAP: a frozen copy of the game (tools/snap.sh NAME; the level and the simulation in it are what is skated). Every piece is started through
tools/heavy.py (one slot each, --procs of them at a time). The stages, in order, each by itself with --upto or --stage:
  rel        the copy that the release template runs (SNAPr)
  practise   every obstacle by itself, many times, hands that are off: OUT/practise/book_p<i>.bin, then OUT/book.bin (with tools/director/book.bin, what was known before)
  runs       tools/director/make_runs.py on routes_ten.json and the film's routes, for --hours: OUT/runs, OUT/runs/best
  check      the game plays the best of each at 60, 30 and 120 pictures a second: OUT/check.jsonl
  shake      every line and every step of them with hands that are off: OUT/shake.jsonl
  ten        ten_runs.py: pressed in the app (--app) or in SNAP, all in one sitting: OUT/ten
  tables     report.py, film_table.py, moments.py: OUT/report.txt, OUT/films.txt, OUT/moments.json
"""
import argparse
import glob
import json
import os
import subprocess
import sys
import threading
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
HERE = os.path.join(ROOT, "tools", "director")
STAGES = ["rel", "practise", "runs", "check", "shake", "ten", "tables"]
SHARDS = 10


def say(a, *w):
    l = time.strftime("%d %H:%M:%S ") + " ".join(str(x) for x in w)
    print(l, flush=True)
    with open(os.path.join(a.out, "log.txt"), "a") as f:
        f.write(l + "\n")


def jobs(a, todo, procs, short=False):
    """todo: [(name, command, log)]: so many at a time, each through the gate. What ended with something else than 0."""
    lock, bad, q = threading.Lock(), [], list(todo)

    def work():
        while True:
            with lock:
                if not q:
                    return
                n, cmd, log = q.pop(0)
            t = time.time()
            with open(log, "a") as f:
                c = subprocess.run([sys.executable, os.path.join(ROOT, "tools/heavy.py"), "run"] + (["--short"] if short else []) + ["--what", "director: " + n, "--wait", "30000", "--"] + cmd,
                                   stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
            with lock:
                say(a, n, "ended with", c, "after %.0f s" % (time.time() - t))
                if c:
                    bad.append(n)
    ts = [threading.Thread(target=work) for _ in range(procs)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    return bad


def rel(a):
    if not os.path.exists(a.rel + "/godot_rel"):
        subprocess.run([os.path.join(HERE, "rel.sh"), "make", a.snap], check=True)


def practise(a):
    d = os.path.join(a.out, "practise")
    os.makedirs(d, exist_ok=True)
    todo = []
    for k in range(SHARDS):
        if not os.path.exists("%s/p%d.txt" % (d, k)):
            c = ["timeout", "1800", a.rel + "/godot_rel", "--headless", "--", "--prog", "practise", "--out", "%s/book_p%d.bin" % (d, k), "--text", "%s/p%d.txt" % (d, k), "--cache", a.cache, "--shard", "%d/%d" % (k, SHARDS), "--ways", "6", "--draws", "14", "--seed", "1", "--ticks", "12000000"]
            if os.path.exists(a.known):
                c += ["--more", a.known]
            todo.append(("practice %d of %d" % (k + 1, SHARDS), c, "%s/p%d.log" % (d, k)))
    jobs(a, todo, a.procs)
    if not os.path.exists(a.book):
        jobs(a, [("books", ["timeout", "140", "godot", "--headless", "--path", a.snap, "-s", "res://tests/director/books.gd", "--", "--out", a.book, "--from", d], os.path.join(a.out, "books.log"))], 1, True)


def runs(a):
    for routes, only, hours in ((os.path.join(HERE, "routes_ten.json"), a.only, a.hours),):
        c = [sys.executable, os.path.join(HERE, "make_runs.py"), os.path.join(a.out, "runs"), "--snap", a.rel, "--routes", routes, "--hours", str(hours), "--procs", str(a.procs), "--cache", a.cache]
        if only:
            c += ["--only", only]
        if os.path.exists(a.book):
            c += ["--book", a.book]
        if os.path.isdir(a.plans):
            c += ["--plans", a.plans]
        subprocess.run(c)


def best(a):
    return sorted(glob.glob(os.path.join(a.out, "runs", "best", "*.json")))


def check(a):
    out = os.path.join(a.out, "check.jsonl")
    there = {(d["tape"], int(d["fps"])) for d in map(json.loads, open(out))} if os.path.exists(out) else set()
    todo = []
    for f in (60, 30, 120):
        for t in best(a):
            if (os.path.basename(t), f) not in there:
                todo.append(("%s at %d" % (os.path.basename(t), f), ["timeout", "145", "godot", "--headless", "--fixed-fps", str(f), "--path", a.snap, "-s", "res://tests/director/film_check.gd", "--", "--tapes", t, "--fps", str(f), "--out", out], os.path.join(a.out, "check.log")))
    jobs(a, todo, 1, True)


def shake(a):
    out = os.path.join(a.out, "shake.jsonl")
    there = {d["tape"] for d in map(json.loads, open(out))} if os.path.exists(out) else set()
    todo = [("shaken: " + os.path.basename(t), ["timeout", "1800", "godot", "--headless", "--path", a.snap, "-s", "res://tests/director/shake.gd", "--", "--tapes", t, "--out", out, "--n", "10", "--cache", a.cache], os.path.join(a.out, "shake.log")) for t in best(a) if os.path.basename(t) not in there]
    jobs(a, todo, a.procs)


def ten(a):
    out = os.path.join(a.out, "ten")
    if os.path.exists(os.path.join(out, "report.json")):
        return
    c = ["timeout", "5400", sys.executable, os.path.join(HERE, "ten_runs.py"), out] + best(a)[:10] + (["--app", a.app] if a.app else ["--game", a.snap]) + ["--check-game", a.snap, "--cache", a.cache]
    jobs(a, [("ten whole runs", c, os.path.join(a.out, "ten.log"))], 1)


def tables(a):
    b = best(a)
    open(os.path.join(a.out, "films.txt"), "w").write(subprocess.run([sys.executable, os.path.join(HERE, "film_table.py"), "--list"] + b, capture_output=True, text=True).stdout)
    r = os.path.join(a.out, "runs_best")
    if not os.path.exists(r):
        os.symlink(os.path.join(a.out, "runs", "best"), r)
    subprocess.run([sys.executable, os.path.join(HERE, "moments.py"), os.path.join(a.out, "runs", "best"), "--check", os.path.join(a.out, "check.jsonl"), "--level", os.path.join(a.snap, "level"), "--out", os.path.join(a.out, "moments.json")],
                   stdout=open(os.path.join(a.out, "moments.txt"), "w"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--snap", required=True)
    ap.add_argument("--hours", type=float, default=3.5)
    ap.add_argument("--procs", type=int, default=2)
    ap.add_argument("--only", default="")
    ap.add_argument("--app", default="")
    ap.add_argument("--upto", default=STAGES[-1], choices=STAGES)
    ap.add_argument("--stage", default="", choices=[""] + STAGES)
    ap.add_argument("--cache", default=os.path.join(ROOT, "work/director/cache"))
    ap.add_argument("--known", default=os.path.join(HERE, "book.bin"))
    ap.add_argument("--plans", default=os.path.join(HERE, "plans"))
    a = ap.parse_args()
    for k in ("out", "snap", "cache", "known", "plans"):
        setattr(a, k, os.path.abspath(getattr(a, k)))
    a.app = os.path.abspath(a.app) if a.app else ""
    a.rel = a.snap + "r"
    a.book = os.path.join(a.out, "book.bin")
    os.makedirs(a.out, exist_ok=True)
    os.makedirs(a.cache, exist_ok=True)
    for s in STAGES:
        if a.stage in ("", s):
            say(a, s)
            globals()[s](a)
        if s == a.upto:
            break
    say(a, "that was all")


if __name__ == "__main__":
    main()
