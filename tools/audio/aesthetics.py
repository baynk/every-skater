#!/usr/bin/env python3
"""Learned ratings of sound (Audiobox Aesthetics, Meta, CC BY 4.0: production quality PQ, production complexity PC, enjoyment CE, usefulness CU; 10 s, 16 kHz) as a listener: tested first on the
known pairs of ask_lm.py; an axis may speak about ours only on a question whose sets it gets right.

  .venv/bin/python tools/gpu.py run -- .venv/bin/python -I tools/audio/aesthetics.py rate [--secs 120]     (ask again until it says done)
  .venv/bin/python -I tools/audio/aesthetics.py report [--md OUT]

Weights: work/models/audiobox-aesthetics (config.json, model.safetensors; source.json says from where), code: the package beside them (uv pip install --target, nothing of it is in the app).
"""
import argparse, json, os, sys, time
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import ask_lm as A

MODEL = alib.ROOT / "work/models/audiobox-aesthetics"
KEEP = A.KEEP / "audiobox_rates.json"
AXES = {"PQ": "production quality", "PC": "production complexity", "CE": "content enjoyment", "CU": "content usefulness"}


def count(rates):
    """axis -> set -> right / undecided / wrong of so many."""
    out = {}
    for key, v in rates.items():
        s, k, side = key.split("|")
        if side != "good" or s in ("pair", "level"):
            continue
        w = rates.get("%s|%s|bad" % (s, k))
        if w is None:
            continue
        for a in v:
            r = out.setdefault(a, {}).setdefault(s, dict(right=0, order=0, wrong=0, none=0, n=0))
            r["n"] += 1
            r["right" if v[a] > w[a] else "wrong" if v[a] < w[a] else "order"] += 1
    return out


def passes(t, axis, q):
    return A.passes({q: {s: t.get(axis, {}).get(s) for s in A.QUESTIONS[q]["sets"] if t.get(axis, {}).get(s)}}, q)


def pairs(rates, axis):
    """(ours higher, theirs higher, where theirs) of the critic's pairs; p05b stands for p05."""
    o, th = 0, []
    for key in sorted(rates):
        s, p, side = key.split("|")
        if s == "pair" and side == "good" and p != "p05":
            if rates[key][axis] > rates["pair|%s|bad" % p][axis]:
                o += 1
            else:
                th.append(p)
    return o, len(th), th


def load():
    import torch
    sys.path.insert(0, str(MODEL / "code"))
    from audiobox_aesthetics.model.aes import AesMultiOutput
    m = AesMultiOutput.from_pretrained(str(MODEL))
    dev = os.environ.get("LISTEN_DEV") or ("mps" if torch.backends.mps.is_available() else "cpu")
    return m.to(dev).eval(), dev


def rate(secs):
    import soxr, torch
    KEEP.parent.mkdir(parents=True, exist_ok=True)
    R = json.load(open(KEEP)) if KEEP.exists() else {}
    t0 = time.time()
    todo = [("pair", None)] + [(s, None) for s in A.SETS]
    m = None
    for s, _ in todo:
        names = sorted(A.pairs_of_the_critic()) if s == "pair" else [str(k) for k in range(10)]
        if all("%s|%s|bad" % (s, k) in R for k in names):
            continue
        if time.time() - t0 > secs:
            print("not done: at", s)
            return
        if m is None:
            m, dev = load()
        got = A.pairs_of_the_critic() if s == "pair" else dict(zip(names, A.known(s)))
        xs, ks = [], []
        for k in names:
            a, b = got[k]
            a, b = A.ready(a), (A.ready(b) if s != "quiet" else A.ready(a) * 10 ** (-6 / 20))
            for side, x in (("good", a), ("bad", b)):
                xs.append(A.ten(soxr.resample(x, alib.SR, 16000, quality="VHQ"), 160000))
                ks.append("%s|%s|%s" % (s, k, side))
        for i in range(0, len(xs), 8):
            w = torch.tensor(np.stack(xs[i:i + 8]), dtype=torch.float32, device=dev)[:, None, :]
            with torch.inference_mode():
                p = m({"wav": w, "mask": torch.ones_like(w, dtype=torch.bool)})
            for j, k in enumerate(ks[i:i + 8]):
                R[k] = {a: round(float(p[a][j]) * m.target_transform[a]["std"] + m.target_transform[a]["mean"], 3) for a in AXES}
        json.dump(R, open(KEEP, "w"), indent=1)
    # how much of it is the music: ours and real tapes with the same songs at several levels (fair_probe.py)
    import fair_probe
    C = fair_probe.clips()
    todo = [n for n, c in C.items() if (", music " in c["side"] or c["side"] == "song alone") and "level|%s|%s" % (c["side"], n) not in R]
    for i in range(0, len(todo), 8):
        if time.time() - t0 > secs:
            print("not done: %d clips with music left" % (len(todo) - i))
            return
        if m is None:
            m, dev = load()
        xs = [A.ten(soxr.resample(A.ready(C[n]["make"]()), alib.SR, 16000, quality="VHQ"), 160000) for n in todo[i:i + 8]]
        w = torch.tensor(np.stack(xs), dtype=torch.float32, device=dev)[:, None, :]
        with torch.inference_mode():
            p = m({"wav": w, "mask": torch.ones_like(w, dtype=torch.bool)})
        for j, n in enumerate(todo[i:i + 8]):
            R["level|%s|%s" % (C[n]["side"], n)] = {a: round(float(p[a][j]) * m.target_transform[a]["std"] + m.target_transform[a]["mean"], 3) for a in AXES}
        json.dump(R, open(KEEP, "w"), indent=1)
    print("done", len(R))


def levels(rates):
    """side -> axis -> the middle of its clips."""
    g = {}
    for k, v in rates.items():
        w = k.split("|")
        if w[0] == "level":
            for a, x in v.items():
                g.setdefault(w[1], {}).setdefault(a, []).append(x)
    return {s: {a: float(np.median(x)) for a, x in v.items()} for s, v in g.items()}


def report():
    R = json.load(open(KEEP))
    t = count(R)
    L = ["## Audiobox Aesthetics (ratings of single clips)", "", "Known pairs: the better clip rated higher / the same / lower, of so many.", "", "| axis | " + " | ".join(A.SETS) + " | may speak about |", "|---|" + "---|" * (len(A.SETS) + 1)]
    for a in AXES:
        ok = [q for q in A.QUESTIONS if passes(t, a, q)]
        L.append("| %s (%s) | %s | %s |" % (a, AXES[a], " | ".join("%d/%d/%d of %d" % (r["right"], r["order"], r["wrong"], r["n"]) if (r := t.get(a, {}).get(s)) else "" for s in A.SETS), ", ".join(ok) or "nothing"))
    L += ["", "The critic's pairs (p05b for p05), ours rated higher / theirs; middle of ours and of theirs; whatever the axis may speak about:"]
    for a in AXES:
        o, th, w = pairs(R, a)
        med = lambda side: np.median([v[a] for k, v in R.items() if k.startswith("pair|") and k.endswith(side) and "|p05|" not in k])
        L.append("- %s: %d / %d (theirs: %s); %.2f and %.2f" % (a, o, th, ", ".join(w) or "none", med("good"), med("bad")))
    lv = levels(R)
    if lv:
        L += ["", "How much of it is the music: the same sound with the same songs at several levels against it (LUFS), middle of the ratings:", "", "| | " + " | ".join(AXES) + " |", "|---|" + "---|" * len(AXES)]
        L += ["| %s | %s |" % (s, " | ".join("%.2f" % v[a] for a in AXES)) for s, v in lv.items()]
    return "\n".join(L)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", choices=["rate", "report"])
    a.add_argument("--secs", type=float, default=110.0)
    a.add_argument("--md")
    a = a.parse_args()
    if a.what == "rate":
        rate(a.secs)
    else:
        o = report()
        print(o)
        if a.md:
            Path(a.md).write_text(o + "\n")
