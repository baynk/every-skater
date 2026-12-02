#!/usr/bin/env python3
"""Throw away what is made again by itself: the pictures taken out of the films (work/track/seg/NAME/f, decoded again when they are asked for) and the check
pictures of the tracker and of the fit. 2D points, fits, boxes, hand-set marks and older results stay.

  .venv/bin/python -I tools/track/prune.py            # says how much went; the list goes to work/track/pruned_N.txt (kB and path)
"""
import os
import re
import subprocess
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
DRAWN = ("fuse.jpg", "fit.jpg", "track.jpg", "sam.jpg")


def prune(root, busy=()):
    """-> [(path, bytes on disk)] of the files deleted under `root`, the folder of the segments. Segments in `busy` are left alone."""
    gone = []
    for name in sorted(os.listdir(root)):
        seg = os.path.join(root, name)
        if os.path.islink(seg) or not os.path.isdir(seg) or seg in busy:
            continue
        f = os.path.join(seg, "f")
        pics = [os.path.join(seg, n) for n in DRAWN]
        if os.path.isdir(f) and not os.path.islink(f):
            pics = [os.path.join(f, n) for n in sorted(os.listdir(f)) if re.fullmatch(r"\d{6}\.jpg", n)] + pics
        for p in pics:
            if os.path.isfile(p) and not os.path.islink(p):
                gone.append((p, os.lstat(p).st_blocks * 512))
                os.remove(p)
        if os.path.isdir(f) and not os.path.islink(f) and not os.listdir(f):
            os.rmdir(f)
    return gone


def in_use(root):
    """Segments some program has a file open in (lsof)."""
    out = subprocess.run(["lsof", "-F", "n", "+D", root], capture_output=True, text=True).stdout
    return {os.path.join(root, os.path.relpath(x[1:], root).split(os.sep)[0]) for x in out.splitlines() if x.startswith("n" + root)}


if __name__ == "__main__":
    import segio
    busy = in_use(segio.WORK)
    gone = prune(segio.WORK, busy)
    k = 1
    while os.path.exists(os.path.join(os.path.dirname(segio.WORK), f"pruned_{k}.txt")):
        k += 1
    if gone:
        with open(os.path.join(os.path.dirname(segio.WORK), f"pruned_{k}.txt"), "w") as out:
            out.writelines(f"{b // 1024} {p}\n" for p, b in gone)
    print(f"{len(gone)} files, {sum(b for _, b in gone) / 1e6:.0f} MB" + (f"; left alone, in use: {', '.join(sorted(map(os.path.basename, busy)))}" if busy else ""))
