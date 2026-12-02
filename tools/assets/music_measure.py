#!/usr/bin/env python3
"""Measure auditioned tracks: loudness, dynamics, tempo, plus a local listening model (LAION CLAP) for feel.

usage: music_measure.py META.json DIR OUT.json [--noclap] [--only id,id]
  META.json: list of dicts with track_id/artist/title/licence ...; audio is DIR/<track_id>/a.*
  Results are appended to OUT.json per track so a killed run can continue.

Loudness: ffmpeg ebur128 (integrated LUFS, LRA, true peak).  Dynamics: PLR = true peak - LUFS, and DR = 20th-percentile
crest of 3 s blocks.  Tempo: librosa beat tracker on the percussive part, plus a tempogram confidence (pulse clarity).
CLAP: work/models/larger_clap_general (downloaded by the audio session), 10 s windows every 20 s, text prompts below;
scores are softmax within each prompt group averaged over windows.  Nothing leaves this machine.
"""
import argparse, glob, json, os, re, subprocess, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT + "/tools/audio")

GROUPS = {
    "style": ["indie rock song with electric guitars", "garage rock", "post-punk with driving bass guitar", "hardcore punk", "pop punk",
              "jazz funk with live drums", "soul music with a horn section", "instrumental hip hop beat, dusty sample", "rap music with vocals",
              "acoustic folk guitar", "ambient drone", "electronic dance music", "heavy metal", "blues", "reggae or ska", "bossa nova lounge",
              "sad slow piano or guitar piece", "surf rock", "big band swing", "elevator stock music"],
    "drums": ["acoustic drum kit played by a live drummer", "programmed electronic drum machine", "no drums at all"],
    "voice": ["male singing voice", "female singing voice", "shouted or screamed vocals", "rapping", "instrumental music without vocals", "spoken voice"],
    "quality": ["a well recorded, well mixed studio recording", "a lo-fi home recording", "a live concert recording with crowd noise", "a distorted, badly recorded demo"],
    "mood": ["energetic and driving", "laid back and groovy", "melancholic and sad", "angry and aggressive", "happy and bright", "dark and tense"],
}


def ff(path):
    r = subprocess.run(["/opt/homebrew/bin/ffmpeg", "-hide_banner", "-nostats", "-i", path, "-filter_complex", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True)
    t = r.stderr
    s = t[t.rfind("Summary:"):]
    g = lambda pat: float(re.search(pat, s).group(1)) if re.search(pat, s) else None
    return dict(lufs=g(r"I:\s+(-?[\d.]+) LUFS"), lra=g(r"LRA:\s+(-?[\d.]+) LU"), true_peak=g(r"Peak:\s+(-?[\d.]+) dBFS"))


def probe(path):
    r = subprocess.run(["/opt/homebrew/bin/ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries", "stream=codec_name,sample_rate,channels,bit_rate:format=duration,bit_rate", "-of", "json", path], capture_output=True, text=True)
    j = json.loads(r.stdout or "{}")
    s = (j.get("streams") or [{}])[0]; f = j.get("format", {})
    return dict(codec=s.get("codec_name"), sr=int(s.get("sample_rate", 0)), ch=s.get("channels"), kbps=round(int(s.get("bit_rate") or f.get("bit_rate") or 0) / 1000), dur=round(float(f.get("duration", 0)), 1))


def decode(path, sr=44100, ch=1):
    r = subprocess.run(["/opt/homebrew/bin/ffmpeg", "-v", "error", "-i", path, "-vn", "-ac", str(ch), "-ar", str(sr), "-f", "f32le", "-"], capture_output=True)
    x = np.frombuffer(r.stdout, np.float32)
    return x.reshape(-1, ch) if ch > 1 else x


def dynamics(st):
    """st: (n,2) at 44100.  crest per 3 s block, stereo width, spectral balance."""
    n = 44100 * 3
    m = st.mean(1)
    cr = []
    for i in range(0, len(m) - n, n):
        b = m[i:i + n]; rms = np.sqrt((b ** 2).mean())
        if rms > 1e-3: cr.append(20 * np.log10(np.abs(b).max() / rms))
    side = st[:, 0] - st[:, 1]; mid = st.sum(1)
    width = float(np.sqrt((side ** 2).mean()) / (np.sqrt((mid ** 2).mean()) + 1e-9))
    clip = float((np.abs(st) > 0.999).mean())
    return dict(crest_med=round(float(np.median(cr)), 1) if cr else None, width=round(width, 3), clip_ppm=round(clip * 1e6))


def spectrum(m):
    import librosa
    S = np.abs(librosa.stft(m[: 44100 * 240], n_fft=4096, hop_length=4096)) ** 2
    f = librosa.fft_frequencies(sr=44100, n_fft=4096)
    tot = S.sum() + 1e-12
    b = lambda a, c: round(10 * np.log10(S[(f >= a) & (f < c)].sum() / tot + 1e-9), 1)
    cum = np.cumsum(S.mean(1)); ro = f[np.searchsorted(cum, 0.9995 * cum[-1])]
    return dict(low_db=b(20, 120), lowmid_db=b(120, 500), mid_db=b(500, 2500), high_db=b(2500, 8000), air_db=b(8000, 20000), rolloff_hz=int(ro))


def tempo(m):
    import librosa
    y = m[:: 2].astype(np.float32); sr = 22050
    y = y[: sr * 240]
    o = librosa.onset.onset_strength(y=y, sr=sr, aggregate=np.median)
    t, beats = librosa.beat.beat_track(onset_envelope=o, sr=sr, trim=False)
    t = float(np.atleast_1d(t)[0])
    bt = librosa.frames_to_time(beats, sr=sr)
    ibi = np.diff(bt)
    steady = float(np.std(ibi) / np.mean(ibi)) if len(ibi) > 8 else None
    tg = librosa.feature.tempogram(onset_envelope=o, sr=sr).mean(1)
    clarity = float(tg[8:].max())
    return dict(tempo=round(t, 1), beat_cv=round(steady, 3) if steady is not None else None, pulse=round(clarity, 2))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("meta"); ap.add_argument("dir"); ap.add_argument("out")
    ap.add_argument("--noclap", action="store_true"); ap.add_argument("--only", default="")
    a = ap.parse_args()
    meta = {str(e["track_id"]): e for e in json.load(open(a.meta))}
    res = json.load(open(a.out)) if os.path.exists(a.out) else {}
    ids = a.only.split(",") if a.only else list(meta)
    clap = None
    for tid in ids:
        g = [p for p in glob.glob(f"{a.dir}/{tid}/a.*") if not p.endswith(".part")]
        if not g: continue
        r = res.get(tid, {})
        if r.get("done") and (a.noclap or "clap" in r): continue
        p = g[0]
        try:
            if not r.get("done"):
                r.update(probe(p)); r.update(ff(p))
                st = decode(p, 44100, 2)
                r.update(dynamics(st)); m = st.mean(1)
                r.update(spectrum(m)); r.update(tempo(m))
                r["plr"] = round(r["true_peak"] - r["lufs"], 1) if r.get("lufs") is not None and r.get("true_peak") is not None else None
                r["done"] = True
            if not a.noclap and "clap" not in r:
                if clap is None:
                    from models import Clap
                    clap = Clap("larger_clap_general", dev="cpu")
                    txt = {k: clap.text(v) for k, v in GROUPS.items()}
                x = decode(p, 48000, 1)
                n = 48000 * 10
                w = [x[i:i + n] for i in range(48000 * 5, max(48000 * 6, len(x) - n), 48000 * 20)][:14] or [x[:n]]
                E = clap.audio(w)
                E = E / np.linalg.norm(E, axis=1, keepdims=True)
                r["clap"] = {}
                for k, T in txt.items():
                    T = T / np.linalg.norm(T, axis=1, keepdims=True)
                    L = E @ T.T * 30
                    P = np.exp(L - L.max(1, keepdims=True)); P /= P.sum(1, keepdims=True)
                    r["clap"][k] = [round(float(v), 3) for v in P.mean(0)]
            e = meta[tid]
            r["artist"], r["title"] = e.get("artist"), e.get("title")
            res[tid] = r
            json.dump(res, open(a.out + ".tmp", "w"), default=float); os.replace(a.out + ".tmp", a.out)
            print(tid, r["artist"], "-", r["title"], "| %.0fs %.1f LUFS LRA %s PLR %s crest %s bpm %.0f" % (r["dur"], r["lufs"], r["lra"], r["plr"], r["crest_med"], r["tempo"]), flush=True)
        except Exception as ex:
            print("FAIL", tid, repr(ex)[:200], flush=True)


if __name__ == "__main__":
    main()
