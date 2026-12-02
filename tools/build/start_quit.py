"""Start the built app N times, press through title and controls into a run by its own key-event replay, jump and flip a
little at full speed, and let it quit. Every start must end with exit code 0, leave no error in its log and make no crash report.

    .venv/bin/python -I tools/build/start_quit.py APP N OUT.json
"""
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import app_env
import names

app, n, out = os.path.abspath(sys.argv[1]), int(sys.argv[2]), os.path.abspath(sys.argv[3])
exe = names.program(app)
work = os.path.dirname(out)
os.makedirs(work, exist_ok=True)
keys = []


def tap(at, k, hold=6):
    keys.append([at, k, True])
    keys.append([at + hold, k, False])


rows = []
for i in range(n):
    keys.clear()
    ways = i % 3
    if ways < 2:                    # into a run, a pop and a flip, and out
        tap(500, "enter")
        tap(560, "enter")
        for k in range(6):
            keys.append([640 + k * 90, "space", True])
            keys.append([664 + k * 90, "space", False])
            tap(670 + k * 90, "j", 8)
        end = 1250
        if ways == 1:               # out by the pause, the title and Quit, as a player would
            tap(1250, "esc")
            for q in range(5):
                tap(1300 + q * 16, "s", 4)
            tap(1400, "enter")
            for q in range(6):
                tap(1500 + q * 16, "s", 4)
            tap(1620, "enter")
            end = 2400
    else:                           # straight out from the title
        end = 420
    rp = os.path.join(work, "start_quit_keys_%d.json" % i)
    json.dump({"frames": end, "events": sorted(keys, key=lambda e: e[0])}, open(rp, "w"))
    before = set(names.crash_reports())
    t = time.time()
    p = subprocess.run([exe, "--resolution", "1280x720", "--windowed", "--", "--windowed=1", "--replay=" + rp], env=app_env.env_of(app), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900)
    log = p.stdout.decode(errors="replace")
    errs = [l for l in log.splitlines() if "ERROR" in l or "SCRIPT" in l or "Parse" in l]
    rows.append({"start": i + 1, "way": ["replay ends", "pause, title, Quit", "from the title"][ways], "exit": p.returncode, "seconds": round(time.time() - t, 1),
                 "errors": errs[:8], "warnings": sum("WARNING" in l for l in log.splitlines()), "crash_reports": sorted(set(names.crash_reports()) - before)})
    print(json.dumps(rows[-1]), flush=True)
bad = [r for r in rows if r["exit"] != 0 or r["errors"] or r["crash_reports"]]
json.dump({"app": app, "when": time.strftime("%Y-%m-%d %H:%M"), "load": os.getloadavg(), "starts": rows, "bad": len(bad)}, open(out, "w"), indent=1)
print("%d starts, %d not clean" % (n, len(bad)))
sys.exit(1 if bad else 0)
