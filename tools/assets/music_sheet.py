#!/usr/bin/env python3
"""One picture per track so a person can see structure, dynamics and bandwidth without playing it.  usage: music_sheet.py OUT.jpg [slug ...]
Each row: waveform (peak and RMS), mel spectrogram 30 Hz to 16 kHz, beat grid ticks, short-term loudness line with the integrated value.  Numbers come from assets_src/music/<slug>/manifest.json."""
import glob, json, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); M = ROOT + "/assets_src/music/"
out, want = sys.argv[1], sys.argv[2:]
F = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 12)
SR = 32000
slugs = sorted((os.path.basename(os.path.dirname(p)) for p in glob.glob(M + "*/manifest.json")), key=lambda s: json.load(open(M + s + "/manifest.json")).get("order", 99))
slugs = [s for s in slugs if not want or s in want]
W, HW, HS, GAP = 1500, 34, 96, 20
SEC = 330.0      # common time axis, seconds
px = lambda s: int(s / SEC * W)
fmel = lambda n: 700 * (10 ** (n / 2595) - 1); mel = lambda f: 2595 * np.log10(1 + f / 700)
NM = HS; edges = fmel(np.linspace(mel(30), mel(16000), NM + 2))
freqs = np.fft.rfftfreq(2048, 1 / SR)
fb = np.maximum(0, np.minimum((freqs[None] - edges[:-2, None]) / (edges[1:-1] - edges[:-2])[:, None], (edges[2:, None] - freqs[None]) / (edges[2:] - edges[1:-1])[:, None]))
lut = np.array([(int(255 * min(1, 2.0 * t)), int(255 * min(1, max(0, 1.6 * t - .25))), int(255 * max(0, 1.5 * t - .6))) for t in np.linspace(0, 1, 256)], np.uint8)
S = Image.new("RGB", (W, len(slugs) * (HW + HS + GAP + 6)), (12, 12, 14)); dr = ImageDraw.Draw(S)
for i, s in enumerate(slugs):
    m = json.load(open(M + s + "/manifest.json")); f = M + s + "/" + m["file"]
    x = np.frombuffer(subprocess.run(["/opt/homebrew/bin/ffmpeg", "-v", "error", "-i", f, "-vn", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, np.float32)
    y0 = i * (HW + HS + GAP + 6); n = px(len(x) / SR)
    hop = SR * SEC / W
    for k in range(min(n, W)):
        b = x[int(k * hop):int((k + 1) * hop)]
        if len(b) == 0: break
        p, r = float(np.abs(b).max()), float(np.sqrt((b ** 2).mean())); c = y0 + GAP + HW // 2
        dr.line((k, c - p * HW / 2, k, c + p * HW / 2), fill=(60, 110, 160)); dr.line((k, c - r * HW / 2, k, c + r * HW / 2), fill=(150, 205, 255))
    nf = 1 + (len(x) - 2048) // 512; win = np.hanning(2048)
    sp = np.zeros((NM, W), np.float32); cnt = np.zeros(W)
    for a in range(0, nf, 4):
        k = px(a * 512 / SR)
        if k >= W: break
        mag = np.abs(np.fft.rfft(x[a * 512:a * 512 + 2048] * win)) ** 2; sp[:, k] += fb @ mag; cnt[k] += 1
    db = 10 * np.log10(sp / np.maximum(cnt, 1) + 1e-9); db -= db.max(); g = np.clip((db + 78) / 78, 0, 1)
    im = lut[(g[::-1] * 255).astype(np.uint8)]; im[:, n:] = (12, 12, 14)
    S.paste(Image.fromarray(im), (0, y0 + GAP + HW))
    an = m["analysis"]
    dr.text((3, y0 + 3), f"{m['order']}. {m['artist']} - {m['title']}   [{m['feel']}]   {int(an['dur'] // 60)}:{int(an['dur'] % 60):02d}  {an['tempo']:.0f} BPM  {an['lufs']} LUFS  LRA {an['lra']}  PLR {an['plr']:.1f}  {m['licence_short']}", fill=(255, 220, 160), font=F)
    for sec in range(0, int(SEC), 30): dr.line((px(sec), y0 + GAP, px(sec), y0 + GAP + 4), fill=(120, 120, 120))
    print(s, "ok", flush=True)
q = 86
while True:
    S.save(out, quality=q, optimize=True)
    if os.path.getsize(out) < 690 * 1024: break
    q -= 4
print(out, S.size, os.path.getsize(out) // 1024, "KB q", q)
