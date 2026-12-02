"""After every command of a critic: the lines of the run that goes on, as the game's log has them (log.json -> lines.jsonl). python3 tools/critic/lines.py DIR [FRAME the command ended in]"""
import json
import os
import sys
import time

D = sys.argv[1]
try:
    d = json.load(open(os.path.join(D, "log.json")))
except (OSError, ValueError):
    sys.exit(0)
ev = d["events"]
if ev:
    row = {"clock": time.strftime("%H:%M:%S"), "frame": int(sys.argv[2]) if len(sys.argv) > 2 else ev[-1]["frame"], "t": ev[-1]["t"], "total": d.get("total", 0), "known": ev[-1]["said"]["known"], "lines": [(l["value"], l["mult"], len(l["items"])) for l in d["lines"]]}
    open(os.path.join(D, "lines.jsonl"), "a").write(json.dumps(row) + "\n")
