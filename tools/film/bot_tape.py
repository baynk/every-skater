"""A run a bot skated (tapes_*.jsonl of game/tests/prove/exploit_bots.gd) as a tape the game plays (--tape=ABS.json).

    .venv/bin/python -I tools/film/bot_tape.py work/botrun/tapes_X.jsonl "varied|55|0" work/tapes/NAME.json
"""
import base64
import gzip
import json
import sys

src, key, out = sys.argv[1:4]
for line in open(src):
    d = json.loads(line)
    if d["key"] == key:
        raw = gzip.decompress(base64.b64decode(d["tape"]))
        json.dump({"at": d["start"], "seconds": 120.0, "total": d["total"], "tape": base64.b64encode(raw).decode()}, open(out, "w"))
        print(out, len(raw) / 3 / 120, "s,", d["total"])
        break
else:
    sys.exit("no such run")
