"""Small audio toolkit for the sound desk: decode, filter, measure, loop, draw.

Decoding goes through ffmpeg so any container works; nothing here synthesizes sound.
"""
import subprocess
from pathlib import Path
import numpy as np
from scipy import signal

SR = 48000
ROOT = Path(__file__).resolve().parents[2]


# ---------------------------------------------------------------- decode
def probe_sr(path):
    p = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
                        "stream=sample_rate,channels", "-of", "csv=p=0", str(path)], capture_output=True, text=True)
    a = p.stdout.strip().split("\n")[0].split(",")
    return int(a[0]), int(a[1])


def load(path, start=None, dur=None, sr=SR, mono=True, channel=None):
    """Decode to float at sr (soxr VHQ). mono=True averages channels; channel=0/1 picks one."""
    import soxr
    nsr, nch = probe_sr(path)
    cmd = ["ffmpeg", "-v", "error", "-nostdin"]
    if start:
        cmd += ["-ss", f"{start:.6f}"]
    cmd += ["-i", str(path)]
    if dur:
        cmd += ["-t", f"{dur:.6f}"]
    cmd += ["-map", "0:a:0", "-f", "f32le", "-acodec", "pcm_f32le"]
    if nch > 2:
        cmd += ["-ac", "2"]
        nch = 2
    p = subprocess.run(cmd + ["-"], capture_output=True)
    if not p.stdout:
        raise RuntimeError(f"decode failed {path}: {p.stderr[-300:].decode(errors='replace')}")
    x = np.frombuffer(p.stdout, dtype=np.float32).astype(np.float64)
    if nch == 2:
        x = x[: len(x) // 2 * 2].reshape(-1, 2)
        if channel is not None:
            x = x[:, channel]
        elif mono:
            x = x.mean(axis=1)
    elif not mono:
        x = np.stack([x, x], 1)
    if nsr != sr:
        x = soxr.resample(x, nsr, sr, quality="VHQ")
    return x


def to_mono(x, sr=SR):
    """One channel from a recording: the average if both microphones heard the same thing at the same time
    (within 2 samples and correlated), otherwise the louder one. Averaging spaced microphones would comb the transients."""
    if x.ndim == 1:
        return x, "mono"
    a, b = x[:, 0], x[:, 1]
    ea, eb = np.sqrt(np.mean(a * a)) + 1e-12, np.sqrt(np.mean(b * b)) + 1e-12
    m = int(0.0015 * sr)
    ha, hb = np.diff(a), np.diff(b)  # tilt up, so that low hum does not decide
    if len(ha) > 4 * m:
        n = 1 << int(np.ceil(np.log2(2 * len(ha))))
        c = np.fft.irfft(np.fft.rfft(ha, n) * np.conj(np.fft.rfft(hb, n)), n)
        c = np.concatenate([c[-m:], c[: m + 1]]) / (np.sqrt(np.sum(ha * ha) * np.sum(hb * hb)) + 1e-20)
        k = int(np.argmax(np.abs(c)))
        if abs(k - m) <= 2 and c[k] > 0.5:
            return x.mean(axis=1), "average"
    return (a, "left") if ea >= eb else (b, "right")


def duration(path):
    p = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                        str(path)], capture_output=True, text=True)
    try:
        return float(p.stdout.strip())
    except ValueError:
        return 0.0


def has_audio(path):
    p = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries", "stream=codec_name",
                        "-of", "csv=p=0", str(path)], capture_output=True, text=True)
    return bool(p.stdout.strip())


# ---------------------------------------------------------------- filter
def highpass(x, fc, sr=SR, order=4):
    """Zero-phase high-pass, so onsets stay where they are."""
    sos = signal.butter(max(1, order // 2), fc, "highpass", fs=sr, output="sos")
    pad = min(len(x) - 1, int(sr * 0.25))
    return signal.sosfiltfilt(sos, x, axis=0, padlen=max(0, pad)) if len(x) > 32 else x


def lowpass(x, fc, sr=SR, order=4):
    sos = signal.butter(max(1, order // 2), fc, "lowpass", fs=sr, output="sos")
    pad = min(len(x) - 1, int(sr * 0.1))
    return signal.sosfiltfilt(sos, x, axis=0, padlen=max(0, pad)) if len(x) > 32 else x


def shelf(x, fc, db, sr=SR, loop=False):
    """So many dB more over fc (a gentle step, as a tone control makes it). loop: x goes round, and so does what comes out."""
    A, w = 10 ** (db / 40), 2 * np.pi * fc / sr
    c, r = np.cos(w), 2 * np.sqrt(A) * np.sin(w) / np.sqrt(2)
    b = np.array([A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)])
    a = np.array([(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r])
    if loop:
        return signal.lfilter(b / a[0], a / a[0], np.tile(x, 3), axis=0)[len(x):2 * len(x)]
    return signal.lfilter(b / a[0], a / a[0], x, axis=0)


def denoise(x, noise, sr=SR, amount=0.7, floor_db=-12.0):
    """Gentle spectral subtraction with a noise excerpt from the same recording.
    amount is how much of the noise estimate is removed; gain never goes below floor_db."""
    n, hop = 1024, 256
    f, t, X = signal.stft(x, sr, nperseg=n, noverlap=n - hop)
    _, _, N = signal.stft(noise, sr, nperseg=n, noverlap=n - hop)
    np_ = np.median(np.abs(N) ** 2, axis=1, keepdims=True) * 1.44
    P = np.abs(X) ** 2
    g = np.sqrt(np.maximum(1 - amount * np_ / np.maximum(P, 1e-20), 10 ** (floor_db / 10)))
    k = np.ones((3, 3)) / 9.0
    g = signal.convolve2d(g, k, mode="same", boundary="symm")
    _, y = signal.istft(X * g, sr, nperseg=n, noverlap=n - hop)
    return y[: len(x)] if len(y) >= len(x) else np.pad(y, (0, len(x) - len(y)))


# ---------------------------------------------------------------- shape
def fade(x, tin, tout, sr=SR):
    y = np.array(x, dtype=np.float64, copy=True)
    a, b = int(tin * sr), int(tout * sr)
    a, b = min(a, len(y) // 2), min(b, len(y) // 2)
    if a > 0:
        w = 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
        y[:a] = (y[:a].T * w).T
    if b > 0:
        w = 0.5 + 0.5 * np.cos(np.pi * (np.arange(b) + 1) / b)
        y[-b:] = (y[-b:].T * w).T
    return y


def dbfs_peak(x):
    return 20 * np.log10(max(np.max(np.abs(x)), 1e-12))


def rms_db(x):
    return 20 * np.log10(max(np.sqrt(np.mean(np.square(x))), 1e-12))


def peak_norm(x, db=-3.0):
    return x * (10 ** (db / 20) / max(np.max(np.abs(x)), 1e-12))


# ---------------------------------------------------------------- loops
def make_loop(x, xfade=0.5, sr=SR):
    """Seamless loop: the tail is equal-power cross-faded into the head."""
    n = int(xfade * sr)
    assert len(x) > 2 * n
    body, tail = np.array(x[: len(x) - n], copy=True), x[len(x) - n:]
    ph = np.arange(n) / n
    a, b = np.sin(0.5 * np.pi * ph), np.cos(0.5 * np.pi * ph)
    body[:n] = (body[:n].T * a + tail.T * b).T
    return body


def seam_jump(y, sr=SR, win=0.05):
    """Level step (dB) and sample step at the loop seam; max of the two scores, in dB-like units."""
    w = int(win * sr)
    m = y if y.ndim == 1 else y.mean(axis=1)
    a, b = m[-w:], m[:w]
    hops = [m[i:i + w] for i in range(0, len(m) - w, w)]
    lev = np.array([rms_db(h) for h in hops])
    d = np.abs(np.diff(lev))
    step = abs(rms_db(a) - rms_db(b))
    allow = np.percentile(d, 90) if len(d) > 4 else 1.0
    s = abs(m[0] - m[-1])
    typ = np.percentile(np.abs(np.diff(m)), 99.5) + 1e-12
    return max(step - allow, 0.0) + max(20 * np.log10((s + 1e-12) / typ), 0.0)


def periodicity(x, sr=SR, min_lag=0.35, max_frac=0.6):
    """Autocorrelation of a band-envelope representation: how strongly does the sound repeat?
    Returns peak correlation and its lag (s). Near 1 means an audible repeat."""
    hop = int(0.01 * sr)
    n = 1024
    f, t, S = signal.stft(x, sr, nperseg=n, noverlap=n - hop if n > hop else 0)
    P = np.log(np.abs(S) ** 2 + 1e-10)
    edges = np.geomspace(150, 14000, 13)
    B = np.stack([P[(f >= a) & (f < b)].mean(axis=0) for a, b in zip(edges[:-1], edges[1:])])
    B = B - signal.medfilt2d(B, (1, 101)) if B.shape[1] > 150 else B - B.mean(axis=1, keepdims=True)
    B = B - B.mean(axis=1, keepdims=True)
    L = B.shape[1]
    dt = hop / sr if n > hop else t[1] - t[0]
    lo, hi = int(min_lag / dt), int(max_frac * L)
    if hi <= lo + 2:
        return dict(peak=0.0, lag=0.0)
    best, bl = 0.0, 0
    for k in range(lo, hi):
        a, b = B[:, :-k], B[:, k:]
        c = np.sum(a * b) / (np.sqrt(np.sum(a * a) * np.sum(b * b)) + 1e-12)
        if c > best:
            best, bl = c, k
    return dict(peak=float(best), lag=float(bl * dt))


# ---------------------------------------------------------------- measure
def centroid(x, sr=SR):
    f, P = signal.welch(x, sr, nperseg=min(4096, len(x)))
    return float(np.sum(f * P) / (np.sum(P) + 1e-20))


def lufs(x, sr=SR):
    """Integrated loudness (BS.1770). Clips shorter than 0.4 s use one block of their own length."""
    import pyloudnorm as pyln
    n = len(x)
    if n >= int(0.4 * sr) + 1:
        v = pyln.Meter(sr).integrated_loudness(x)
        if np.isfinite(v):
            return float(v)
    b = max(0.01, (n - 1) / sr)
    v = pyln.Meter(sr, block_size=min(b, 0.4)).integrated_loudness(x)
    if not np.isfinite(v):
        v = rms_db(x) - 0.691
    return float(v)


def onset_env(x, sr=SR, hop=96, n=512):
    """High-frequency-weighted spectral flux at 2 ms hop."""
    f, t, S = signal.stft(x, sr, nperseg=n, noverlap=n - hop, boundary=None, padded=False)
    M = np.log1p(200 * np.abs(S) / 1.0)
    w = (f > 150).astype(float)
    d = np.maximum(np.diff(M, axis=1), 0)
    e = (d * w[:, None]).mean(axis=0)
    return t[1:], e


def onsets(x, sr=SR, k=6.0, min_gap=0.05):
    """Transient times (s): flux peaks over k x local median, refined to the steepest level rise."""
    t, e = onset_env(x, sr)
    if len(e) < 5:
        return []
    med = signal.medfilt(e, 201 if len(e) > 201 else (len(e) // 2) * 2 + 1 - 2 if len(e) > 6 else 3)
    thr = med * 1.0 + k * np.median(np.abs(e - np.median(e))) + 0.02
    pk, _ = signal.find_peaks(e, height=thr, distance=max(1, int(min_gap / (t[1] - t[0]))))
    out = []
    ab = np.abs(x)
    for p in pk:
        c = int(t[p] * sr)
        a, b = max(0, c - int(0.012 * sr)), min(len(x), c + int(0.012 * sr))
        seg = ab[a:b]
        if len(seg) < 10:
            continue
        m = seg.max()
        i = int(np.argmax(seg > 0.25 * m))
        out.append((a + i) / sr)
    ded = []
    for o in sorted(out):
        if not ded or o - ded[-1] > min_gap * 0.6:
            ded.append(o)
    return ded


def clip_runs(x, run=3):
    """Number of flat-topped runs: >= run consecutive samples that sit at the file's own ceiling
    and do not move (digital clipping), or ride within 1.5% of full scale (lossy-coded clipping)."""
    m = np.max(np.abs(x)) if len(x) else 0
    if m < 0.05:
        return 0
    ch = [x] if x.ndim == 1 else [x[:, i] for i in range(x.shape[1])]
    total = 0
    for c in ch:
        a = np.abs(c)
        d = np.abs(np.diff(c, prepend=c[:1]))
        flat = (a >= 0.98 * m) & (d < 1e-4 * m)
        if m >= 0.97:
            flat |= (a >= 0.985) & (d < 4e-3) & (a > np.percentile(a, 99.9))
        k = np.diff(np.concatenate([[0], flat.astype(int), [0]]))
        s, e = np.where(k == 1)[0], np.where(k == -1)[0]
        total += int(np.sum((e - s) >= run - 1 + (0 if m >= 0.97 else 1)))
    return total


def bandwidth(x, sr=SR, drop=60):
    """Highest frequency where the long-term spectrum stays within drop dB of its peak."""
    f, P = signal.welch(x, sr, nperseg=min(4096, len(x)))
    d = 10 * np.log10(P + 1e-20)
    d = d - d.max()
    i = np.where(d > -drop)[0]
    return float(f[i[-1]]) if len(i) else 0.0


def condition(x):
    """The state every sound is brought to before a listening model hears it: 14 kHz low-pass, one AAC round trip,
    peak -3 dBFS, so that bandwidth, codec traces and level cannot give the answer away."""
    import tempfile
    import soundfile as sf
    if len(x) < 2400:
        x = np.pad(x, (0, 2400 - len(x)))
    x = lowpass(x - np.mean(x), 14000, order=8)
    x = peak_norm(fade(x, 0.003, 0.003), -3)
    with tempfile.TemporaryDirectory() as t:
        a, b = f"{t}/a.wav", f"{t}/b.m4a"
        sf.write(a, x, SR, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", a, "-c:a", "aac", "-b:a", "128k", b], check=True)
        y = load(b)
    return peak_norm(y[: len(x)], -3)


# ---------------------------------------------------------------- draw
def spectro_png(items, out, cols=4, width=4.2, height=2.1, fmax=16000, dpi=80, title=None, wave=True, dyn=70):
    """items: list of (label, x) or (label, x, marks) where marks are times (s) drawn as ticks."""
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    rows = int(np.ceil(len(items) / cols))
    fig = plt.figure(figsize=(cols * width, rows * height + (0.35 if title else 0)), dpi=dpi)  # the title has a strip of its own
    gs = fig.add_gridspec(rows, cols, hspace=0.55, wspace=0.16, left=0.03, right=0.995, top=1 - 0.62 / (rows * height + 0.35) if title else 0.985, bottom=0.04)
    for i, it in enumerate(items):
        lab, x = it[0], it[1]
        marks = it[2] if len(it) > 2 else []
        sub = gs[i // cols, i % cols].subgridspec(2 if wave else 1, 1, height_ratios=[1, 3] if wave else None, hspace=0.03)
        if wave:
            a = fig.add_subplot(sub[0])
            n = max(1, len(x) // 1200)
            m = len(x) // n * n
            if m:
                xx = x[:m].reshape(-1, n)
                tt = np.arange(xx.shape[0]) * n / SR
                a.fill_between(tt, xx.min(1), xx.max(1), lw=0, color="#234")
            a.set_xlim(0, len(x) / SR)
            mx = max(np.max(np.abs(x)), 1e-4) if len(x) else 1
            a.set_ylim(-mx, mx)
            a.set_xticks([]), a.set_yticks([])
            a.set_title(lab, fontsize=6.5, pad=2, loc="left")
            for k in marks:
                a.axvline(k, color="r", lw=0.5)
        b = fig.add_subplot(sub[-1])
        nper = 512 if len(x) / SR < 1.5 else 1024
        hop = max(32, int(len(x) / 900)) if len(x) > 2000 else 16
        hop = min(hop, nper)
        if len(x) >= nper:
            f, t, S = signal.stft(x, SR, nperseg=nper, noverlap=nper - hop, boundary=None, padded=False)
            D = 20 * np.log10(np.abs(S) + 1e-8)
            vmax = np.percentile(D, 99.9)
            keep = f <= fmax
            b.imshow(D[keep], origin="lower", aspect="auto", extent=[0, len(x) / SR, 0, fmax / 1000],
                     vmin=vmax - dyn, vmax=vmax, cmap="magma", interpolation="nearest")
        b.tick_params(labelsize=5, length=2, pad=1)
        if not wave:
            b.set_title(lab, fontsize=6.5, pad=2, loc="left")
        for k in marks:
            b.axvline(k, color="c", lw=0.5)
    if title:
        fig.suptitle(title, fontsize=9, x=0.01, ha="left", y=1 - 0.06 / fig.get_figheight(), va="top")
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out)
    plt.close(fig)
