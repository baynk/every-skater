#!/usr/bin/env python3
"""Tag every downloaded source in 5 s windows (AST AudioSet tags + CLAP embedding), cached per source.

Usage: .venv/bin/python -I tools/audio/scan_library.py [--win 5 --hop 5] [--only fs_,ia_]
Writes work/audio/scan/<source_id>.npz (t, ast probs, clap emb, ast emb, rms, centroid, clipping).
"""
import argparse, sys, time
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from sources import all_sources
from models import Tagger, Clap, windows

ap = argparse.ArgumentParser()
ap.add_argument("--win", type=float, default=5)
ap.add_argument("--hop", type=float, default=5)
ap.add_argument("--only", default="")
ap.add_argument("--loop", action="store_true", help="keep polling for new sources until a file work/audio/scan.stop exists")
a = ap.parse_args()
OUT = alib.ROOT / "work/audio/scan"
tg, cl = Tagger(), Clap()
bad = set()
while True:
    todo = [(k, v) for k, v in sorted(all_sources().items(), key=lambda kv: kv[1]["dur"])
            if not (OUT / f"{k}.npz").exists() and k not in bad and (not a.only or k.startswith(tuple(a.only.split(","))))]
    for i, (k, v) in enumerate(todo):
        t0 = time.time()
        try:
            T, P, C, E, R, G, K = [], [], [], [], [], [], []
            dur = v["dur"]
            chunk = 120.0
            s = 0.0
            while s < max(dur, 0.1):
                x = alib.load(v["path"], start=s if s else None, dur=chunk if dur > chunk else None)
                if len(x) < 2000:
                    break
                ws = windows(x, win=a.win, hop=a.hop)
                xs = [w for _, w in ws]
                p, e = tg(xs)
                c = cl.audio(xs)
                for (t, w) in ws:
                    T.append(s + t)
                    R.append(alib.rms_db(w))
                    G.append(alib.centroid(w))
                    K.append(alib.clip_runs(w))
                P.append(p); C.append(c); E.append(e)
                s += chunk
                if dur <= chunk:
                    break
            np.savez_compressed(OUT / f"{k}.npz", t=np.array(T, np.float32), ast=np.concatenate(P).astype(np.float16),
                                clap=np.concatenate(C).astype(np.float16), emb=np.concatenate(E).astype(np.float16),
                                rms=np.array(R, np.float32), cen=np.array(G, np.float32), clip=np.array(K))
            sk = np.concatenate(P)[:, tg.ix["Skateboard"]]
            print(f"{i+1}/{len(todo)} {k} {dur:.0f}s n={len(T)} skate max {sk.max():.2f} mean {sk.mean():.2f} ({time.time()-t0:.1f}s)", flush=True)
        except Exception as ex:
            bad.add(k)
            print("FAILED", k, str(ex)[:200], flush=True)
    if not a.loop or (alib.ROOT / "work/audio/scan.stop").exists():
        break
    time.sleep(60)
