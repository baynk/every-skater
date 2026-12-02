#!/usr/bin/env python3
"""What each track of the soundtrack does to ten seconds of skating: the listening model's answer, for the same skating under every track.

  .venv/bin/python -I tools/audio/ask_tracks.py DIR NAME@SECOND [NAME@SECOND ...] [--under DB] [--json OUT]

DIR: runs rendered by tools/audio/render_sound.py. The skating and the place of NAME from SECOND on are mixed with three places in every track
(at 20, 50 and 80 % of its length) at the level the game plays it at (its gain in music_manifest.json, UNDER of radio.gd, the settings' default).
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from film_music import under
from listening_round2 import SET, Judge, mix

SR = alib.SR


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("at", nargs="+")
    ap.add_argument("--under", type=float, default=under())
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    tracks = json.load(open(alib.ROOT / "game/audio/music_manifest.json"))["tracks"]
    songs = {}
    for t in tracks:
        x = alib.load(alib.ROOT / "game" / t["file"].replace("res://", "")) * 10 ** ((float(t.get("gain_db", 0.0)) + a.under + SET["music"]) / 20)
        songs[t["title"]] = (t, x)
    clips = []
    for q in a.at:
        n, s = q.split("@")
        dry = mix(a.dir, n, {k: SET[k] for k in ("skate", "place")})[int(float(s) * SR):int((float(s) + 10) * SR)]
        clips.append({"track": "", "at": q, "x": dry, "without": []})
        for title, (t, x) in songs.items():
            for f in (0.2, 0.5, 0.8):
                i = int(f * (len(x) - 10 * SR))
                clips.append({"track": title, "at": q, "x": np.clip(dry + x[i:i + len(dry)], -0.89, 0.89), "without": []})
    J = Judge()
    got = [p[0] for p, _ in J.ask(clips)]
    rows = [{"track": c["track"], "at": c["at"], "p": v} for c, v in zip(clips, got)]
    print("%-28s %-7s %6s %6s %6s   %s" % ("track", "role", "middle", "lowest", "LUFS", "by stretch (middle of three)"))
    for title in [""] + list(songs):
        v = [r["p"] for r in rows if r["track"] == title]
        by = " ".join("%.2f" % np.median([r["p"] for r in rows if r["track"] == title and r["at"] == q]) for q in a.at)
        print("%-28s %-7s %6.2f %6.2f %6s   %s" % (title or "(no music)", songs[title][0].get("role", "") if title else "", np.median(v), min(v), "%.1f" % alib.lufs(songs[title][1]) if title else "", by))
    if a.json:
        Path(a.json).write_text(json.dumps(rows, indent=1) + "\n")


if __name__ == "__main__":
    main()
