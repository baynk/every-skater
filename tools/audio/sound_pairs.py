#!/usr/bin/env python3
"""Ten-second pairs of sound without music for a critic who reads pictures: ours beside another game's, the order hidden, the key apart.

  .venv/bin/python -I tools/audio/sound_pairs.py make SPEC.json OUT --key KEYDIR/key.json       (processor, a minute; OUT/sNN/A.wav B.wav sheet.jpg table.md what.txt)
  SPEC: {"pairs": [{"id": "s01", "what": "...", "ours": {"wav": W (no music: render_sound.py --bare), "log": NAME.json, "start": S}, "theirs": {"file": F, "start": S}}]}; "secs" 10 unless said

Both sides go the same way (mono, low-passed at 14 kHz, one AAC round trip, no file data; alib.condition) and come out at the same loudness (-23 LUFS, neither over 0.95), so neither bandwidth nor level tells them apart.
sheet.jpg: spectrogram of A over B on the same scale (log frequency, 60 dB), loudness over time, hits marked, energy by band. table.md: the hits of both, found by the same eyes (a rise of 8 dB over the half second
before, within 30 ms), and numbers. Nothing in OUT says which is ours. Our game's own log (what was done when, on what ground, with how many of its sounds the eyes found) is written beside the key only: for the checker.
"""
import argparse, hashlib, json, os, random, sys
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import hit_levels as H

SR = alib.SR
SECS = 10.0
TO, TOP = -23.0, 0.95
BANDS = [("under 150", 20, 150), ("150-400", 150, 400), ("400-1k", 400, 1000), ("1k-2.5k", 1000, 2500), ("2.5k-6k", 2500, 6000), ("6k-14k", 6000, 14000)]
BRIGHT = 1800.0                                   # Hz: a hit whose first 30 ms have their middle over it is bright
RISE, GAP = 8.0, 0.12
LOGGED = ("pop", "land", "lock", "catch", "bail", "grind_end")


# ---- the two sides

def to(path, start, secs, before=0.6):
    """(what is in the clip, what was before it: the bed of its first hits)"""
    before = min(before, start)
    x = alib.load(path, start=(start - before) or None, dur=secs + before + 1.0)
    n, b = int(secs * SR), int(before * SR)
    x = np.concatenate([x, np.zeros(max(0, n + b - len(x)))])[:n + b]
    return x[b:], x[:b]


def equal(a, b):
    """The two (each what is in it, what was before it), conditioned, at one loudness; what is over the top is taken off both. -> [(clip, before)] with the same gain."""
    out = []
    for x, pre in (a, b):
        y = alib.condition(np.concatenate([pre, x]))
        y = y * 10 ** ((TO - alib.lufs(y[len(pre):])) / 20)
        out.append((y[len(pre):], y[:len(pre)]))
    g = min(1.0, TOP / max(np.abs(y).max() for y, _ in out))
    return [(y * g, p * g) for y, p in out]


def hits_of(x, pre=None):
    """[{t, rise, bright, ring, level}] of the sounds that stand out of what was before them (`pre`: what was before the first of it)."""
    k0 = 0 if pre is None else len(pre)
    if k0:
        x = np.concatenate([pre, x])
    s = H.Sound(x)
    e = s.e
    n = lambda q: max(1, int(q / H.HOP))
    out, last = [], -10 ** 9
    for i in range(n(0.35), len(e) - n(0.04)):
        bed = np.median(e[max(0, i - n(0.5)):i - n(0.03)])
        rise = e[i:i + n(0.03)].max() - bed
        if rise < RISE or e[i] - e[i - 1] < 1.5 or i - last < n(GAP):
            continue
        last = i
        t = s.near(i * H.HOP + H.WIN / 2, 0.02)
        if t < k0 / SR:
            continue
        k = int(t * SR)
        w = x[k:k + int(0.03 * SR)]
        S = np.abs(np.fft.rfft(w * np.hanning(len(w)), 4096)) ** 2 + 1e-18
        f = np.fft.rfftfreq(4096, 1 / SR)
        c = float((S * f).sum() / S.sum())
        peak = e[max(0, i - 1):i + n(0.06)].max()
        late = np.nonzero(e[i:i + n(0.5)] < peak - 12)[0]
        out.append(dict(t=round(float(t), 3), rise=round(float(rise), 1), bright=c > BRIGHT, ring=round(float(len(e[i:i + n(0.5)]) if not len(late) else late[0]) * H.HOP, 2), level=round(float(peak), 1)))
    for h in out:
        h["t"] = round(h["t"] - k0 / SR, 3)
    return out


def shares(x):
    S = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    tot = {n: float(S[(f >= a) & (f < b)].sum()) for n, a, b in BANDS}
    z = sum(tot.values()) or 1.0
    return {n: v / z for n, v in tot.items()}


def numbers(x):
    e = H.Sound(x).e
    e = e[np.isfinite(e)]
    r = np.sqrt(np.mean(x ** 2)) + 1e-12
    return dict(lufs=round(alib.lufs(x), 1), range=round(float(np.percentile(e, 95) - np.percentile(e, 10)), 1), crest=round(float(20 * np.log10(np.abs(x).max() / r)), 1))


# ---- what a critic gets

def table(sides, pres):
    L = ["Numbers (same eyes for both; nothing about who they are)", "", "| | A | B |", "|---|---|---|"]
    N = {s: numbers(x) for s, x in sides.items()}
    H_ = {s: hits_of(x, pres[s]) for s, x in sides.items()}
    for k, w in (("lufs", "loudness, LUFS"), ("range", "range of level, dB (95th less 10th percentile)"), ("crest", "crest, dB")):
        L.append("| %s | %s | %s |" % (w, N["A"][k], N["B"][k]))
    L.append("| hits that stand out | %d | %d |" % (len(H_["A"]), len(H_["B"])))
    L.append("| bright ones | %d | %d |" % tuple(sum(h["bright"] for h in H_[s]) for s in "AB"))
    L.append("| how far the middle hit rises, dB | %s | %s |" % tuple(round(float(np.median([h["rise"] for h in H_[s]])), 1) if H_[s] else "-" for s in "AB"))
    S = {s: shares(x) for s, x in sides.items()}
    L += ["", "Share of the energy by band", "", "| Hz | A | B |", "|---|---|---|"] + ["| %s | %.1f %% | %.1f %% |" % (n, 100 * S["A"][n], 100 * S["B"][n]) for n, _, _ in BANDS]
    for s in "AB":
        L += ["", "Hits of %s" % s, "", "| t, s | rise, dB | first 30 ms | rings for, s |", "|---|---|---|---|"] + ["| %.2f | %.0f | %s | %.2f |" % (h["t"], h["rise"], "bright" if h["bright"] else "dull", h["ring"]) for h in H_[s]]
    return "\n".join(L) + "\n", H_


def sheet(sides, H_, out):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from scipy import signal
    fig, ax = plt.subplots(5, 1, figsize=(17, 15), gridspec_kw=dict(height_ratios=[3, 3, 1.2, 1.2, 1.2]))
    S, ref, secs = {}, 0.0, len(sides["A"]) / SR
    for s in "AB":
        f, t, Z = signal.stft(sides[s], SR, nperseg=2048, noverlap=1536, boundary="zeros")
        S[s] = (f, t, np.abs(Z) + 1e-9)
        ref = max(ref, float(S[s][2].max()))
    for k, s in enumerate("AB"):
        f, t, Z = S[s]
        ax[k].pcolormesh(t, f[1:], 20 * np.log10(Z[1:] / ref), vmin=-60, vmax=0, cmap="magma", shading="auto")
        ax[k].set_yscale("log")
        ax[k].set_ylim(60, 14000)
        ax[k].set_xlim(0, secs)
        ax[k].set_ylabel(s + "   Hz", fontsize=14)
        for h in H_[s]:
            ax[k].axvline(h["t"], color="c" if h["bright"] else "w", lw=0.6, ymax=0.06)
        ax[k].set_xticks(range(0, int(secs) + 1))
    for k, s in enumerate("AB"):
        e = H.Sound(sides[s]).e
        tt = np.arange(len(e)) * H.HOP
        ax[2 + k].plot(tt, e, lw=0.8)
        ax[2 + k].set_ylim(-70, -5)
        ax[2 + k].set_xlim(0, secs)
        ax[2 + k].set_ylabel(s + " dB")
        ax[2 + k].grid(True)
        for h in H_[s]:
            ax[2 + k].axvline(h["t"], color="r", lw=0.5)
    x = np.arange(len(BANDS))
    for k, s in enumerate("AB"):
        v = shares(sides[s])
        ax[4].bar(x + (k - 0.5) * 0.35, [100 * v[n] for n, _, _ in BANDS], 0.35, label=s)
    ax[4].set_xticks(x, [n for n, _, _ in BANDS])
    ax[4].legend()
    ax[4].set_ylabel("% of energy")
    plt.tight_layout()
    fig.savefig(out, dpi=70)
    plt.close(fig)


def our_log(log, start, secs, hits, kept=("pop", "flip", "catch", "grab", "land", "lock", "grind_on", "grind_end", "push", "pump", "manual", "manual_end", "bail", "respawn", "brush", "knock", "stumble", "wall", "wall_end", "slide", "revert", "drop_in", "hop", "step", "bump")):
    """Our own log of the ten seconds: [(t, words)], and how many of its sounds (pop, land, lock, catch, bail, grind_end) the eyes found within 80 ms."""
    ev = [e for e in json.load(open(log))["events"]]
    rows, found, want, last = [], 0, 0, None
    for e in ev:
        t = e["frame"] / 60.0 - start
        if not 0.0 <= t < secs:
            continue
        if e["e"] == "_":
            if e.get("surf") != last:
                rows.append((t, "ground: %s" % e.get("surf")))
                last = e.get("surf")
            continue
        if e["e"] not in kept:
            continue
        w = "%s" % e["e"]
        for k in ("id", "kind", "type", "surf", "impact", "air", "why", "pow", "vert"):
            if k in e and e[k] not in ("", None, False):
                w += " %s %s" % (k, round(e[k], 2) if isinstance(e[k], float) else e[k])
        if e["e"] in LOGGED and not (e["e"] == "catch"):
            want += 1
            ok = any(abs(h["t"] - t) < 0.08 for h in hits)
            found += ok
            w += "   (hit in the picture: %s)" % ("yes" if ok else "no")
        rows.append((t, w))
    rows.sort(key=lambda r: r[0])
    return rows, found, want


# ---- making

def make(spec, out, key, salt=None):
    spec = json.load(open(spec))
    out, key = Path(out), Path(key)
    salt = salt or os.urandom(8).hex()
    key.parent.mkdir(parents=True, exist_ok=True)
    K = {}
    for p in spec["pairs"]:
        secs = float(p.get("secs", SECS))
        ours, theirs = to(p["ours"]["wav"], float(p["ours"]["start"]), secs), to(p["theirs"]["file"], float(p["theirs"]["start"]), secs)
        rng = random.Random(hashlib.sha256((salt + p["id"]).encode()).hexdigest())
        first = rng.random() < 0.5
        a, b = equal(*((ours, theirs) if first else (theirs, ours)))
        sides, pres = {"A": a[0], "B": b[0]}, {"A": a[1], "B": b[1]}
        d = out / p["id"]
        d.mkdir(parents=True, exist_ok=True)
        for s, x in sides.items():
            sf.write(d / (s + ".wav"), x, SR, subtype="PCM_16")
        txt, H_ = table(sides, pres)
        (d / "table.md").write_text(txt)
        (d / "what.txt").write_text(p.get("what", "") + "\n")
        sheet(sides, H_, d / "sheet.jpg")
        side = "A" if first else "B"
        rows, found, want = our_log(p["ours"]["log"], float(p["ours"]["start"]), secs, H_[side]) if p["ours"].get("log") else ([], 0, 0)
        K[p["id"]] = dict(ours=side, what=p.get("what", ""), our_source=p["ours"], their_source=p["theirs"], found=[found, want])
        (key.parent / ("log_%s.md" % p["id"])).write_text("Ours is %s (%s)\n\n" % (side, p.get("what", "")) + "\n".join("%6.2f  %s" % r for r in rows) + "\n\nOf %d pops, landings, locks, bails and ends of grinds the eyes found a hit within 80 ms of %d.\n" % (want, found))
        print(p["id"], p.get("what", ""), "ours", "?" if False else "hidden", "hits", {s: len(h) for s, h in H_.items()}, "log", "%d/%d" % (found, want), flush=True)
    json.dump(dict(salt=salt, pairs=K), open(key, "w"), indent=1)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", choices=["make"])
    a.add_argument("spec")
    a.add_argument("out")
    a.add_argument("--key", required=True)
    a.add_argument("--salt")                         # (the salt of a key: the same order again)
    a = a.parse_args()
    make(a.spec, a.out, a.key, a.salt)
