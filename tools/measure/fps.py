#!/usr/bin/env python3
"""Frame times of one whole run, at the speed and size it is played: the tape is played back by the game itself, every picture is timed.

    fps.py TAPE.json OUT.json (--app PATH.app | --game DIR) [--wait MINUTES] [--windowed WxH] [--limit 4.0]

Waits until the one-minute load is under the limit (AGENTS.md: 4), writes `uptime` before and after beside the result, and refuses to
call it evidence if the load was over it before the start or if one picture was drawn while the window could not be seen.
"""
import argparse, json, os, subprocess, sys, time, datetime

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build"))
import app_env
import names

ap = argparse.ArgumentParser()
ap.add_argument("tape"); ap.add_argument("out")
ap.add_argument("--app"); ap.add_argument("--game")
ap.add_argument("--wait", type=float, default=0.0)
ap.add_argument("--windowed", default="")
ap.add_argument("--limit", type=float, default=4.0)
ap.add_argument("--extra", nargs="*", default=[])
a = ap.parse_args()
out = os.path.abspath(a.out)
os.makedirs(os.path.dirname(out), exist_ok=True)


def load():
    return os.getloadavg()[0]


def up():
    return subprocess.run(["uptime"], capture_output=True, text=True).stdout.strip()


def top():
    r = subprocess.run("ps -axo %cpu,comm -r | head -7", shell=True, capture_output=True, text=True).stdout
    return [l.strip()[-90:] for l in r.splitlines()[1:]]


end = time.time() + a.wait * 60
while load() >= a.limit and time.time() < end:
    time.sleep(10)
before = {"uptime": up(), "load": load(), "top": top(), "date": datetime.datetime.now().isoformat(timespec="seconds")}
if before["load"] >= a.limit:
    print("load %.2f: not measured" % before["load"])
    sys.exit(3)
raw = out + ".raw.json"
if os.path.exists(raw):
    os.remove(raw)
if a.app:
    cmd = [names.program(os.path.abspath(a.app))]
else:
    cmd = ["godot", "--path", os.path.abspath(a.game)]
if a.windowed:
    cmd += ["--windowed", "--resolution", a.windowed]
elif a.game:
    cmd += ["--fullscreen"]
cmd += ["--", "--tape=" + os.path.abspath(a.tape), "--tape_tail=1.5", "--nosave=1", "--fpslog=" + raw] + (["--windowed=1"] if a.windowed else []) + a.extra
print(" ".join(cmd), flush=True)
loads = []
p = subprocess.Popen(cmd, env=app_env.env_of(a.app) if a.app else None, stdout=open(out + ".log", "w"), stderr=subprocess.STDOUT)
t0 = time.time()
while p.poll() is None and time.time() - t0 < 360:
    time.sleep(5)
    loads.append(round(load(), 2))
if p.poll() is None:
    p.terminate()
    print("it did not end")
after = {"uptime": up(), "load": load(), "top": top()}
d = json.load(open(raw))
ms = d["frame_ms"]
marks = d.get("marks", [])
start = next((m[1] for m in marks if m[0] == "run"), 0)
stop = next((m[1] for m in marks if m[0] == "result"), len(ms))
run = ms[start:stop]


def stats(x):
    s = sorted(x)
    n = len(s)
    q = lambda f: round(s[min(n - 1, int(f * n))], 2)
    return {"pictures": n, "seconds": round(sum(x) / 1000.0, 2), "fps": round(1000.0 * n / sum(x), 2), "median_ms": q(0.5), "p95_ms": q(0.95), "p99_ms": q(0.99), "p999_ms": q(0.999), "worst_ms": round(s[-1], 2),
            "over_18_ms": sum(v > 18.0 for v in x), "over_20_ms": sum(v > 20.0 for v in x), "over_25_ms": sum(v > 25.0 for v in x), "over_34_ms": sum(v > 34.0 for v in x)}


r = {"command": cmd, "before": before, "after": after, "loads": loads, "unseen": d["unseen"], "screen": d.get("screen"), "window": d.get("window"), "mode": d.get("window_mode"), "refresh": d.get("refresh"), "scale": d.get("scale"), "scaling": d.get("scaling"),
     "marks": marks, "run": stats(run), "run_after_first_second": stats(run[60:]) if len(run) > 120 else None,
     "late": [[i, round(sum(run[:i]) / 1000.0, 2), round(v, 1)] for i, v in enumerate(run) if v > 18.0][:60],
     "evidence": d["unseen"] == 0 and before["load"] < a.limit}
json.dump(r, open(out, "w"), indent=1)
print(json.dumps({k: r[k] for k in ["before", "loads", "unseen", "screen", "window", "mode", "refresh", "scale", "scaling", "run", "run_after_first_second", "evidence"]}, indent=1))
print("late pictures (number, second, ms):", r["late"][:20])
