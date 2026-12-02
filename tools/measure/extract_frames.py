#!/usr/bin/env python3
"""Dump every displayed frame of a clip to numbered JPEGs, one file per frame.

  extract_frames.py CLIP OUTDIR [--width 1280] [--q 5]

Frame number convention used everywhere in research/measure_games.md:
  frame N is the Nth picture ffmpeg shows (counting from 0, edit list honoured).
  The same picture comes out of
    ffmpeg -i CLIP -vf "select=eq(n\\,N)" -frames:v 1 out.png
OUTDIR/pts.csv gives "N,time_s" for every frame, read from the packet times, so
durations never depend on an assumed frame rate.
"""
import argparse
import os
import subprocess
import sys


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("clip")
    ap.add_argument("outdir")
    ap.add_argument("--width", type=int, default=1280)
    ap.add_argument("--q", type=int, default=5)
    ap.add_argument("--hw", action="store_true", help="use VideoToolbox decode")
    a = ap.parse_args()
    os.makedirs(a.outdir, exist_ok=True)
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
         "packet=pts_time,flags", "-of", "csv=p=0", a.clip],
        capture_output=True, text=True, check=True).stdout
    pts = []
    for line in out.splitlines():
        p = line.split(",")
        if len(p) < 2 or p[0] in ("", "N/A") or "D" in p[1]:
            continue
        pts.append(float(p[0]))
    pts.sort()
    with open(os.path.join(a.outdir, "pts.csv"), "w") as f:
        for i, t in enumerate(pts):
            f.write(f"{i},{t:.6f}\n")
    cmd = ["nice", "-n", "10", "ffmpeg", "-v", "error", "-y"]
    if a.hw:
        cmd += ["-hwaccel", "videotoolbox"]
    cmd += ["-threads", "4", "-i", a.clip, "-an", "-vf",
            f"scale='min({a.width},iw)':-2:flags=area", "-fps_mode", "passthrough",
            "-threads", "4", "-c:v", "mjpeg", "-q:v", str(a.q), "-start_number", "0",
            "-f", "image2", os.path.join(a.outdir, "%06d.jpg")]
    subprocess.run(cmd, check=True)
    n = len([x for x in os.listdir(a.outdir) if x.endswith(".jpg")])
    print(a.clip, "frames written", n, "pts rows", len(pts))
    if abs(n - len(pts)) > 2:
        print("WARNING: frame count and pts count differ", file=sys.stderr)


if __name__ == "__main__":
    main()
