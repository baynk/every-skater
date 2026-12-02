"""What one material costs the first time, by how it comes into the picture.   shader_cost.py OUT.json [--shader=res://...] [--prime=1] [--only=turn]
Runs gd/shader_cost.gd (with the app's lazy switch) and counts in the system's log what Metal compiled in each step: libraries from source, pipelines, and their seconds.
Goes through the gate and takes the card's turn."""
import collections
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
out = pathlib.Path(sys.argv[1]).resolve()
if "--read" not in sys.argv:
    extra = [a for a in sys.argv[2:] if a.startswith(("--shader=", "--prime=", "--only="))]
    subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", "100", "--what", "world: what a material costs", "--", "timeout", "140", "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--path", str(ROOT / "game"), "--resolution", "1920x1080", "-s", str(ROOT / "tools/art/gd/shader_cost.gd"), "--", "--out=" + str(out), *extra],
                   env=dict(os.environ, GODOT_MTL_SHADER_LOAD_STRATEGY="" if "--eager" in sys.argv else "lazy"), stdin=subprocess.DEVNULL, stdout=open(str(out) + ".log", "w"), stderr=subprocess.STDOUT)
d = json.load(open(out))
R = d["rows"]
ts = lambda t: datetime.datetime.fromtimestamp(t).strftime("%Y-%m-%d %H:%M:%S")
logf = str(out) + ".syslog"
if "--read" not in sys.argv:
    subprocess.run(["log", "show", "--start", ts(R[0]["from"] - 2), "--end", ts(R[-1]["to"] + 8), "--style", "compact", "--predicate", 'process == "MTLCompilerService"'], stdout=open(logf, "w"), stderr=subprocess.DEVNULL)
ev = []
for l in open(logf, errors="replace"):
    m = re.search(r"SUCCESS.*ParentProcessName=\w+?_(\d+).*TYPE=(\w+)<.*Time ([\d.]+) ms", l)
    if m and int(m.group(1)) == d["pid"]:
        ev.append((datetime.datetime.strptime(l[:23], "%Y-%m-%d %H:%M:%S.%f").timestamp(), m.group(2), float(m.group(3))))
print("%-42s %-28s %8s  %-22s %s" % ("step", "canvas mesh surface draw special", "made ms", "late pictures (ms)", "compiled: libraries (s), pipelines (s), functions (s)"))
for i, r in enumerate(R):
    to = R[i + 1]["from"] if i + 1 < len(R) else r["to"] + 8
    k = collections.defaultdict(lambda: [0, 0.0])
    for t, ty, ms in ev:
        if r["from"] <= t < to:
            k[ty][0] += 1
            k[ty][1] += ms / 1000.0
    g = lambda n: "%d (%.2f)" % tuple(k[n])
    print("%-42s %-28s %8.0f  %-22s %s, %s, %s" % (r["step"], " ".join(str(int(x)) for x in r["kinds"]), r["made_ms"], " ".join("%.0f" % x for x in r["late"][:6]), g("MTLBuildLibraryFromSourceToArchive"), g("MTLBuildFunctions"), g("MTLSpecializeFunctionToArchive")))
