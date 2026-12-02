#!/usr/bin/env python3
"""The soundtrack: from the untouched downloads in assets_src/music to OGG files in game/audio/music and the list the game reads.
Each file keeps its own licence (game/audio/music_manifest.json, SOURCES.md). Nothing is trimmed, mixed or normalised;
the gain that brings each track to -16 LUFS is applied when it is played.
usage: .venv/bin/python -I tools/audio/build_music.py"""
import json, os, subprocess, sys

import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets_src", "music")
OUT = os.path.join(ROOT, "game", "audio", "music")
# role, where to come in (s). Left out on purpose: the-crypts (its pages name two licences), c-scott (a beat tape, samples
# not stated), fotos-del-otono and luno (licence on one page only), milton-arias (slow to start, five minutes),
# voyageurs-wild-sisters and salmo-rumeur (the bands' own Bandcamp pages say all rights reserved).
PICK = [
    ("fog-lake-erik", "title", 0), ("unheard-music-concepts-the-days-go-slow", "title", 0),
    ("square-people-write-it-down", "run", 0), ("salmo-kaos-o-moma", "run", 43), ("broke-for-free-my-always-mood", "run", 22.6),
    ("lorenzos-music-we-all-fall-down", "run", 0),
    ("yellow-cop-run-run", "run", 0), ("quantum-jazz-orbiting-a-distant-planet", "run", 0), ("the-good-lawdz-one-for-brownie", "run", 137),
    ("angstbreaker-two-thirds-straight-edge", "run", 0),
]
os.makedirs(OUT, exist_ok=True)
tracks = []
for slug, role, start in PICK:
    m = json.load(open(os.path.join(SRC, slug, "manifest.json")))
    src = os.path.join(SRC, slug, m["file"])
    dst = os.path.join(OUT, slug + ".ogg")
    if not os.path.exists(dst):
        sr = int(m["analysis"]["sr"])
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", src, "-map", "0:a:0", "-f", "f32le", "-ac", "2", "-ar", str(sr), "-"], check=True, capture_output=True).stdout
        # full-scale masters overshoot when they are coded again: a little room, given back when it is played
        pcm = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2) * 0.841
        with sf.SoundFile(dst, "w", sr, 2, format="OGG", subtype="VORBIS", compression_level=0.45) as f:
            for i in range(0, len(pcm), 16384):
                f.write(pcm[i:i + 16384])
    lufs = float(m["analysis"]["lufs"])
    tracks.append({
        "file": "res://audio/music/%s.ogg" % slug, "role": role, "from": start, "gain_db": round(-16.0 - lufs + 1.5, 1),
        "title": m["title"], "artist": m["artist"], "album": m.get("album", ""), "year": m.get("year", 0), "licence": m["licence"],
        "licence_url": m["licence_url"], "page": m["page"], "credit": m["credit"], "share_alike": "SA" in m["licence"], "sha256": m["sha256"],
    })
json.dump({"tracks": tracks}, open(os.path.join(ROOT, "game", "audio", "music_manifest.json"), "w"), indent=1, ensure_ascii=False)
print(len(tracks), "tracks,", sum(os.path.getsize(os.path.join(OUT, t["file"].split("/")[-1])) for t in tracks) // 1000000, "MB")
