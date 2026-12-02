#!/usr/bin/env python3
"""What each part of the picture costs the graphics card at places of places.json (tools/art/gd/gpuparts.gd), as a table: milliseconds a part takes, the whole's beside it.
  gpuparts.py run OUT.json GAME SIZE [--only a,b] [--parts a,b] [--rounds 3] [--draws 10]      (wants a turn: tools/heavy.py run --short -- ...; takes the card's turn itself)
  gpuparts.py show OUT.json [OUT2.json ...]"""
import json
import os
import signal
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))


def arg(a, k, d=""):
    return a[a.index(k) + 1] if k in a else d


def run(a):
    import gpu
    out, game, size = os.path.abspath(a[0]), os.path.abspath(a[1]), a[2]
    only = [q for q in arg(a, "--only").split(",") if q]
    v = json.load(open(arg(a, "--list", os.path.join(ROOT, "tools", "art", "places.json"))))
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
        c = ["timeout", "600", "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync", "--resolution", size, "--path", game, "-s", os.path.join(ROOT, "tools", "art", "gd", "gpuparts.gd"),
             "--", "--nosave=1", "--warm=0", "--places=" + pl, "--tapes_at=" + os.path.join(ROOT, "rounds", "02", "rehearsal", "tapes"), "--times=" + out, "--rounds=" + arg(a, "--rounds", "3"), "--draws=" + arg(a, "--draws", "10")]
        if "--count" in a:
            c.append("--count")
        if "--parts" in a:
            c.append("--parts=" + arg(a, "--parts"))
        p = subprocess.Popen(c, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, cwd=ROOT)
        turn.owner(p.pid)
        signal.signal(signal.SIGTERM, lambda *_: (p.terminate(), sys.exit(143)))
        for l in p.stdout:
            if "SCRIPT" in l or " all " in l or "gave up" in l or "SHADER ERROR" in l:
                print(l.rstrip(), flush=True)
        p.wait()
        rows = json.load(open(out))
        json.dump(dict(game=game, size=size, load=[round(before, 1), round(os.getloadavg()[0], 1)], others=[w for w in gpu.who() if "gpu times" not in w], rows=rows), open(out, "w"), indent=1)
    finally:
        turn.give()


def show(fs):
    for f in fs:
        q = json.load(open(f))
        R = q["rows"]
        if isinstance(R[0]["all"], list):
            print("%s: triangles seen + cast (thousands), draws" % os.path.basename(f))
            print("%-12s" % "" + "".join("%22s" % r["name"].split("_", 1)[1][:12] for r in R))
            for k in [k for k in R[0] if k not in ("name", "ride")]:
                print("%-12s" % k + "".join("%8.0f +%6.0f %5d" % (r[k][0] / 1e3, r[k][1] / 1e3, r[k][2]) for r in R))
            continue
        print("%s: %s at %s, load %s, others on the card: %d" % (os.path.basename(f), os.path.relpath(q["game"], ROOT), q["size"], q["load"], len(q["others"])))
        print("%-14s" % "" + "".join("%10s" % r["name"].split("_", 1)[1][:9] for r in R) + "%10s" % "mean")
        for w in ("median", "p95", "p99", "most") if "ride" in R[0] else ():
            print("%-14s" % ("ride " + w) + "".join("%10.2f" % r["ride"][w] for r in R))
        for k in [k for k in R[0] if k not in ("name", "ride")]:
            v = [r.get(k, float("nan")) for r in R]
            print("%-14s" % k + "".join("%10.2f" % x for x in v) + "%10.2f" % (sum(v) / len(v)))


if __name__ == "__main__":
    {"run": run, "show": show}[sys.argv[1]](sys.argv[2:])
