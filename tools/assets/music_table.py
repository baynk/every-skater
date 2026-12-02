#!/usr/bin/env python3
"""Merge measurement files and print one line per track.  usage: music_table.py META.json OUT.csv MEAS.json..."""
import csv, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib.util
spec = importlib.util.spec_from_file_location("mm", os.path.join(os.path.dirname(os.path.abspath(__file__)), "music_measure.py")); mm = importlib.util.module_from_spec(spec); spec.loader.exec_module(mm)
G = mm.GROUPS
meta = {str(e["track_id"]): e for e in json.load(open(sys.argv[1]))}
R = {}
for p in sys.argv[3:]:
    if os.path.exists(p): R.update(json.load(open(p)))
rows = []
for t, r in R.items():
    if not r.get("done"): continue
    e = meta.get(t, {}); c = r.get("clap", {})
    top = lambda k, n=2: "; ".join("%s %.0f%%" % (G[k][i], 100 * c[k][i]) for i in sorted(range(len(c[k])), key=lambda i: -c[k][i])[:n]) if k in c else ""
    rows.append(dict(id=t, artist=r.get("artist"), title=r.get("title"), album=e.get("album", ""), licence=e.get("licence") or e.get("license") or "", year=e.get("year", ""), dur=r["dur"], codec=r["codec"], kbps=r["kbps"], lufs=r["lufs"], lra=r["lra"], tp=r["true_peak"], plr=r["plr"], crest=r["crest_med"], width=r["width"], clip_ppm=r["clip_ppm"], low=r["low_db"], air=r["air_db"], rolloff=r["rolloff_hz"], bpm=r["tempo"], beat_cv=r["beat_cv"], pulse=r["pulse"], style=top("style", 3), drums=top("drums", 1), voice=top("voice", 2), quality=top("quality", 2), mood=top("mood", 2)))
rows.sort(key=lambda r: (str(r["artist"]), str(r["title"])))
with open(sys.argv[2], "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
for r in rows:
    print(f"{r['id']:>6} {str(r['artist'])[:22]:22s} {str(r['title'])[:26]:26s} {str(r['licence'])[-14:]:14s} {r['dur']:4.0f}s {r['lufs']:6.1f} LRA{r['lra'] or 0:4.1f} PLR{r['plr'] or 0:5.1f} {r['bpm']:5.0f}bpm cv{r['beat_cv'] or 0:.2f} | {r['style'][:74]} | {r['drums'][:24]} | {r['voice'][:34]} | {r['quality'][:36]} | {r['mood'][:30]}")
