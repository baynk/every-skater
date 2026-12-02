#!/usr/bin/env python3
"""How full ten seconds of sound are: ours beside the games and beside films of real skating. Numbers only; every stretch is measured by itself, whatever its loudness.

  .venv/bin/python -I tools/audio/fullness.py [--ours DIR|FILE ...] [--before DIR|FILE ...] [--norefs] [--secs 10] [--every 10] [--json OUT.json]
        DIR of sound_only.sh --whole (NAME.wav without NAME_skate and so on), or sound or film files

  lufs    integrated loudness                       fill    share of the cells (third of an octave, 31 Hz to 12.5 kHz, by 100 ms) that are within 30 dB of the stretch's
  range   95th minus 10th percentile of the                 own loudness: a spectrogram with dark gaps has few of them
          level (K-weighted, 10 ms windows), dB     bands   octaves 63 Hz to 8 kHz against the whole, dB
  hole    the middle minus the 5th percentile, dB   hits    sharp rises (8 dB in 15 ms, 1 to 8 kHz) a second
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from mix_check import HOP, envelope

SR = alib.SR
OCT = [63, 125, 250, 500, 1000, 2000, 4000, 8000]
THIRDS = 1000.0 * 2.0 ** (np.arange(-15, 12) / 3.0)
NEAR = 30.0
REFS = {
    "games": [("games/thps34-pc-a.mp4", 20, 140), ("games/thps34-pc-b.mp4", 30, 140), ("games/thps34-pc-c.mp4", 30, 140), ("games/thps12-pc-a.mp4", 40, 140), ("games/thps12-pc-b.mp4", 40, 140)],
    "films with music": [("real/prod-me-myself-and-i-360p.mp4", 60, 180), ("real/commons-fredrik-andersson.webm", 20, 110), ("real/commons-paris-montage.webm", 20, 150)],
    "raw tapes": [("real/raw-element-spain-2008.mp4", 0, 190), ("real/raw-hi8-late90s-a.mp4", 0, 230), ("real/raw-hi8-late90s-b.mp4", 0, 230), ("real/raw-mayhem-2021.mp4", 30, 190)],
}


def power(x):
    return 10.0 * np.log10(np.mean(x * x) + 1e-14)


def measure(x):
    e = envelope(x)
    p = np.percentile(e, [5, 10, 50, 95])
    f, _, s = signal.stft(x, SR, nperseg=4800, noverlap=2400, boundary=None, padded=False)
    pw = np.abs(s) ** 2 * 2.0
    loud = alib.lufs(x)
    cells = []
    for c in THIRDS:
        k = (f >= c / 2 ** (1 / 6)) & (f < c * 2 ** (1 / 6))
        if k.any():
            cells.append(10.0 * np.log10(pw[k].sum(axis=0) + 1e-14))
    cells = np.array(cells)
    whole = power(x)
    bands = []
    for c in OCT:
        k = (f >= c / 2 ** 0.5) & (f < c * 2 ** 0.5)
        bands.append(round(float(10.0 * np.log10(pw[k].sum(axis=0).mean() + 1e-14) - whole), 2))
    sos = signal.butter(4, [1000, 8000], "band", fs=SR, output="sos")
    h = int(0.005 * SR)
    b = signal.sosfilt(sos, x) ** 2
    b = 10.0 * np.log10(b[:len(b) // h * h].reshape(-1, h).mean(axis=1) + 1e-14)
    hits, last = 0, -99
    for i in range(14, len(b) - 1):
        if i - last >= 16 and b[i] - np.median(b[i - 14:i - 2]) >= 8.0 and b[i] - b[i - 3] >= 8.0:
            hits, last = hits + 1, i
    return dict(lufs=round(float(loud), 2), fill=float(np.mean(cells > loud - NEAR)), range=float(p[3] - p[1]), hole=float(p[2] - p[0]), bands=bands, hits=hits / (len(x) / SR))


def windows(x, secs=10.0, every=10.0, start=1.0):
    n, t = int(secs * SR), start
    while int(t * SR) + n <= len(x):
        yield t, x[int(t * SR):int(t * SR) + n]
        t += every


def files(of):
    out = []
    for a in of:
        p = Path(a)
        if p.is_dir():
            out += [f for f in sorted(p.glob("*.wav")) + sorted(p.glob("*.flac")) if not f.stem.rsplit("_", 1)[-1] in ("skate", "place", "music", "in", "out")]
        else:
            out.append(p)
    return out


def rows_of(paths, secs, every):
    rows = []
    for p in paths:
        x = alib.load(p)
        for t, y in windows(x, secs, every):
            rows.append(dict(clip=p.stem, t=t, **measure(y)))
    return rows


def ref_rows(secs, every):
    out = {}
    for side, of in REFS.items():
        out[side] = []
        for name, a, b in of:
            x = alib.load(alib.ROOT / "refs/clips" / name, start=a, dur=b - a)
            for t, y in windows(x, secs, every, 0.0):
                out[side].append(dict(clip=name, t=a + t, **measure(y)))
    return out


def table(groups):
    lines = ["| | n | LUFS | fill | range | hole | hits/s | " + " | ".join("%d" % c if c < 1000 else "%dk" % (c // 1000) for c in OCT) + " |", "|---|---|---|---|---|---|---|" + "---|" * len(OCT)]
    for g, rows in groups.items():
        if not rows:
            continue
        m = lambda k: np.median([r[k] for r in rows])
        lines.append("| %s | %d | %.1f | %.2f | %.1f | %.1f | %.1f | %s |" % (g, len(rows), m("lufs"), m("fill"), m("range"), m("hole"), m("hits"), " | ".join("%.1f" % np.median([r["bands"][i] for r in rows]) for i in range(len(OCT)))))
    return "\n".join(lines)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--ours", nargs="*", default=[])
    a.add_argument("--before", nargs="*", default=[])
    a.add_argument("--norefs", action="store_true")
    a.add_argument("--secs", type=float, default=10.0)
    a.add_argument("--every", type=float, default=10.0)
    a.add_argument("--json")
    a = a.parse_args()
    groups = {}
    if a.ours:
        groups["ours"] = rows_of(files(a.ours), a.secs, a.every)
    if a.before:
        groups["ours before"] = rows_of(files(a.before), a.secs, a.every)
    if not a.norefs:
        groups.update(ref_rows(a.secs, a.every))
    print(table(groups))
    if a.json:
        json.dump(groups, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
