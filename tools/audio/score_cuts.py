#!/usr/bin/env python3
"""Listen to every raw cut and to the stretch of recording it came from.

Usage: .venv/bin/python -I tools/audio/score_cuts.py
Writes work/audio/cuts/listen.json: cut id -> scores. Two scores for "a recording of real skateboarding":
  p          the cut itself
  p_context  0.9 s of the recording around a one-shot, 5 s for a loop (the two lengths the model was validated on)
For Freesound recordists that also appear in the labelled test set, the classifier is refitted without them first.
"""
import json, sys
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from listen import CLASSES, PROBE, Ears, probe_x, probe_predict, SKATE_TAG
from sources import all_sources
from validate_listen import fit, load_feats

OUT = alib.ROOT / "work/audio/cuts"

if __name__ == "__main__":
    idx = json.load(open(OUT / "index.json"))
    S = all_sources()
    truth, d, names, y, g, kind = load_feats()
    X = probe_x({k: d[k] for k in ("ast", "unf", "gen")}, None)
    full = {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
    C = float(full["C"])
    heads = {}

    def head(author):
        k = "fs:" + author
        if k not in set(g):
            return full, False
        if k not in heads:
            m = (g != k) & (kind != "tiny")
            heads[k] = fit(X[m], y[m], C)
        return heads[k], True

    # a cut is heard again only if its samples changed
    cache = json.load(open(OUT / "listen.json")) if (OUT / "listen.json").exists() else {}
    import hashlib
    from concurrent.futures import ThreadPoolExecutor
    ears, out = Ears(), {}
    ids = list(idx)

    def prepare(k):
        h = hashlib.sha1((OUT / f"{k}.wav").read_bytes()).hexdigest()[:16]
        if cache.get(k, {}).get("sha") == h:
            return k, h, None, None
        x, _ = sf.read(OUT / f"{k}.wav", always_2d=True)
        c = idx[k]
        a, b = c["span"]
        t0, dur = (max(0.0, a - 0.05), 0.9) if c["kind"] == "oneshot" and b - a < 0.9 else (a, min(5.0, b - a))
        return k, h, alib.condition(x.mean(axis=1)), alib.condition(alib.load(S[c["src"]]["path"], start=t0 or None, dur=dur))

    pool = ThreadPoolExecutor(6)
    stream = pool.map(prepare, ids)
    for i in range(0, len(ids), 8):
        part, xs, cs, hs = [], [], [], []
        for _ in ids[i:i + 8]:
            k, h, x, c = next(stream)
            if x is None:
                out[k] = cache[k]
                continue
            part.append(k)
            hs.append(h)
            xs.append(x)
            cs.append(c)
        if not part:
            continue
        f, fc = ears.embed(xs), ears.embed(cs)
        cap = ears.captions(f)
        for j, k in enumerate(part):
            P, held = head(S[idx[k]["src"]]["author"])
            one = {q: v[j:j + 1] for q, v in f.items()}
            con = {q: v[j:j + 1] for q, v in fc.items()}
            p, pc = probe_predict(probe_x(one, None), P)[0], probe_predict(probe_x(con, None), P)[0]
            top = np.argsort(-f["tags"][j])[:4]
            out[k] = dict(p=[round(float(v), 3) for v in p], p_context=[round(float(v), 3) for v in pc], held_out=held, tag_skateboard=round(float(f["tags"][j, ears.tag.ix[SKATE_TAG]]), 3),
                          context_tag_skateboard=round(float(fc["tags"][j, ears.tag.ix[SKATE_TAG]]), 3), tags=[[ears.tag.labels[q], round(float(f["tags"][j, q]), 3)] for q in top],
                          speech=round(float(max(f["tags"][j, ears.tag.ix[q]] for q in ("Speech", "Conversation", "Child speech, kid speaking"))), 3), music=round(float(f["tags"][j, ears.tag.ix["Music"]]), 3),
                          sounds_like=cap[j], sha=hs[j])
        print(i, len(ids), flush=True)
        json.dump({**cache, **out}, open(OUT / "listen.json", "w"), indent=1)
    json.dump(out, open(OUT / "listen.json", "w"), indent=1)
    print(len(out), "scored")
