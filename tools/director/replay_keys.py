#!/usr/bin/env python3
"""A person's keys once more (keys.json of a fresh player or a critic: every key by its frame), in the same game without pictures: for the tapes the game keeps of it.

    python3 tools/heavy.py run --what "keys again" -- python3 tools/director/replay_keys.py KEYS.json OUT (--app PATH.app | --game DIR) [--port 7941] [--fps 60]

--first-log LOG.json (the game's log of then): OUT/exact has the tapes as far as they are what was played then (a fallen body does not lie as it lay every time).
OUT/run_01.json ... as the game writes them (--tapes), OUT/log.txt. Which of them are the tapes that were kept then says --like DIR: OUT/like.txt has for every tape in DIR the one of OUT that is
the same to the last byte, or none.
"""
import argparse
import base64
import glob
import json
import os
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))


def lines(events, frames, most=240):
    """What is sent: ("step", frames) and (key, down)."""
    out, at = [], 0

    def on(n):
        while n > 0:
            k = min(n, most)
            out.append(("step", k))
            n -= k
    for f, key, down in events:
        if f < at:
            raise ValueError("frame %d after %d" % (f, at))
        on(f - at)
        at = f
        out.append((key, down))
    on(frames - at)
    return out


def alike(have, want):
    """[(file of want, total, the file of have that is it or None)]"""
    tapes = {json.load(open(p))["tape"]: p for p in have}
    return [(os.path.basename(p), json.load(open(p))["total"], os.path.basename(tapes[json.load(open(p))["tape"]]) if json.load(open(p))["tape"] in tapes else None) for p in want]


def runs(events):
    """The log's events by runs (the clock of a run begins at nothing): [{"start": frame, "events"}]."""
    out = []
    for e in events:
        s = e["frame"] - e["t"] * 60.0
        if not out or abs(s - out[-1]["start"]) > 30.0:
            out.append({"start": s, "events": []})
        out[-1]["events"].append(e)
    return out


def exact(then, now, later=1, near=0.002):
    """For every run of then how far it is the same now: {"same_to": seconds of its last event that is (None: all of them), "events"}. A fall's body does not lie as it lay to the millimetre every time,
    and from there the rest is another run."""
    have = {}
    for e in now:
        have.setdefault((e["frame"], e["e"]), []).append(e["pos"])
    out = []
    for q in runs(then):
        to = 0.0
        for e in q["events"]:
            if not any(max(abs(a - b) for a, b in zip(e["pos"], p)) < near for p in have.get((e["frame"] + later, e["e"]), [])):
                break
            to = e["t"]
        else:
            to = None
        out.append({"start": q["start"], "events": len(q["events"]), "falls": sum(e["e"] == "bail" for e in q["events"]), "same_to": to})
    return out


def cut(d, secs):
    """A tape up to that second: what it pays is not known."""
    if secs is None:
        return d
    n = int(secs * 120)
    c = dict(d)
    c["tape"] = base64.b64encode(base64.b64decode(d["tape"])[:3 * n]).decode()
    c["downs"] = [x for x in d.get("downs", []) if x[0] <= n]
    c["total"] = -1
    c["cut_at"] = secs
    return c


def parts(out, first_log):
    """OUT/exact/run_NN.json: the tapes as far as they are what was played then; OUT/exact/README.txt."""
    q = exact(json.load(open(first_log))["events"], json.load(open(os.path.join(out, "log.json")))["events"])
    files = sorted(glob.glob(os.path.join(out, "run_*.json")))
    if len(q) != len(files):
        raise SystemExit("%d runs in the log and %d tapes" % (len(q), len(files)))
    os.makedirs(os.path.join(out, "exact"), exist_ok=True)
    L = []
    for x, p in zip(q, files):
        d = json.load(open(p))
        c = cut(d, x["same_to"])
        n = len(base64.b64decode(c["tape"])) // 3
        json.dump(c, open(os.path.join(out, "exact", os.path.basename(p)), "w"))
        L.append("%s  %6.1f s of %6.1f s; %d events, %d falls; %s" % (os.path.basename(p), n / 120.0, len(base64.b64decode(d["tape"])) // 3 / 120.0, x["events"], x["falls"], "to the end what was played then" if x["same_to"] is None else "as it was then up to here; after it a fallen body lies a few centimetres off"))
    open(os.path.join(out, "exact", "README.txt"), "w").write("\n".join(L) + "\n")
    print("\n".join(L))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("keys")
    ap.add_argument("out")
    ap.add_argument("--app", default="")
    ap.add_argument("--game", default="")
    ap.add_argument("--port", type=int, default=7941)
    ap.add_argument("--fps", type=int, default=60)
    ap.add_argument("--like", default="")
    ap.add_argument("--first-log", default="", help="the game's log of then (log.json): where this one parts from it is told")
    a = ap.parse_args()
    if bool(a.app) == bool(a.game):
        raise SystemExit("--app or --game")
    a.out = os.path.abspath(a.out)
    if glob.glob(os.path.join(a.out, "run_*.json")):
        raise SystemExit("%s has tapes already: old results stay" % a.out)
    os.makedirs(a.out, exist_ok=True)
    import play
    d = json.load(open(a.keys))
    if a.app:
        m = os.path.join(os.path.abspath(a.app), "Contents", "MacOS")
        cmd = [os.path.join(m, os.listdir(m)[0]), "--headless"]
    else:
        cmd = ["godot", "--headless", "--path", os.path.abspath(a.game)]
    cmd = ["timeout", "3000"] + cmd + ["--fixed-fps", str(a.fps), "--", "--drive=%d" % a.port, "--state", "--nosave=1", "--tapes=" + a.out, "--log=" + os.path.join(a.out, "log.json")]
    log = open(os.path.join(a.out, "log.txt"), "w")
    p = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    t0 = time.time()
    while True:
        try:
            g = play.Game(a.port, wait=2)
            break
        except OSError:
            if p.poll() is not None:
                raise SystemExit("replay_keys: the game left by itself with %s" % p.returncode)
            if time.time() - t0 > 300:
                raise
    for k, v in lines(d["events"], d["frames"]):
        g.cmd(cmd="step", n=v) if k == "step" else g.key(k, v)
    g.cmd(cmd="call", method="_write_log", args=[])
    try:
        g.cmd(cmd="quit")
    except SystemExit:
        pass
    code = p.wait(timeout=120)
    print("%s: %d frames, left with %s, %.0f s, %d tapes" % (a.keys, d["frames"], code, time.time() - t0, len(glob.glob(os.path.join(a.out, "run_*.json")))))
    if a.first_log:
        parts(a.out, a.first_log)
    if a.like:
        L = ["%s %8d  %s" % (n, t, q or "NONE THE SAME") for n, t, q in alike(sorted(glob.glob(os.path.join(a.out, "run_*.json"))), sorted(glob.glob(os.path.join(a.like, "run_*.json"))))]
        open(os.path.join(a.out, "like.txt"), "w").write("\n".join(L) + "\n")
        print("\n".join(L))


if __name__ == "__main__":
    main()
