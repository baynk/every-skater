#!/usr/bin/env python3
"""Find stretches of the field recordings that sound like a phrase (CLAP larger general, 1 s windows every 0.5 s).

  .venv/bin/python -I tools/audio/find_by_phrase.py embed            # cache embeddings, work/audio/clap1s/<sid>.npz
  .venv/bin/python -I tools/audio/find_by_phrase.py ask "a phrase"   # best windows across all recordings
Only a finder: what it finds is still checked on the spectrogram before anything is cut.
"""
import json, sys, time
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from sources import all_sources

OUT = alib.ROOT / "work/audio/clap1s"
WORDS = ("skat", "half pipe", "patin", "macba", "longboard", "gleisdreieck")


def field():
    S = all_sources()
    return {k: v for k, v in S.items() if v["dur"] >= 12 and any(w in f"{v['title']} {v['desc']}".lower() for w in WORDS)}


def embed():
    from models import Clap
    OUT.mkdir(parents=True, exist_ok=True)
    cl = Clap("larger_clap_general")
    lab = json.load(open(alib.ROOT / "work/models/ast-audioset/config.json"))["id2label"]
    ix = {v: int(k) for k, v in lab.items()}
    F = field()
    t0 = time.time()
    for i, (k, v) in enumerate(sorted(F.items(), key=lambda kv: kv[1]["dur"] * (0.3 if kv[0].split('_')[2 if kv[0].startswith('ia_aporee') else 1] in ("73184", "73186", "73187", "73188", "60113", "60269", "9109", "531811", "533857", "477450", "56529", "56530", "47855") else 1))):
        if (OUT / f"{k}.npz").exists():
            continue
        dur = min(v["dur"], 700)
        x = alib.load(v["path"], dur=dur if v["dur"] > dur else None)
        n, h = 48000, 24000
        st = np.arange(0, len(x) - n + 1, h)
        if not len(st):
            continue
        h_ = alib.highpass(x, 150)
        r = np.array([alib.rms_db(h_[s:s + n]) for s in st])
        keep = r > (np.median(r) - 1 if dur < 120 else max(np.median(r) + 2, np.percentile(r, 60)))  # in long recordings only what stands out
        sc = alib.ROOT / f"work/audio/scan/{k}.npz"
        if sc.exists():
            d = np.load(sc)
            p = d["ast"].astype(float)
            j = np.clip(np.searchsorted(d["t"], st / 48000, side="right") - 1, 0, len(p) - 1)
            keep &= (p[j, ix["Speech"]] < 0.75) & (p[j, ix["Music"]] < 0.3)
        st = st[keep]
        if not len(st):
            continue
        E = [cl.audio([x[s:s + n] for s in st[q:q + 16]], bs=16) for q in range(0, len(st), 16)]
        np.savez_compressed(OUT / f"{k}.npz", t=(st / 48000).astype(np.float32), e=np.concatenate(E).astype(np.float16), rms=r[keep].astype(np.float32))
        print(i, len(F), k, len(st), round(time.time() - t0), flush=True)


def ask(phrases, top=14):
    from listen import CAPTIONS
    from models import Clap
    cl = Clap("larger_clap_general")
    T = cl.text(phrases + CAPTIONS)
    hits = {p: [] for p in phrases}
    for f in sorted(OUT.glob("*.npz")):
        d = np.load(f)
        e = d["e"].astype(np.float32)
        e /= np.linalg.norm(e, axis=1, keepdims=True)
        L = cl.scale * e @ T.T
        P = np.exp(L - L.max(axis=1, keepdims=True))
        P /= P.sum(axis=1, keepdims=True)
        for j, p in enumerate(phrases):
            for q in np.argsort(-P[:, j])[:12]:
                hits[p].append((float(P[q, j]), float(L[q, j]), f.stem, float(d["t"][q]), float(d["rms"][q])))
    for p in phrases:
        print("\n##", p)
        seen = []
        for s, l, k, t, r in sorted(hits[p], reverse=True):
            if any(k == a and abs(t - b) < 1.2 for a, b in seen):
                continue
            seen.append((k, t))
            print(f"{s:.2f} {k}@{t:.1f} rms {r:.0f}")
            if len(seen) >= top:
                break


if __name__ == "__main__":
    embed() if sys.argv[1] == "embed" else ask(sys.argv[2:])
