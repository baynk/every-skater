#!/usr/bin/env python3
"""Cut the sound library from permitted recordings, as listed in cutlist.py.

Usage: .venv/bin/python -I tools/audio/cut.py [--only cat,cat]
Writes raw cuts to work/audio/cuts/<id>.wav (float, before level matching) and work/audio/cuts/index.json.
Nothing is synthesized: a cut is a span of one recording, high-passed, optionally gently denoised with noise
from the same recording, faded; loops are the span cross-faded into itself, and wheels whose top the recorder lost have it lifted again (a tone
control, at most 12 dB over 1.5 kHz, as far as wheels in films of real skating are bright).
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from mix_check import colour
from sources import all_sources

SR = alib.SR
OUT = alib.ROOT / "work/audio/cuts"


def env_db(x, win=0.005):
    h = int(win * SR)
    n = len(x) // h
    return 20 * np.log10(np.sqrt(np.mean(x[: n * h].reshape(n, h) ** 2, axis=1) + 1e-14))


def flatten(x, win=0.6, lim=6.0):
    """Ride the level of a steady sound: undo slow swells (0.6 s), never more than +-6 dB."""
    w = np.hanning(int(win * SR))
    w /= w.sum()
    e = np.sqrt(np.convolve(np.pad(x ** 2, (len(w) // 2, len(w) // 2), "reflect"), w, "same")[len(w) // 2:len(w) // 2 + len(x)] + 1e-14)
    g = np.median(e) / e
    return x * np.clip(g, 10 ** (-lim / 20), 10 ** (lim / 20))


WHEELS = {"high": -11.2, "top": -21.3}          # rolling in films of real skating, as they have it (real_events.py: rollis_high, rollis_top)


def wheels_lift(y, most=12.0):
    """How many dB over 1.5 kHz bring rolling wheels nearest to the colour they have in films. Many recorders lost that (a phone in a pocket, a
    soft microphone, a camera far off): under the sounds of a place such wheels are a rumble. Nothing is ever taken away."""
    best, lift = None, 0.0
    for g in np.arange(0.0, most + 0.1, 1.0):
        c = colour(alib.shelf(y, 1500, g, loop=True) if g else y)
        e = sum((c[b] - t) ** 2 for b, t in WHEELS.items())
        if best is None or e < best - 1e-9:
            best, lift = e, float(g)
    return lift


def local_crest(x):
    i = int(np.argmax(np.abs(x)))
    s = x[max(0, i - 480):i + 480]
    return alib.dbfs_peak(s) - alib.rms_db(s)


def one(c, S):
    v = S[c["src"]]
    pad = 0.35
    a = max(0.0, c["t0"] - pad)
    ch = c.get("channel", 0 if v["author"] == "mbezzola" and v["ch"] == 2 else None)
    dur = c["t1"] - a + pad
    if ch is not None:
        x, how = alib.load(v["path"], start=a or None, dur=dur, channel=ch), "mid"
    else:
        x, how = alib.to_mono(alib.load(v["path"], start=a or None, dur=dur, mono=v["ch"] == 1))
        ch = {"left": 0, "right": 1}.get(how)
    clip = alib.clip_runs(x[int((c["t0"] - a) * SR):int((c["t1"] - a) * SR)])
    if c.get("dn"):
        n = alib.load(v["path"], start=c["dn"][0] or None, dur=c["dn"][1] - c["dn"][0], channel=ch)
        x = alib.denoise(x, n, amount=c.get("dn_amount", 0.7), floor_db=c.get("dn_floor", -12))
    x = alib.highpass(x, c["hp"])
    i0, i1 = int((c["t0"] - a) * SR), int((c["t1"] - a) * SR)
    i1 = min(i1, len(x))
    if c["kind"] == "loop":
        n = int(c["xfade"] * SR)
        y = x[i0:i1 + n]
        if c.get("flat"):
            y = flatten(y, lim=c.get("flat_db", 6.0))
        y = alib.make_loop(y, c["xfade"])
        lift = wheels_lift(y) if c["cat"].startswith("roll_") and c.get("skating", True) else 0.0
        if lift:
            y = alib.shelf(y, 1500, lift, loop=True)
        return y, dict(span=[c["t0"], round(c["t0"] + (len(y) + n) / SR, 3)], clip=clip, fin=None, fout=None, mono=how, lift=lift)
    if c.get("snap", True):  # start on the attack
        lo, hi = max(0, i0 - int(0.03 * SR)), min(len(x), i0 + int(0.07 * SR))
        on = [int(o * SR) for o in alib.onsets(x[max(0, lo - 4800):hi + 2400], k=5, min_gap=0.015)]
        on = [o + max(0, lo - 4800) for o in on if lo <= o + max(0, lo - 4800) <= hi]
        if on:
            i0 = max(0, on[0] - int(c.get("pre", 0.004) * SR))
        e = env_db(x)
        k0 = int(i0 / SR / 0.005)
        k1 = int(i1 / SR / 0.005)
        pk = e[k0:k1].max()
        floor = np.percentile(e, 10)
        lim = max(floor + 4, pk - c.get("range", 46))
        k = k1
        while k > k0 + 8 and e[k - 1] < lim:
            k -= 1
        i1 = min(i1, int((k * 0.005 + 0.012) * SR))
        fin, fout = c.get("fin", 0.002), min(c.get("fout", 0.04), 0.35 * (i1 - i0) / SR)
    else:
        fin, fout = c.get("fin", 0.005), c.get("fout", 0.02)
    y = alib.fade(x[i0:i1], fin, fout)
    # how far the sound stands above the quietest 50 ms within 3 s of it in the recording
    b0 = max(0.0, c["t0"] - 3)
    near = alib.load(v["path"], start=b0 or None, dur=c["t1"] + 3 - b0, channel=ch, mono=ch is None)
    e = env_db(alib.highpass(near, c["hp"]), 0.05)
    snr = env_db(y, 0.01).max() - np.percentile(e, 3) if len(e) >= 8 else None
    return y, dict(span=[round(a + i0 / SR, 3), round(a + i1 / SR, 3)], clip=clip, fin=fin, fout=round(fout, 3), mono=how, snr=None if snr is None else round(float(snr), 1))


def bed(c, S):
    v = S[c["src"]]
    n = c["xfade"]
    x = alib.load(v["path"], start=c["t0"] or None, dur=c["t1"] - c["t0"] + n, mono=False)
    clip = alib.clip_runs(x)
    x = alib.highpass(x, c["hp"])
    if c.get("once"):  # an event that passes by and is played once
        return alib.fade(x, 2.0, 3.0), dict(span=[c["t0"], round(c["t0"] + len(x) / SR, 3)], clip=clip, fin=2.0, fout=3.0, mono="stereo")
    y = alib.make_loop(x, n)
    return y, dict(span=[c["t0"], round(c["t0"] + len(x) / SR, 3)], clip=clip, fin=None, fout=None, mono="stereo")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    from cutlist import CUTS
    S = all_sources()
    OUT.mkdir(parents=True, exist_ok=True)
    ip = OUT / "index.json"
    idx = json.load(open(ip)) if ip.exists() and a.only else {}
    only = set(a.only.split(",")) if a.only else None
    for c in CUTS:
        if only and c["cat"] not in only:
            continue
        if c["src"] not in S:
            print("no source", c["src"])
            continue
        y, m = (bed if c["kind"] == "bed" else one)(c, S)
        sf.write(OUT / f"{c['id']}.wav", y.astype(np.float32), SR, subtype="FLOAT")
        mono = y if y.ndim == 1 else y.mean(axis=1)
        idx[c["id"]] = dict(c, **m, dur=len(y) / SR, peak=alib.dbfs_peak(y), rms=alib.rms_db(y), cen=alib.centroid(mono), crest=round(local_crest(mono), 1))
    ids = {c["id"] for c in CUTS}
    for f in OUT.glob("*.wav"):  # cuts no longer on the list
        if f.stem not in ids:
            f.unlink()
    idx = {k: v for k, v in idx.items() if k in ids}
    json.dump(idx, open(ip, "w"), indent=1)
    print(len(idx), "cuts")
