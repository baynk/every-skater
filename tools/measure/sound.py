#!/usr/bin/env python3
"""Sound of the THPS clips against the events read by eye (tools/measure/events.csv).

  sound.py [--out work/measure_games/sound.json]

For each clip: decode to mono 48 kHz, 20 ms frames (hop 5 ms), power in five bands.
 1. Event peaks: highest 20 ms level within -2..+4 picture frames of the event, minus the bed
    (median level of the second around it, the 0.15 s next to the event left out).
 2. Control: the same number at random times inside the same play segments (what the music alone
    gives), so an effect is only called audible when it is clearly above the control.
 3. Roll: level while airborne minus level while rolling just before and after, same music.
 4. Whole-clip loudness (EBU R128) by ffmpeg.
Nobody listened; this is arithmetic on a mix of music and effects.
"""
import argparse
import json
import os
import re
import subprocess
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
CL = os.path.join(ROOT, "refs", "clips", "games")
FR = os.path.join(ROOT, "work", "measure_games", "frames")
SR = 48000
BANDS = {"full": (40, 16000), "low 60-250": (60, 250), "mid 250-2k": (250, 2000), "2-8k": (2000, 8000), "8-16k": (8000, 16000)}


def decode(path):
    p = subprocess.run(["ffmpeg", "-v", "error", "-threads", "2", "-i", path, "-vn", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True)
    return np.frombuffer(p.stdout, np.float32)


def audio_start(path):
    """start_time of audio and video, so picture times and sound times share one clock"""
    o = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,start_time", "-of", "json", path], capture_output=True, text=True).stdout
    d = {s["codec_type"]: float(s.get("start_time", 0)) for s in json.loads(o)["streams"]}
    return d.get("audio", 0.0), d.get("video", 0.0)


def stft_bands(x, n=960, hop=240):
    w = np.hanning(n)
    f = np.fft.rfftfreq(n, 1 / SR)
    k = 1 + (len(x) - n) // hop
    out = {b: np.zeros(k) for b in BANDS}
    for i in range(k):
        S = np.abs(np.fft.rfft(x[i * hop:i * hop + n] * w)) ** 2
        for b, (lo, hi) in BANDS.items():
            out[b][i] = S[(f >= lo) & (f < hi)].sum()
    t = (np.arange(k) * hop + n / 2) / SR
    return t, {b: 10 * np.log10(v + 1e-9) for b, v in out.items()}


def loudness(path):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-threads", "2", "-i", path, "-vn", "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True)
    s = p.stderr
    g = lambda pat: float(re.findall(pat, s)[-1])
    return dict(I=g(r"I:\s+(-?[\d.]+) LUFS"), LRA=g(r"LRA:\s+(-?[\d.]+) LU"), peak=g(r"Peak:\s+(-?[\d.]+) dBFS"))


def load_pts(clip):
    return {int(a): float(b) for a, b in (l.strip().split(",") for l in open(os.path.join(FR, clip, "pts.csv")))}


def tf(pts, x):
    a = int(np.floor(x))
    if a + 1 not in pts:
        return pts[a]
    return pts[a] + (x - a) * (pts[a + 1] - pts[a])


def events():
    ev = []
    for l in open(os.path.join(HERE, "events.csv")):
        l = l.strip()
        if not l or l.startswith("#") or l.startswith("id|"):
            continue
        p = l.split("|")
        marks = {k: float(v) for k, v in (m.split("=") for m in p[4].split())}
        ev.append(dict(id=p[0], clip=p[1], kind=p[2], label=p[3], marks=marks))
    return ev


def peak_over_bed(t, L, t0, pre=0.035, post=0.07):
    m = (t >= t0 - pre) & (t <= t0 + post)
    bed = (np.abs(t - t0) <= 1.0) & (np.abs(t - t0) > 0.15)
    if m.sum() == 0 or bed.sum() < 50:
        return np.nan
    return L[m].max() - np.median(L[bed])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "sound.json"))
    a = ap.parse_args()
    clips = ["thps34-pc-a", "thps34-pc-b", "thps34-pc-c", "thps12-pc-a", "thps12-pc-b"]
    seg = {}
    for l in open(os.path.join(HERE, "segments.csv")):
        if l.startswith("#") or l.startswith("clip"):
            continue
        c, x, y = l.strip().split(",")[:3]
        seg.setdefault(c, []).append((int(x), int(y)))
    EV = events()
    res = {"clips": {}, "events": {}, "roll": {}}
    rows = {"pop": [], "landing": [], "grind contact": [], "control": []}
    roll = []
    rng = np.random.default_rng(1)
    for c in clips:
        path = os.path.join(CL, c + ".mp4")
        x = decode(path)
        sa, sv = audio_start(path)
        t, L = stft_bands(x)
        t = t + sa - sv
        pts = load_pts(c)
        res["clips"][c] = dict(loudness(path), audio_start=sa, video_start=sv)
        for e in EV:
            if e["clip"] != c:
                continue
            mk = e["marks"]
            for kind, key in (("pop", "leave"), ("landing", "td"), ("grind contact", "snap")):
                if key in mk and not (kind == "pop" and e["kind"] in ("vert", "manual_exit")) and not (kind == "pop" and e["kind"] == "landing"):
                    t0 = tf(pts, mk[key])
                    if kind == "pop" and "rise" in mk:
                        t0 = tf(pts, mk["rise"])          # the pop is heard at the start of the rise
                    rows[kind].append((e["id"], {b: peak_over_bed(t, L[b], t0, 0.035, 0.09) for b in BANDS}))
            if e["kind"] == "vert" and "td" in mk:
                t0, t1 = tf(pts, mk["leave"]), tf(pts, mk["td"])
                air = (t > t0 + 0.15) & (t < t1 - 0.10)
                gnd = ((t > t0 - 0.6) & (t < t0 - 0.05)) | ((t > t1 + 0.15) & (t < t1 + 0.7))
                roll.append((e["id"], {b: float(np.median(L[b][gnd]) - np.median(L[b][air])) for b in BANDS}))
        for x0, y0 in seg[c]:
            for _ in range(int((y0 - x0) / 60 * 1.5)):
                t0 = pts[int(rng.integers(x0 + 70, y0 - 70))]
                rows["control"].append((c, {b: peak_over_bed(t, L[b], t0, 0.035, 0.09) for b in BANDS}))
    for k, v in rows.items():
        d = {}
        for b in BANDS:
            z = np.array([r[1][b] for r in v])
            z = z[np.isfinite(z)]
            d[b] = dict(mean=float(z.mean()), sd=float(z.std()), p10=float(np.percentile(z, 10)), p90=float(np.percentile(z, 90)), n=int(len(z)))
        res["events"][k] = d
        print(k, "n", len(v), {b: f"{d[b]['mean']:.1f}+-{d[b]['sd']:.1f}" for b in BANDS})
    d = {}
    for b in BANDS:
        z = np.array([r[1][b] for r in roll])
        d[b] = dict(mean=float(z.mean()), sd=float(z.std()), se=float(z.std() / np.sqrt(len(z))), n=int(len(z)), positive=int((z > 0).sum()))
    res["roll"] = d
    print("rolling minus airborne (dB)", {b: f"{d[b]['mean']:.1f}+-{d[b]['se']:.1f} ({d[b]['positive']}/{d[b]['n']} positive)" for b in BANDS})
    for c in clips:
        print(c, res["clips"][c])
    res["rows"] = {k: [(i, {b: float(x) for b, x in d.items()}) for i, d in v] for k, v in rows.items() if k != "control"}
    res["roll_rows"] = roll
    json.dump(res, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
