#!/usr/bin/env python3
"""The same airs through two filmers, for judges who do not know which is which (inside a short slot of the gate; every drawing takes its turn of the card):
    python3 tools/film/cam_pairs.py OUT "AIR:FROM:COUNT,..." "VAR=VALUE,..." [--first N] [--cam ABS.gd] [--only 1|2]
AIR is airs_NN of cam_rec.gd (--airs), or a tape (a path that ends in .json); of more than 300 pictures the sheet has 24. For every air: OUT/pair_NN_{1,2}.mp4 (1280x720, 60 a second, no words), OUT/pair_NN_{1,2}.jpg (twelve pictures of it), and OUT/key.json says which
of the two is the one with the values (--cam: the filmer of that file is the other one, whatever the values; a coin for every pair, the same every time: from its number)."""
import hashlib
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def shots(out, air, start, count, name, sets, cam=""):
    os.makedirs(out, exist_ok=True)
    cmd = [os.path.join(ROOT, ".venv/bin/python"), os.path.join(ROOT, "tools/gpu.py"), "run", "--what", "cam pairs", "--wait", "60", "--", "timeout", "110" if count > 300 else "70",
           "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--resolution", "1280x720", "--path", os.path.join(ROOT, "game"),
           "-s", "res://tests/cam_shots.gd", "--", "--out", out, "--tape" if str(air).endswith(".json") else "--airs", str(air), "--frames", "--moments", "%d:1:%d:%s" % (start, count, name)]
    if sets:
        cmd += ["--set", sets]
    if cam:
        cmd += ["--cam", cam]
    with open(os.path.join(out, name + ".log"), "w") as log:
        subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT, check=False)
    if "timeout waiting for fence" in open(os.path.join(out, name + ".log")).read():
        sys.exit("timeout waiting for fence: no more of it")


def main():
    out, airs, sets = os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3]
    cam = sys.argv[sys.argv.index("--cam") + 1] if "--cam" in sys.argv else ""
    first = int(sys.argv[sys.argv.index("--first") + 1]) if "--first" in sys.argv else 1
    key_file = os.path.join(out, "key.json")
    os.makedirs(out, exist_ok=True)
    key = json.load(open(key_file)) if os.path.exists(key_file) else {}
    for i, a in enumerate(airs.split(",")):
        air, start, count = a.split(":")
        start, count = int(start), int(count)
        n = first + i
        coin = int(hashlib.sha256(("pair %d" % n).encode()).hexdigest(), 16) % 2
        for k, s, c in ((1, sets if coin else "", "" if coin else cam), (2, "" if coin else sets, cam if coin else "")):
            if "--only" in sys.argv and k != int(sys.argv[sys.argv.index("--only") + 1]):
                continue
            fr = os.path.join(out, "frames")
            name = "pair_%02d_%d" % (n, k)
            shots(fr, air, start, count, name, s, c)
            base = os.path.join(out, name)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "60", "-i", os.path.join(fr, name + "_%04d.jpg"), "-c:v", "libx264", "-crf", "17", "-pix_fmt", "yuv420p", base + ".mp4"], check=False)
            many = 24 if count > 300 else 12
            every = max(count // many, 1)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(fr, name + "_%04d.jpg"), "-vf", "select='not(mod(n,%d))',scale=480:-1,tile=4x%d" % (every, many // 4), "-frames:v", "1", "-q:v", "3", base + ".jpg"], check=False)
            for f in os.listdir(fr):
                if f.startswith(name + "_") and f.endswith(".jpg"):
                    os.remove(os.path.join(fr, f))
        if os.path.exists(key_file):      # (another of these may have written meanwhile)
            key = json.load(open(key_file))
        key["pair_%02d" % n] = {"air": air, "from": start, "pictures": count, "with the values": 1 if coin else 2, "values": sets, "the other's filmer": cam}
        with open(key_file, "w") as f:
            json.dump(key, f, indent=1)


if __name__ == "__main__":
    main()
