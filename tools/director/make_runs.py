#!/usr/bin/env python3
"""Looks for the best runs along routes for as long as there is time, in pieces of a few minutes, one heavy slot for each process; can be stopped
and started again at any time (what is there is not looked for again; a piece that was cut off is done again).

    make_runs.py OUT --snap SNAPr [--routes FILE] [--only "a|b"] [--hours 5] [--procs 2] [--seeds 2] [--ticks 6000000] [--chunk 4000000]
                 [--width 6] [--look 300000] [--book FILE] [--cache DIR] [--plans DIR] [--editor] [--short] [--judge old]

1  every route is searched once (OUT/<route>/s1), then once more with other dice (s2, ... --seeds), the runs of the other routes as "unlike";
2  then the best of each route is made better, a piece at a time (p001, p002, ...): the weakest seconds of it are looked for again, until --dry
   pieces running have gained less than --gain, or the time is over.
--short: in the gate's short lane, pieces of 140 s at most, one ticket at a time whatever --procs says (one.py): a search is put aside and gone on with (find_runs.gd --piece), which changes nothing in
what it finds; without it they are of 9 minutes at most.
--plans: plans of before (another simulation, another level): they go along in step 1 (find_runs.gd --elites).
SNAPr: a copy that the release template runs (tools/director/rel.sh make SNAP); --editor: SNAP itself, by this Mac's Godot.
OUT/table.txt: what there is, after every piece. OUT/best/<route>.json: the best of each, for whoever goes on with it.
"""
import argparse
import glob
import json
import os
import shutil
import subprocess
import sys
import threading
import time
from collections import namedtuple

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
Options = namedtuple("Options", "seeds gain dry", defaults=(2, 0.6, 4))


# ---- what there is, and what comes next -------------------------------------------------------------------------------

def read(path):
    try:
        d = json.load(open(path))
        return d if isinstance(d, dict) and "tape" in d else None
    except (OSError, ValueError):
        return None


def state(out, routes, judge=None):
    """{route: {parts: {part: value or None}, best: {part, value, path, total, goals}}}"""
    s = {}
    for r in routes:
        parts, best = {}, None
        for d in sorted(glob.glob(os.path.join(out, r, "*"))):
            part = os.path.basename(d)
            if not glob.glob(os.path.join(d, "outcome_*.json")):
                continue                          # cut off
            parts[part] = None
            for f in sorted(glob.glob(os.path.join(d, r + "_s*_*.json"))):
                j = read(f)
                if j is None or j.get("falls", 0) or j.get("stumbles", 0) or not j.get("plan") or judge is not None and j.get("judged_by") != judge:
                    continue
                v = float(j["value"])
                if parts[part] is None or v > parts[part]:
                    parts[part] = v
                if best is None or v > best["value"] + 1e-9:
                    best = {"part": part, "value": v, "path": f, "total": j["total"], "goals": j.get("goals_done")}
        s[r] = {"parts": parts, "best": best}
    return s


def polished(q):
    """The pieces that made the best better, in order, and what each of them gained."""
    parts = q["parts"]
    was = max([v for k, v in parts.items() if k[0] == "s" and v is not None] or [0.0])
    out = []
    for k in sorted(k for k in parts if k[0] == "p"):
        v = parts[k] if parts[k] is not None else was
        out.append((k, max(v - was, 0.0)))
        was = max(was, v)
    return out


def next_job(s, o, running):
    """(route, part) to do next, or None. `running`: what is being done."""
    for k in range(1, o.seeds + 1):
        for r in s:
            if "s%d" % k not in s[r]["parts"] and (r, "s%d" % k) not in running:
                return (r, "s%d" % k)
    list_ = []
    for i, r in enumerate(s):
        if any(x[0] == r for x in running) or s[r]["best"] is None:
            continue
        p = polished(s[r])
        if len(p) >= o.dry and all(g < o.gain for _, g in p[-o.dry:]):
            continue
        list_.append((len(p), i, r))
    if not list_:
        return None
    n, _, r = min(list_)
    return (r, "p%03d" % (n + 1))


# ---- doing it --------------------------------------------------------------------------------------------------------

def table(s, t0):
    L = ["%s, %.1f h of it" % (time.strftime("%d %H:%M:%S"), (time.time() - t0) / 3600.0)]
    L.append("%-12s %8s %9s %6s  %s" % ("route", "value", "points", "goals", "pieces"))
    for r, q in s.items():
        b = q["best"]
        p = polished(q)
        L.append("%-12s %8s %9s %6s  %s" % (r, "%.1f" % b["value"] if b else "-", b["total"] if b else "-", b["goals"] if b else "-",
                                            "%d searches, %d pieces: %s" % (len([k for k in q["parts"] if k[0] == "s"]), len(p), " ".join("+%.1f" % g for _, g in p[-12:]))))
    return "\n".join(L) + "\n"


def command(a, r, part, best_dir, plans):
    """What is started for a piece."""
    out = os.path.join(a.out, r, part)
    if a.editor:
        c = ["godot", "--headless", "--path", a.snap, "-s", "res://tests/director/find_runs.gd", "--"]
    else:
        c = [os.path.join(a.snap, "godot_rel"), "--headless", "--", "--prog", "find_runs"]
    n = int(part[1:])
    if os.environ.get("FIND_AIDS") == "on":
        c += ["--aids", "on"]
    if os.environ.get("FIND_HANDS") == "keys":
        c += ["--hands", "keys"]
    c += ["--routes", a.routes, "--out", out, "--only", r, "--cache", a.cache, "--width", str(a.width), "--look", str(a.look), "--keep", "1", "--say", "1", "--judge", a.judge,
          # (a piece that makes better may go over by one window, half a minute)
          "--piece", str(a.piece if part[0] == "s" else a.piece - 16)]
    if a.book:
        c += ["--book", a.book]
    if part[0] == "s":
        c += ["--seed", str(n), "--ticks", str(a.ticks), "--polish", "0", "--unlike", best_dir]
        if plans:
            c += ["--elites", plans]
    else:
        c += ["--seed", str(1000 + n), "--ticks", "0", "--polish", str(a.chunk), "--elites", os.path.join(a.out, r, "best")]
    return out, ["timeout", str(a.longest)] + c


def gate(a, what):
    """What a piece is started through. In the short lane one ticket of the director's at a time, waiting or working (one.py)."""
    g = [sys.executable, os.path.join(ROOT, "tools/heavy.py"), "run"] + (["--short"] if a.short else []) + ["--what", "director: " + what, "--wait", "20000", "--"]
    return ([sys.executable, os.path.join(ROOT, "tools/director/one.py"), os.path.join(ROOT, "work/director2/one.lock"), "--"] if a.short else []) + g


def keep_best(a, s):
    """The best of each route where the next piece looks for it (one file only: it is the plan that is gone on with)."""
    bd = os.path.join(a.out, "best")
    os.makedirs(bd, exist_ok=True)
    for r, q in s.items():
        if not q["best"]:
            continue
        own = os.path.join(a.out, r, "best")
        os.makedirs(own, exist_ok=True)
        for p in (os.path.join(own, r + ".json"), os.path.join(bd, r + "_s1_0.json")):
            tmp = p + ".tmp%d_%d" % (os.getpid(), threading.get_ident())
            shutil.copy(q["best"]["path"], tmp)
            os.replace(tmp, p)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--snap", required=True)
    ap.add_argument("--routes", default=os.path.join(ROOT, "tools/director/routes.json"))
    ap.add_argument("--only", default="")
    ap.add_argument("--hours", type=float, default=5.0)
    ap.add_argument("--procs", type=int, default=2)
    ap.add_argument("--seeds", type=int, default=2)
    ap.add_argument("--gain", type=float, default=0.6)
    ap.add_argument("--dry", type=int, default=4)
    ap.add_argument("--ticks", type=int, default=6000000)
    ap.add_argument("--chunk", type=int, default=0, help="ticks of a piece that makes better (0: as many as fit)")
    ap.add_argument("--width", type=int, default=6)
    ap.add_argument("--look", type=int, default=300000)
    ap.add_argument("--judge", default="new")
    ap.add_argument("--short", action="store_true")
    ap.add_argument("--book", default="")
    ap.add_argument("--cache", default=os.path.join(ROOT, "work/director/cache"))
    ap.add_argument("--plans", default="")
    ap.add_argument("--editor", action="store_true")
    a = ap.parse_args()
    a.piece, a.longest = (116, 147) if a.short else (520, 620)
    if a.short:
        a.procs = 1
    if a.chunk <= 0:
        a.chunk = 100000000
    for k in ("out", "snap", "routes", "cache"):
        setattr(a, k, os.path.abspath(getattr(a, k)))
    for k in ("book", "plans"):
        setattr(a, k, os.path.abspath(getattr(a, k)) if getattr(a, k) else "")
    os.makedirs(a.out, exist_ok=True)
    routes = [r["name"] for r in json.load(open(a.routes)) if not a.only or r["name"] in a.only.split("|")]
    o = Options(a.seeds, a.gain, a.dry)
    t0, lock, running, bad = time.time(), threading.Lock(), [], {}

    def look():
        s = state(a.out, routes)
        keep_best(a, s)
        open(os.path.join(a.out, "table.txt"), "w").write(table(s, t0))
        return s

    def work():
        while time.time() - t0 < a.hours * 3600.0 and not os.path.exists(os.path.join(a.out, "stop")):
            with lock:
                j = next_job(look(), o, running + [k for k, n in bad.items() if n >= 2])
                if j:
                    running.append(j)
            if j is None:
                if not running:
                    return
                time.sleep(5)
                continue
            r, part = j
            out, cmd = command(a, r, part, os.path.join(a.out, "best"), a.plans)
            os.makedirs(out, exist_ok=True)
            t1 = time.time()
            with open(os.path.join(out, "log.txt"), "a") as log:
                code = subprocess.run(gate(a, "%s %s" % (r, part)) + cmd, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
            with lock:
                running.remove(j)
                s = look()
                if part not in s[r]["parts"] and code != 3:
                    bad[j] = bad.get(j, 0) + 1
                b = s[r]["best"]
                with open(os.path.join(a.out, "log.txt"), "a") as f:
                    f.write("%s %-10s %s: %d after %.0f s; best %s\n" % (time.strftime("%d %H:%M:%S"), r, part, code, time.time() - t1, "%.1f, %d points (%s)" % (b["value"], b["total"], b["part"]) if b else "none"))

    ts = [threading.Thread(target=work) for _ in range(a.procs)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    print(open(os.path.join(a.out, "table.txt")).read())


if __name__ == "__main__":
    main()
