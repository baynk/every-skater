#!/usr/bin/env python3
"""What a picture costs the graphics card at the places of places.json (tools/art/gd/gputime.gd), as tables.
  gputime.py run OUT.json GAME SIZE [--only a,b] [--draws 100] [--mode JSON]   measures (wants a turn: tools/heavy.py run --short -- ...; takes the card's turn itself); load and who else draws are written into it
  gputime.py show A.json [B.json ...]                            side by side: quarter-fastest milliseconds at each place, and the worst, the median and the mean"""
import json
import os
import signal
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))


def run(a):
    import gpu
    out, game, size = os.path.abspath(a[0]), os.path.abspath(a[1]), a[2]
    only = a[a.index("--only") + 1].split(",") if "--only" in a else []
    draws = a[a.index("--draws") + 1] if "--draws" in a else "100"
    mode = ["--mode=" + a[a.index("--mode") + 1]] if "--mode" in a else []
    v = json.load(open(os.path.join(ROOT, "tools", "art", "places.json")))
    if only:
        v = [q for q in v if any(o in q["name"] for o in only)]
    os.makedirs(os.path.dirname(out), exist_ok=True)
    pl = out[:-5] + "_places.json"
    json.dump(v, open(pl, "w"))
    turn = gpu.take("world: gpu times", float(os.environ.get("GPU_WAIT", "3600")))
    if turn is None:
        raise SystemExit("no turn on the card")
    try:
        before = os.getloadavg()[0]
        c = ["timeout", "600", "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync", "--resolution", size, "--path", game, "-s", os.path.join(ROOT, "tools", "art", "gd", "gputime.gd"),
             "--", "--nosave=1", "--warm=0", "--places=" + pl, "--tapes_at=" + os.path.join(ROOT, "rounds", "02", "rehearsal", "tapes"), "--times=" + out, "--draws=" + draws] + mode
        p = subprocess.Popen(c, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, cwd=ROOT)
        turn.owner(p.pid)
        signal.signal(signal.SIGTERM, lambda *_: (p.terminate(), sys.exit(143)))          # (what it has started ends with it, or it would keep its turn)
        for l in p.stdout:
            if "ERROR" in l or "SCRIPT" in l or l[:2] in ("r1", "r2", "r3", "r4", "r5", "r6", "r7") or "gave up" in l:
                print(l.rstrip(), flush=True)
        p.wait()
        rows = json.load(open(out))
        json.dump(dict(game=game, size=size, load=[round(before, 1), round(os.getloadavg()[0], 1)], others=[w for w in gpu.who() if "gpu times" not in w], rows=rows), open(out, "w"), indent=1)
    finally:
        turn.give()


def show(fs):
    d = [json.load(open(f)) for f in fs]
    names = [r["name"] for r in d[0]["rows"]]
    by = [{r["name"]: r for r in q["rows"]} for q in d]
    for f, q in zip(fs, d):
        r = q["rows"][0]
        print("%s: %s at %s (scale %s, mode %s, taa %s), load %s, others on the card: %d" % (os.path.basename(f), os.path.relpath(q["game"], ROOT), q["size"], r["scale"], r["mode"], r["taa"], q["load"], len(q["others"])))
    print("%-18s" % "" + "".join("%9s%9s%8s" % ("ms q1", "median", "cpu") for _ in d))
    for n in names:
        if all(n in b for b in by):
            print("%-18s" % n + "".join("%9.2f%9.2f%8.2f" % (b[n]["ms_q1"], b[n]["ms_median"], b[n]["cpu_median"]) for b in by))
    for what, fn in (("worst", max), ("mean", lambda x: sum(x) / len(x)), ("median", lambda x: sorted(x)[len(x) // 2])):
        print("%-18s" % what + "".join("%9.2f%9.2f%8.2f" % tuple(fn([r[k] for r in q["rows"]]) for k in ("ms_q1", "ms_median", "cpu_median")) for q in d))


if __name__ == "__main__":
    {"run": run, "show": show}[sys.argv[1]](sys.argv[2:])
