#!/usr/bin/env python3
"""Tag every 5 s window of the study clips (AST + CLAP) -> work/audio/scan_clips.json"""
import sys, json, glob
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np, alib, models
R = alib.ROOT
T, C = models.Tagger(), models.Clap()
pr = ["skateboard wheels rolling on concrete", "skateboard tricks", "music", "speech", "video game sound effects"]
tx = C.text(pr)
out = {}
keys = ["Skateboard", "Music", "Speech", "Scrape", "Roll", "Sound effect", "Cheering", "Crowd", "Wind noise (microphone)", "Vehicle", "Clatter"]
for f in sorted(glob.glob(str(R / "refs/clips/*/*"))):
    if not f.endswith((".mp4", ".webm", ".ogv")) or not alib.has_audio(f):
        continue
    try:
        x = alib.load(f)
    except Exception as e:
        print(f, e)
        continue
    W = models.windows(x, win=5.0, hop=5.0)
    P, _ = T([w for _, w in W])
    A = C.audio([w for _, w in W]) @ tx.T
    out[f] = [dict(t=round(t, 2), rms=round(alib.rms_db(w), 1), cen=round(alib.centroid(w)),
                   **{k: round(float(P[i][T.ix[k]]), 3) for k in keys},
                   clap=[round(float(v), 3) for v in A[i]]) for i, (t, w) in enumerate(W)]
    a = np.array([[r["Skateboard"], r["Music"], r["Speech"]] for r in out[f]])
    print(Path(f).name, len(W), "mean skate %.2f music %.2f speech %.2f" % tuple(a.mean(0)), flush=True)
json.dump(out, open(R / "work/audio/scan_clips.json", "w"))
