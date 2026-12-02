"""What the Mac was doing when a measured run had a late picture.   late_log.py RUN.json LOG.txt [LOG2.txt] [--from MS] [--within S]
RUN.json is tools/measure's report (its .raw.json beside it has every picture's time and was written as the program ended: so the clock of the run's first picture is known to
about 0.1 s). LOG.txt is `log show --style compact` of that time. For every late picture: what the compile service did for the program, and what the system said about the lock screen,
the display and Game Mode within S seconds (0.5). Nothing else of the log is printed."""
import datetime
import json
import os
import re
import sys

a = sys.argv[1:]
opt = lambda k, d: float(a[a.index(k) + 1]) if k in a else d
least, within = opt("--from", 24.0), opt("--within", 0.5)
files = [x for x in a if x.endswith((".json", ".txt"))]
run = json.load(open(files[0]))
raw = json.load(open(files[0] + ".raw.json"))
f = raw["frame_ms"]
m = {k: v for k, v in raw["marks"]}
end = os.stat(files[0] + ".raw.json").st_mtime
t0 = end - sum(f[m["run"]:]) / 1000.0
WORDS = re.compile(r"[Ll]ock ?screen|screen lock|unlocked|Game mode (enabled|disabled|status)|displayState|Compilation (BEGIN|SUCCESS)")
ev = []
for p in files[1:]:
    for l in open(p, errors="replace"):
        if l.startswith("20") and WORDS.search(l):
            t = datetime.datetime.strptime(l[:23], "%Y-%m-%d %H:%M:%S.%f").timestamp()
            who = l[27:].split("[")[0].strip()
            ev.append((t - t0, who, re.sub(r"^.*?\] ?", "", re.sub(r"\[[^\]]*\]", "", l[27:].split("]", 1)[1])).strip()[:150]))
ev.sort()
c = [e for e in ev if e[1] == "MTLCompilerService" and "SUCCESS" in e[2] or e[1] == "MTLCompilerService" and "Compilation SUCCESS" in e[2]]
print("the run begins at %s; %.1f s of loading before it" % (datetime.datetime.fromtimestamp(t0).strftime("%H:%M:%S.%f")[:-4], sum(f[:m["run"]]) / 1000.0))
before = [e for e in ev if e[1] == "MTLCompilerService" and "SUCCESS" in e[2]]
print("compiled for the program: %d before the run, %d in it (at %s s)" % (sum(e[0] < 0 for e in before), sum(0 <= e[0] < 122 for e in before), ", ".join("%.1f" % e[0] for e in before if 0 <= e[0] < 122)[-400:]))
for i, s, ms in run["late"]:
    if ms < least:
        continue
    near = [e for e in ev if abs(e[0] - s) < within]
    print("late %6.2f s %5.1f ms: compiling %d; %s" % (s, ms, sum(e[1] == "MTLCompilerService" for e in near), "; ".join("%+.2f %s: %s" % (e[0] - s, e[1], e[2]) for e in near if e[1] != "MTLCompilerService")[:700] or "nothing"))
