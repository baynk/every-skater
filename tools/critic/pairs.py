#!/usr/bin/env python3
"""Side-by-side pairs of the same kind of moment in our game and in another, with scores cropped and the order hidden.

  pairs.py make SPEC.json OUT_DIR --key KEY.json     make every pair in SPEC (the key goes somewhere the judge does not look)
  pairs.py strip OUT_DIR/p01 A|B --from 3 --to 4.5 [--n 18] [--cols 6] [--width 400] OUT.jpg
  pairs.py frame OUT_DIR/p01 A|B --at 3.25 OUT.jpg
  pairs.py moments                                    the catalogued moments of the other games

SPEC.json: {"pairs": [{"id": "p01", "what": "a rail in a line",
   "ours": {"film": "PATH.mp4", "start": 12.3}, "theirs": {"moment": "M01", "offset": 0.0} or {"film": PATH, "start": S, "crop": [x, y, w, h]},
   "secs": 10.0, "hide": ["grind balance arc", "manual balance arc", "trick score"] or [[x, y, w, h], ...]}]}

via: [640, 360]: both sides are scaled to that first and from there to what is shown (for a film of theirs that is as small).
hide: rectangles that are painted over on both sides, at the same place, all the time: by the words tools/measure/hud_rects.csv has for that game (their beginning is enough), or
in pixels of the 1280x720 picture that is shown. So what is written in their picture (balance bow, trick string) does not tell which side is theirs, nor a box which side has one.

Both films lose the same part of the picture: the rectangle of the other game that is free of score, clock and trick string
(research/measure_games.json, safe_crop_16_9). In every pair: A.mp4 and B.mp4 (1280x720, no sound), A.wav and B.wav (same
loudness, -23 LUFS), side.mp4 (A left, B right), look.jpg (ten pictures of each, one a second, A above B).
"""
import argparse
import hashlib
import json
import os
import random
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
G = json.load(open(os.path.join(ROOT, "research", "measure_games.json")))
MOMENTS = {m["id"]: m for m in G["moments"]}
SIZES = {"thps34": (2560, 1440), "thps12": (1920, 1080), "sxl-trailer": (1280, 720), "skater-xl-clip": (1920, 1080), "skate3": (640, 360)}
CROPS = {"thps34": [482, 234, 1596, 898], "thps12": [293, 120, 1333, 750], "skater-xl-trailer": [0, 0, 1045, 588],
         "skater-xl-clip": [0, 0, 1920, 1080], "skate3": [0, 0, 640, 360]}


def run(*a):
    r = subprocess.run(a, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("failed: %s\n%s" % (" ".join(a), r.stderr[-2000:]))
    return r.stdout


def size(path):
    o = run("ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0", path).strip().split(",")
    return int(o[0]), int(o[1])


def has_sound(path):
    return "audio" in run("ffprobe", "-v", "error", "-show_entries", "stream=codec_type", "-of", "csv=p=0", path)


def lufs(path, start, secs):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-ss", str(start), "-t", str(secs), "-i", path, "-vn", "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True)
    for l in reversed(r.stderr.splitlines()):
        if l.strip().startswith("I:"):
            return float(l.split()[1])
    return -23.0


def whole(film_size):
    """The largest part of a film that is 16:9, from its middle (an old film is 4:3: it loses top and bottom, and is not stretched)."""
    w, h = film_size
    if w * 9 > h * 16:
        cw = h * 16 // 9 // 2 * 2
        return [(w - cw) // 2, 0, cw, h]
    ch = w * 9 // 16 // 2 * 2
    return [0, (h - ch) // 2, w, ch]


def theirs(t):
    if "moment" in t:
        m = MOMENTS[t["moment"]]
        film = os.path.join(ROOT, m["file"])
        start = m["seconds"][0] + float(t.get("offset", 0.0))
        for k, c in CROPS.items():
            if k in os.path.basename(m["file"]):
                return film, start, c
        return film, start, whole(size(film))
    film = os.path.join(ROOT, t["film"])
    return film, float(t["start"]), t.get("crop") or next((c for k, c in CROPS.items() if k in os.path.basename(film)), whole(size(film)))


GAMES = {"thps34": "thps34", "thps12": "thps12", "skate3": "skate3", "skater-xl-trailer": "sxl-trailer"}
W, H = 1280, 720


def boxes(hide, film, film_size, crop):
    """The rectangles that are painted over, in pixels of the picture that is shown."""
    rows = [q.rstrip("\n").split("|") for q in open(os.path.join(ROOT, "tools", "measure", "hud_rects.csv")) if "|" in q and not q.startswith("#")]
    game = next((g for k, g in GAMES.items() if k in os.path.basename(film)), "")
    out = []
    for q in hide:
        if not isinstance(q, str):
            out.append(tuple(int(v) for v in q[:4]) + tuple(float(v) for v in q[4:6]))      # (with two numbers more: from that second of the stretch to that one)
            continue
        found = [r for r in rows if r[0] == game and r[1].startswith(q)]
        if not found:
            sys.exit("pairs: nothing called '%s' on the picture of %s (tools/measure/hud_rects.csv)" % (q, game or film))
        for r in found:
            # (read on a dump that is 1280 wide)
            k = film_size[0] / 1280.0
            fx, fy = W / crop[2], H / crop[3]
            x, y, w, h = [float(v) * k for v in r[2:6]]
            x0, y0 = max(0.0, (x - crop[0]) * fx), max(0.0, (y - crop[1]) * fy)
            x1, y1 = min(float(W), (x + w - crop[0]) * fx), min(float(H), (y + h - crop[1]) * fy)
            if x1 - x0 >= 2.0 and y1 - y0 >= 2.0:
                a, b = int(x0), int(y0)
                out.append((a, b, min(W, int(x1 + 0.999)) - a, min(H, int(y1 + 0.999)) - b))
    return out


def cut(film, start, secs, crop, out, hide=(), via=None):
    x, y, w, h = crop
    small = "scale=%d:%d:flags=area," % tuple(via) if via else ""
    over = "".join(",drawbox=x=%d:y=%d:w=%d:h=%d:color=0x707070:t=fill" % tuple(b[:4]) + (":enable='gte(t,%.4f)*lt(t,%.4f)'" % (b[4] - 0.004, b[5] - 0.004) if len(b) > 4 else "") for b in hide)
    run("ffmpeg", "-y", "-loglevel", "error", "-ss", "%.3f" % start, "-t", "%.3f" % (secs + 0.1), "-i", film, "-an",
        "-vf", "crop=%d:%d:%d:%d,%sscale=1280:720:flags=lanczos,fps=60,setsar=1%s" % (w, h, x, y, small, over),
        "-frames:v", "%d" % round(secs * 60), "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-pix_fmt", "yuv420p", "-map_metadata", "-1", out)


def sound(film, start, secs, out):
    if not has_sound(film):
        return False
    gain = -23.0 - lufs(film, start, secs)
    run("ffmpeg", "-y", "-loglevel", "error", "-ss", "%.3f" % start, "-t", "%.3f" % secs, "-i", film, "-vn",
        "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-ar", "48000", "-ac", "2", "-map_metadata", "-1", out)
    return True


def side(salt, i):
    """Is ours A in this pair?"""
    return random.Random(hashlib.sha256((salt + i).encode()).hexdigest()).random() < 0.5


def draw(ids):
    """(the salt, {pair: is ours A}), drawn again when ours would be nearly always on the same side (ten pairs: A in 4, 5 or 6 of them)."""
    n = len(ids)
    while True:
        salt = os.urandom(8).hex()
        first = {i: side(salt, i) for i in ids}
        if n < 4 or abs(2 * sum(first.values()) - n) <= max(1, n // 5):
            return salt, first


def make(spec_path, out_dir, key_path):
    spec = json.load(open(spec_path))
    key = {}
    os.makedirs(out_dir, exist_ok=True)
    salt, sides = draw([p["id"] for p in spec["pairs"]])
    for p in spec["pairs"]:
        d = os.path.join(out_dir, p["id"])
        os.makedirs(d, exist_ok=True)
        secs = float(p.get("secs", 10.0))
        tf, ts, crop = theirs(p["theirs"])
        tw, th = size(tf)
        of = os.path.join(ROOT, p["ours"]["film"])
        ow, oh = size(of)
        ocrop = [int(crop[0] / tw * ow), int(crop[1] / th * oh), int(crop[2] / tw * ow) // 2 * 2, int(crop[3] / th * oh) // 2 * 2]
        first = sides[p["id"]]
        hide = boxes(p.get("hide", []), tf, (tw, th), crop)
        for tag, is_ours in (("A", first), ("B", not first)):
            film, start, c = (of, float(p["ours"]["start"]), ocrop) if is_ours else (tf, ts, crop)
            cut(film, start, secs, c, os.path.join(d, tag + ".mp4"), hide, p.get("via"))
            sound(film, start, secs, os.path.join(d, tag + ".wav"))
        key[p["id"]] = {"ours": "A" if first else "B", "what": p.get("what", ""), "our_film": p["ours"], "their_film": p["theirs"], "hidden": hide}
        run("ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(d, "A.mp4"), "-i", os.path.join(d, "B.mp4"), "-filter_complex",
            "[0:v]scale=960:540[a];[1:v]scale=960:540[b];[a][b]hstack", "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", os.path.join(d, "side.mp4"))
        for tag in "AB":
            run("ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(d, tag + ".mp4"), "-vf", "fps=1,scale=480:270,tile=5x%d" % max(1, int(round(secs / 5.0))),
                "-frames:v", "1", os.path.join(d, "_%s.jpg" % tag))
        run("ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(d, "_A.jpg"), "-i", os.path.join(d, "_B.jpg"), "-filter_complex",
            "[0:v]pad=iw:ih+12:0:0:white[a];[a][1:v]vstack", "-q:v", "3", os.path.join(d, "look.jpg"))
        os.remove(os.path.join(d, "_A.jpg"))
        os.remove(os.path.join(d, "_B.jpg"))
        with open(os.path.join(d, "what.txt"), "w") as f:
            f.write(p.get("what", "") + "\n")
        print(p["id"], p.get("what", ""), flush=True)
    os.makedirs(os.path.dirname(os.path.abspath(key_path)), exist_ok=True)
    json.dump({"salt": salt, "pairs": key}, open(key_path, "w"), indent=1)


def strip(d, tag, t0, t1, n, cols, width, out):
    step = (t1 - t0) / max(n, 1)
    h = int(round(width * 9 / 16))
    rows = (n + cols - 1) // cols
    run("ffmpeg", "-y", "-loglevel", "error", "-ss", "%.4f" % t0, "-t", "%.4f" % (t1 - t0 + 0.001), "-i", os.path.join(d, tag + ".mp4"),
        "-vf", "fps=%.5f,scale=%d:%d,tile=%dx%d" % (1.0 / step, width, h, cols, rows), "-frames:v", "1", "-q:v", "3", out)
    print(out)


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    m = sp.add_parser("make")
    m.add_argument("spec")
    m.add_argument("out")
    m.add_argument("--key", required=True)
    s = sp.add_parser("strip")
    s.add_argument("dir")
    s.add_argument("tag", choices=["A", "B"])
    s.add_argument("out")
    s.add_argument("--from", dest="t0", type=float, required=True)
    s.add_argument("--to", dest="t1", type=float, required=True)
    s.add_argument("--n", type=int, default=18)
    s.add_argument("--cols", type=int, default=6)
    s.add_argument("--width", type=int, default=400)
    f = sp.add_parser("frame")
    f.add_argument("dir")
    f.add_argument("tag", choices=["A", "B"])
    f.add_argument("out")
    f.add_argument("--at", type=float, required=True)
    sp.add_parser("moments")
    a = ap.parse_args()
    if a.cmd == "make":
        make(a.spec, a.out, a.key)
    elif a.cmd == "strip":
        strip(a.dir, a.tag, a.t0, a.t1, a.n, a.cols, a.width, a.out)
    elif a.cmd == "frame":
        run("ffmpeg", "-y", "-loglevel", "error", "-ss", "%.4f" % a.at, "-i", os.path.join(a.dir, a.tag + ".mp4"), "-frames:v", "1", "-q:v", "2", a.out)
        print(a.out)
    else:
        for i, x in MOMENTS.items():
            print("%s  %s  %.1f-%.1f s  %s" % (i, os.path.basename(x["file"]), x["seconds"][0], x["seconds"][1], x["shows"]))


if __name__ == "__main__":
    main()
