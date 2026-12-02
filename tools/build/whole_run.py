"""The delivered zip as a person gets it: unpacked into a new folder, opened by Launch Services (what a double-click does), whole timed runs skated with real key events, drawn in its window with its sound, the
result page, and out. Three times by default. Clean: it ended by itself, no error in what it printed, no crash report, at least one run from its start to its result page (110 s or more), every picture seen.

    .venv/bin/python -I tools/build/whole_run.py ZIP KEYS.json OUT_DIR [--times 3]      (wants the card's turn and a night: it opens a window; tools/heavy.py run --first --slots 3 -- tools/gpu.py run --what whole -- ...)

KEYS.json: {"frames": N, "events": [[frame, key, down], ...]}: a player's saved keys (rounds/NN/player/keys.json, rounds/NN/critic/keys.json) at 60 pictures a second.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import names


def errors(text):
    return [l for l in text.splitlines() if "ERROR" in l or "Parse Error" in l]


def whole_runs(marks, frame_ms):
    """Seconds of every run that went from its first mark `run` to a mark `result`; a pause in it is no end, the title is."""
    out, start = [], None
    for what, at in marks:
        if what == "run" and start is None:
            start = at
        elif what == "result":
            if start is not None:
                out.append(round(sum(frame_ms[start:at]) / 1000.0, 1))
            start = None
        elif what == "title":
            start = None
    return out


def clean(r):
    return bool(r["ended"] and not r["errors"] and not r["crash_reports"] and r["unseen"] == 0 and r["replay_seen"] and any(s >= 110.0 for s in r["runs"]))


def main(a):
    times = int(a[a.index("--times") + 1]) if "--times" in a else 3
    zip_, keys, out = (os.path.abspath(x) for x in a[:3])
    os.makedirs(out, exist_ok=True)
    frames = json.load(open(keys))["frames"]
    sha = hashlib.sha256()
    with open(zip_, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            sha.update(b)
    rows = []
    for i in range(times):
        d = os.path.join(out, "unpacked_%d" % (i + 1))
        if os.path.exists(d):
            raise SystemExit("there is a folder already: " + d)
        os.makedirs(d)
        subprocess.run(["ditto", "-x", "-k", zip_, d], check=True)
        app = os.path.join(d, next(n for n in os.listdir(d) if n.endswith(".app")))
        log, fps = os.path.join(out, "log_%d.txt" % (i + 1)), os.path.join(out, "marks_%d.json" % (i + 1))
        before = set(names.crash_reports())
        t = time.time()
        p = subprocess.Popen(["open", "-n", "-W", "--stdout", log, "--stderr", log, app, "--args", "--max-fps", "60", "--", "--replay=" + keys, "--fpslog=" + fps, "--nosave=1"])
        try:
            p.wait(frames / 60.0 + 240)
            ended = True
        except subprocess.TimeoutExpired:
            ended = False
            subprocess.run(["pkill", "-f", os.path.join(app, "Contents", "MacOS")])
        time.sleep(3)
        text = open(log, errors="replace").read() if os.path.exists(log) else ""
        m = json.load(open(fps)) if os.path.exists(fps) else {"marks": [], "frame_ms": [], "unseen": -1}
        rows.append({"time": i + 1, "ended": ended, "seconds": round(time.time() - t, 1), "errors": errors(text)[:10], "warnings": text.count("WARNING"), "crash_reports": sorted(set(names.crash_reports()) - before),
                     "runs": whole_runs(m["marks"], m["frame_ms"]), "marks": [x[0] for x in m["marks"]], "unseen": m["unseen"], "pictures": len(m["frame_ms"]), "window": m.get("window"),
                     "replay_seen": "REPLAY " in text})
        rows[-1]["clean"] = clean(rows[-1])
        print(json.dumps(rows[-1]), flush=True)
        shutil.rmtree(d)
    ok = all(r["clean"] for r in rows)
    json.dump({"zip": zip_, "sha256": sha.hexdigest(), "keys": keys, "when": time.strftime("%Y-%m-%d %H:%M"), "load": os.getloadavg(), "times": rows, "clean": ok}, open(os.path.join(out, "whole_run.json"), "w"), indent=1)
    print("%s: %d of %d clean; runs from start to result page: %s" % (os.path.basename(zip_), sum(r["clean"] for r in rows), len(rows), [r["runs"] for r in rows]))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main(sys.argv[1:])
