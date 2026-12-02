#!/usr/bin/env python3
"""Each kind of sound (roll, pop, landings, locks and grinds on steel and stone) beside the same in films of real skating: not how loud (hit_levels.py says that) but what it is like: its colour from
moment to moment, how it rings out, how rough it is.

  .venv/bin/python -I tools/audio/events_beside.py RUNS_DIR [--other DIR2] [--md OUT] [--json OUT]        RUNS_DIR of sound_only.sh (NAME_skate.wav, NAME_place.wav, NAME.json)

A hit is a picture of 14 half-octave bands (150 Hz to 9 kHz) by six stretches of time from 60 ms before it to 280 ms after, in dB of its own first 70 ms; what lasts is 14 bands and the roughness of its
level. How far a sound is from the films': the middle over all cells of how many of the films' own spreads it lies off (a spread is at least 2.5 dB, a cell counts at most 5).
Whether this can be trusted is asked first of sounds whose answer is known: every film sound, measured against the OTHER films, must be nearer than the same sound made dull (low-passed at 1.5 kHz), thin
(high-passed at 500 Hz) and, hits, than a computer-made imitation (the side `colour`: the first 70 ms), and than the same with a tail of 0.5 s (the side `ring`: 70 to 280 ms): in 8 of 10 of each, or that side
of that kind is not judged. (The first run, Nov 27 15:33, had one number for both sides: no kind passed it, because of the tails; what a tail says and what a blow says are two questions.)
The films' times are read off their pictures (film_hits.txt); far and noisy ones and films with a held level are left out, as in hit_levels.py.
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import hit_levels as H

SR = alib.SR
BANDS = [(150 * 2 ** (k / 2 * 0.845), 150 * 2 ** ((k + 1) / 2 * 0.845)) for k in range(14)]           # (150 Hz to 9 kHz)
HITS = [(-0.06, -0.015), (0.0, 0.010), (0.010, 0.030), (0.030, 0.070), (0.070, 0.140), (0.140, 0.280)]
LEAST_FILMS, LEAST_EVENTS, SPREAD, MOST, FLOOR = 2, 5, 2.5, 5.0, -50.0
GROUPS = {"150-650": (0, 5), "650-1.6k": (5, 8), "1.6-3.8k": (8, 11), "3.8-9k": (11, 14)}


def bands_of(x):
    """Power in each band, one row per 2 ms."""
    n, hop = 1024, 96
    f, t, Z = signal.stft(x, SR, nperseg=256, noverlap=256 - hop, nfft=n, boundary="zeros", padded=True)
    p = np.abs(Z) ** 2
    return np.stack([p[(f >= a) & (f < b)].sum(axis=0) if ((f >= a) & (f < b)).any() else np.zeros(p.shape[1]) for a, b in BANDS], axis=1) + 1e-14, hop / SR


def hit_picture(x, t):
    a = int(max(0, (t - 0.12) * SR))
    P, h = bands_of(x[a:int((t + 0.4) * SR)])
    t0 = t - a / SR
    cut = lambda u, v: P[max(0, int(round((t0 + u) / h))):max(1, int(round((t0 + v) / h)))]
    whole = cut(0.0, 0.07).mean(axis=0).sum()
    return np.stack([np.maximum(10 * np.log10(cut(u, v).mean(axis=0) / whole), FLOOR) for u, v in HITS])


def lasting_picture(x, a, z):
    P, h = bands_of(x[int(a * SR):int(z * SR)])
    m = P.mean(axis=0)
    lev = 10 * np.log10(P.sum(axis=1))
    k = max(1, int(0.01 / h))
    lev = lev[:len(lev) // k * k].reshape(-1, k).mean(axis=1)
    return np.concatenate([np.maximum(10 * np.log10(m / m.sum()), FLOOR), [np.std(lev)]])


def cells(kind, side):
    """Which numbers of a picture speak about `side`: colour (a hit's first 70 ms; of what lasts everything) or ring (70 to 280 ms after a hit)."""
    if not is_hit(kind):
        return np.ones(len(BANDS) + 1, dtype=bool) if side == "colour" else None
    c = np.zeros((len(HITS), len(BANDS)), dtype=bool)
    c[slice(1, 4) if side == "colour" else slice(4, 6)] = True
    return c.ravel()


def far(pic, refs, which=None):
    R = np.stack([np.ravel(r) for r in refs])
    p = np.ravel(pic)
    if which is not None:
        R, p = R[:, which], p[which]
    m = np.median(R, axis=0)
    s = np.maximum(1.4826 * np.median(np.abs(R - m), axis=0), SPREAD)
    return float(np.mean(np.minimum(np.abs(p - m) / s, MOST)))


def passes(known):
    return all(sum(a < b for a, b in v) >= 0.8 * len(v) for v in known.values()) and bool(known)


# ---- films

def is_hit(kind):
    return kind.split()[0] in ("pop", "land", "lock", "bail")


def kind_of(r):
    if r["kind"] == "land":
        c = r["cls"]
        return "land flat" if c == "flat" else "land slope" if c in ("bank", "vert") else "land off" if c in ("off", "offbig", "half", "big") else "land up" if c == "up" else None
    if r["kind"] in ("lock", "grind"):
        return r["kind"] + " " + {"pipe": "steel", "coping": "steel"}.get(r["on"], r["on"])
    return r["kind"]


_wav = {}


def film_wav(n):
    if n not in _wav:
        _wav[n] = alib.load(alib.ROOT / H.FILMS[n])
    return _wav[n]


def kinds_of_films():
    L, out = H.labels(), {}
    for i, q in enumerate(L):
        if q.get("far") or q.get("noisy") or q["film"] in H.SQUASHED:
            continue
        o = H.OFFSET.get(q["film"], 0.02)
        r = dict(q, cls=H.film_class(L, i)) if q["kind"] == "land" else q
        k = kind_of(r)
        if k in (None, "catch"):
            continue
        out.setdefault(k, []).append(dict(film=q["film"], t=q["t"] + o, end=q.get("end", 0) + o))
        if q.get("roll") and q["kind"] == "pop" and q["roll"][1] - q["roll"][0] > 0.3:
            out.setdefault("roll", []).append(dict(film=q["film"], t=q["roll"][0] + o, end=q["roll"][1] + o))
    return out


def tail(x, secs=0.5):
    r = np.random.default_rng(5)
    n = int(secs * SR)
    ir = r.standard_normal(n) * 10 ** (-3 * np.arange(n) / n) * 0.02
    ir[0] = 1.0
    return signal.fftconvolve(x, ir)[:len(x)]


SPOIL = {"dull": lambda x: alib.lowpass(alib.lowpass(x, 1500), 1500), "thin": lambda x: alib.highpass(alib.highpass(x, 500), 500), "ringing": tail}


def imitations(kind):
    w = {"pop": "pop", "land": "land", "lock": "trick_grind", "bail": "tumble"}[kind.split()[0]]
    out = []
    for f in sorted((alib.ROOT / "work/audio/synth_test").glob("*_%s.wav" % w)):
        x = alib.load(f)
        out.append(hit_picture(np.concatenate([np.zeros(SR // 5), x, np.zeros(SR // 2)]), 0.2 + H.Sound(np.concatenate([np.zeros(SR // 5), x, np.zeros(SR)])).near(0.2 + len(x) / SR / 2, len(x) / SR / 2) - 0.2))
    return out


def picture(x, kind, t, end):
    """Of a sound in x that is at t (a hit's own blow is looked for within 60 ms)."""
    if is_hit(kind):
        a = max(0.0, t - 1.0)
        y = x[int(a * SR):int((t + 1.5) * SR)]
        return hit_picture(y, H.Sound(y).near(t - a, 0.06))
    d = 0.06 if kind.startswith("grind") else 0.0
    return lasting_picture(x, t + d, end - d / 2)


def films():
    """kind -> [{film, pic, spoiled: {how: pic}}]"""
    out = {}
    for k, ms in kinds_of_films().items():
        for m in ms:
            x = film_wav(m["film"])
            a, z = max(0.0, m["t"] - 1.2), max(m["t"], m["end"]) + 1.6
            y = x[int(a * SR):int(z * SR)]
            e = dict(film=m["film"], pic=picture(y, k, m["t"] - a, m["end"] - a))
            e["spoiled"] = {n: picture(f(y), k, m["t"] - a, m["end"] - a) for n, f in SPOIL.items()}
            out.setdefault(k, []).append(e)
    return out


SIDES = {"colour": ("dull", "thin", "imitation"), "ring": ("ringing",)}


def known_answers(kind, ev, side):
    """how -> [(the film sound's distance from the other films, that of the spoiled one)]"""
    out, w = {}, cells(kind, side)
    im = imitations(kind) if is_hit(kind) and "imitation" in SIDES[side] else []
    for i, e in enumerate(ev):
        ref = [o["pic"] for o in ev if o["film"] != e["film"]]
        if len(ref) < 3 or w is None:
            continue
        d = far(e["pic"], ref, w)
        for n, p in e["spoiled"].items():
            if n in SIDES[side]:
                out.setdefault(n, []).append((d, far(p, ref, w)))
        if im:
            out.setdefault("imitation", []).append((d, far(im[i % len(im)], ref, w)))
    return out


# ---- ours

def our_moments(d):
    """(sound of the run, kind, when, until when) of every sound of ours that is of a kind."""
    for j in sorted(Path(d).glob("*.json")):
        n = j.stem
        w = [Path(d) / ("%s_%s.wav" % (n, s)) for s in ("skate", "place")]
        if n.endswith("_played") or not w[0].exists():
            continue
        y = [alib.load(f) for f in w if f.exists()]
        m = min(map(len, y))
        x = sum(v[:m] for v in y)
        ev = json.load(open(j))["events"]
        for r in H.rows_of_run(H.Sound(x), ev):
            k = kind_of(r) if r["kind"] in ("pop", "land", "lock", "grind") else None
            if k is None:
                continue
            t, end = r["label"], 0.0
            if r["kind"] == "grind":
                e = [q["frame"] / 60.0 for q in ev if q["e"] in ("grind_end", "bail") and q["frame"] / 60.0 > t]
                end = min(e) if e else 0.0
                if end - t < 0.25:
                    continue
            yield x, k, t, end
            if k == "pop" and t > 0.8:
                yield x, "roll", t - 0.6, t - 0.06


def ours(d):
    out = {}
    for x, k, t, end in our_moments(d):
        out.setdefault(k, []).append(dict(t=t, pic=picture(x, k, t, end) if k != "roll" else lasting_picture(x, t, end)))
    return out


def off(mine, theirs, kind):
    """Where it is off, in dB: the middle of ours minus the middle of the films', by groups of bands (and, hits, by stretches of time)."""
    d = np.median(np.stack([np.ravel(e["pic"]) for e in mine]), axis=0) - np.median(np.stack([np.ravel(e["pic"]) for e in theirs]), axis=0)
    if not is_hit(kind):
        return {"colour": {g: round(float(d[a:b].mean()), 1) for g, (a, b) in GROUPS.items()}, "rough": round(float(d[-1]), 1)}
    d = d.reshape(len(HITS), len(BANDS))
    return {"%d..%d ms" % (u * 1000, v * 1000): {g: round(float(d[i, a:b].mean()), 1) for g, (a, b) in GROUPS.items()} for i, (u, v) in enumerate(HITS)}


def compare(F, O, O2=None):
    out = {}
    for k in sorted(set(F) | set(O)):
        f, o = F.get(k, []), O.get(k, [])
        r = dict(films=len(f), sources=len({e["film"] for e in f}), ours=len(o), sides={})
        if len(f) >= LEAST_EVENTS and r["sources"] >= LEAST_FILMS:
            ref = [e["pic"] for e in f]
            for side in SIDES:
                w = cells(k, side)
                if w is None:
                    continue
                kn = known_answers(k, f, side)
                among = [far(e["pic"], q, w) for e in f if len(q := [x["pic"] for x in f if x["film"] != e["film"]]) >= 3]
                r["sides"][side] = dict(known={n: [sum(a < b for a, b in v), len(v)] for n, v in kn.items()}, judged=passes(kn), films_among_themselves=round(float(np.median(among)), 2) if among else None,
                                        ours_from_films=round(float(np.median([far(e["pic"], ref, w) for e in o])), 2) if o else None,
                                        other_from_films=round(float(np.median([far(e["pic"], ref, w) for e in O2[k]])), 2) if O2 and O2.get(k) else None)
            if o:
                r["off"] = off(o, f, k)
            if O2 and O2.get(k):
                r["off_other"] = off(O2[k], f, k)
        out[k] = r
    return out


def show(C):
    L = ["| kind | films (sources) | ours | side | known answers right | judged | films among themselves | ours from the films | the other from the films |", "|---|---|---|---|---|---|---|---|---|"]
    for k, r in C.items():
        if not r["sides"]:
            L.append("| %s | %d (%d) | %d | - | too few | no | | | |" % (k, r["films"], r["sources"], r["ours"]))
        for s, v in r["sides"].items():
            L.append("| %s | %d (%d) | %d | %s | %s | %s | %s | %s | %s |" % (k, r["films"], r["sources"], r["ours"], s, ", ".join("%s %d/%d" % (n, *x) for n, x in v["known"].items()) or "too few", "yes" if v["judged"] else "no",
                                                                             *("" if v[q] is None else v[q] for q in ("films_among_themselves", "ours_from_films", "other_from_films"))))
    for q, t in (("off", "Where ours is off"), ("off_other", "Where the other is off")):
        if any(q in r for r in C.values()):
            L += ["", t + " (dB, middle of it minus middle of the films'):"] + ["- %s: %s" % (k, json.dumps(r[q])) for k, r in C.items() if q in r]
    return "\n".join(L)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("dir")
    a.add_argument("--other")
    a.add_argument("--md")
    a.add_argument("--json")
    a = a.parse_args()
    C = compare(films(), ours(a.dir), ours(a.other) if a.other else None)
    print(show(C))
    if a.md:
        Path(a.md).write_text(show(C) + "\n")
    if a.json:
        json.dump(C, open(a.json, "w"), indent=1)
