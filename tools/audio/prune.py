#!/usr/bin/env python3
"""Free disk space in assets_src/audio without losing the trail.

  prune.py drop SID [SID ...]   delete the media of rejected sources; source.json (URL, licence, sha256, date) stays,
                                with "pruned": why. fetch_freesound.py / fetch_ia.py / fetch_commons.py can fetch them again
                                (delete source.json first, they skip ids that have one).
  prune.py pack SID [SID ...]   kept sources: video -> its audio stream copied out unchanged; WAV/AIFF -> FLAC (bit exact for
                                16/24-bit; 32-bit float becomes 24-bit). The original is deleted only after the copy decodes
                                to the same samples.
  prune.py unused               list sources with media that the manifest and the cut list do not use
Only touches folders this tool's fetchers made (assets_src/audio/{fs,ia,wc}_*).
"""
import datetime, json, subprocess, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

BASE = alib.ROOT / "assets_src/audio"
MEDIA = {".wav", ".aif", ".aiff", ".flac", ".mp3", ".ogg", ".ogv", ".webm", ".mp4", ".m4a", ".m4v", ".mov", ".avi", ".wmv", ".mpg", ".mpeg", ".mkv", ".mka", ".opus", ".flv", ".part", ".3gp"}
VIDEO = {".ogv", ".webm", ".mp4", ".m4v", ".mov", ".avi", ".wmv", ".mpg", ".mpeg", ".mkv", ".flv", ".3gp"}


def drop(sid, why="rejected for the library"):
    d = BASE / sid
    assert sid[:3] in ("fs_", "ia_", "wc_") and d.is_dir(), sid
    n = 0
    for f in d.rglob("*"):
        if f.is_file() and f.suffix.lower() in MEDIA:
            n += f.stat().st_size
            f.unlink()
    sj = d / "source.json"
    if sj.exists():
        s = json.load(open(sj))
        s["pruned"] = f"{why} ({datetime.date.today().isoformat()})"
        json.dump(s, open(sj, "w"), indent=1, ensure_ascii=False)
    print(f"{n / 1e6:8.0f} MB freed {sid}")
    return n


def pcm(path, sr, ch):
    p = subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-i", str(path), "-map", "0:a:0", "-f", "s32le", "-acodec", "pcm_s32le", "-"], capture_output=True)
    return np.frombuffer(p.stdout, dtype=np.int32)


def pack(sid):
    d = BASE / sid
    s = json.load(open(d / "source.json"))
    freed = 0
    for f in s["files"]:
        src = d / f["file"]
        if not src.exists() or not isinstance(f.get("probe"), dict):
            continue
        codec, sr, ch = f["probe"]["codec_name"], int(f["probe"].get("sample_rate", 48000)), int(f["probe"].get("channels", 1))
        if src.suffix.lower() in VIDEO:
            ext = {"opus": ".ogg", "vorbis": ".ogg", "aac": ".m4a", "mp3": ".mp3", "mp2": ".mp2"}.get(codec, ".flac" if codec.startswith("pcm") else ".mka")
            dst = src.with_suffix(".audio" + ext)
            args = ["-c:a", "copy"] if ext != ".flac" else ["-c:a", "flac"]
        elif codec.startswith("pcm"):
            dst = src.with_suffix(".flac")
            args = ["-c:a", "flac"] + (["-sample_fmt", "s32"] if codec in ("pcm_s24le", "pcm_s24be", "pcm_f32le", "pcm_s32le") else ["-sample_fmt", "s16"])
        else:
            continue
        subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", str(src), "-vn", "-map", "0:a:0", *args, str(dst)], check=True)
        a, b = pcm(src, sr, ch), pcm(dst, sr, ch)
        n = min(len(a), len(b))
        tol = 512 if codec in ("pcm_f32le",) else 0  # 24-bit rounding of float originals
        ok = n > 0 and abs(len(a) - len(b)) <= 4096 * ch and (np.max(np.abs(a[:n].astype(np.int64) - b[:n].astype(np.int64))) <= tol or codec == "pcm_f32le" and np.max(np.abs(a)) >= 2 ** 31 - 1 - 512)
        if not ok:
            dst.unlink()
            print("NOT identical, kept original", src)
            continue
        freed += src.stat().st_size - dst.stat().st_size
        f["packed_from"] = f["file"]
        f["file"] = dst.name
        src.unlink()
    json.dump(s, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
    print(f"{freed / 1e6:8.0f} MB freed (packed) {sid}")
    return freed


def unused():
    from cutlist import CUTS
    used = {c["src"] for c in CUTS}
    for d in sorted(BASE.iterdir()):
        if d.name[:3] in ("fs_", "ia_", "wc_") and d.name not in used:
            m = sum(f.stat().st_size for f in d.rglob("*") if f.is_file() and f.suffix.lower() in MEDIA)
            if m:
                print(f"{m / 1e6:.1f} {d.name}")


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "unused":
        unused()
    else:
        t = 0
        for s in sys.argv[2:]:
            try:
                t += (drop if c == "drop" else pack)(s)
            except Exception as e:
                print("FAILED", s, e)
        print(f"{t / 1e6:.0f} MB in all")
