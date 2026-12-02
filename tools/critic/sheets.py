"""Picture sheets of pairs of clips for judges who make no files: of every side the whole clip at 4 pictures a second, and every second of it at 20 pictures a second.

    python3 tools/critic/sheets.py PAIRS_DIR OUT_DIR        (PAIRS_DIR/NN/A.mp4, B.mp4, what.txt -> OUT_DIR/NN/A_whole.jpg, A_s00.jpg ... B_s09.jpg, what.txt)
    python3 tools/critic/sheets.py --check OUT_DIR          (what is there: how many pictures a side, and that both sides have the same number)
"""
import os
import shutil
import subprocess
import sys


def length(f):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f], capture_output=True, text=True)
    return float(r.stdout.strip())


def ff(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y"] + args, check=True)


def side(f, d, name):
    s = length(f)
    ff(["-i", f, "-vf", "fps=4,scale=480:-2,tile=5x%d" % max(1, -(-int(s * 4 + 0.999) // 5)), "-frames:v", "1", "-q:v", "3", os.path.join(d, name + "_whole.jpg")])
    n = int(s + 0.999)
    for i in range(n):
        ff(["-ss", str(i), "-t", "1", "-i", f, "-vf", "fps=20,scale=440:-2,tile=5x4", "-frames:v", "1", "-q:v", "3", os.path.join(d, "%s_s%02d.jpg" % (name, i))])
    return n


def check(out):
    bad = 0
    for p in sorted(os.listdir(out)):
        d = os.path.join(out, p)
        if not os.path.isdir(d):
            continue
        n = {k: sum(f.startswith(k + "_") for f in os.listdir(d)) for k in "AB"}
        ok = n["A"] == n["B"] and n["A"] >= 2 and os.path.exists(os.path.join(d, "what.txt"))
        bad += not ok
        print(p, n, "" if ok else "NOT ALIKE")
    print("%d not alike" % bad)
    return bad


def main(a):
    if a[0] == "--check":
        sys.exit(1 if check(a[1]) else 0)
    src, out = a
    for p in sorted(os.listdir(src)):
        s = os.path.join(src, p)
        if not os.path.exists(os.path.join(s, "A.mp4")):
            continue
        d = os.path.join(out, p)
        os.makedirs(d)
        shutil.copy(os.path.join(s, "what.txt"), d)
        print(p, side(os.path.join(s, "A.mp4"), d, "A"), side(os.path.join(s, "B.mp4"), d, "B"), flush=True)
    sys.exit(1 if check(out) else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
