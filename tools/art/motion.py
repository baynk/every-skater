#!/usr/bin/env python3
"""The picture in motion: how much it flickers, streaks and smears with one way of smoothing edges or another, against the same pictures drawn with sixteen samples a pixel.

  motion.py film JOB.json GAME SIZE [--modes a,b]         films (tools/art/gd/motion.gd; wants a turn: tools/heavy.py run --short -- ...; takes the card's turn itself)
  motion.py measure JOB.json [--keep 3]     numbers as a table and OUT/numbers.json; then only KEEP pictures of each are left
  motion.py sheet JOB.json OUT.jpg SEG K x,y,w,h [modes]      crops at full size of three pictures one after the other, a row for each mode

What is measured (luma 0..1, in thousandths), the mode called "ref" being the truth (it must be among the modes: a window's double size inside, four samples, nothing added up in time):
  err      how far a picture is from the truth, on the whole                         flick    what comes and goes in one picture: each against its two neighbours brought onto it along the truth's own movement
  blink    share of places (per mille) that jump by more than 3 % for one picture      slow     detail there where little moves (1: as much as the truth, below: soft, above: rough)
  along, across   detail where the ground rushes by, along its movement and across it: along far below across is a streak        rider    err in the middle of the picture, where he is
"""
import json
import os
import signal
import subprocess
import sys

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
W = np.array([0.0722, 0.7152, 0.2126], np.float32)


def film(a):
    import gpu
    job, game, size = os.path.abspath(a[0]), os.path.abspath(a[1]), a[2]
    turn = gpu.take("world: motion", float(os.environ.get("GPU_WAIT", "3600")))
    if turn is None:
        raise SystemExit("no turn on the card")
    q = json.load(open(job))
    only = a[a.index("--modes") + 1].split(",") if "--modes" in a else []
    one = os.path.join(q["out"], "one.json")
    os.makedirs(q["out"], exist_ok=True)
    p = None
    signal.signal(signal.SIGTERM, lambda *_: (p and p.terminate(), sys.exit(143)))
    try:
        for m in q["modes"]:
            if only and m["name"] not in only:
                continue
            # (a game of its own for each: only a first run of a tape is the same picture by picture, his arms and the leaves too)
            json.dump(dict(q, modes=[m]), open(one, "w"))
            c = ["timeout", "300", "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync", "--resolution", size, "--path", game, "-s", os.path.join(ROOT, "tools", "art", "gd", "motion.gd"),
                 "--", "--nosave=1", "--warm=0", "--hud=0", "--job=" + one]
            p = subprocess.Popen(c, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, cwd=ROOT)
            turn.owner(p.pid)
            for l in p.stdout:
                if "ERROR" in l and "leaked" not in l and "resources still" not in l or l.startswith("mode") or "gave up" in l:
                    print(l.rstrip()[:200], flush=True)
            p.wait()
    finally:
        turn.give()


def frames(d):
    import cv2
    return [(cv2.imread(os.path.join(d, f)).astype(np.float32) / 255 @ W).astype(np.float32) for f in sorted(os.listdir(d)) if f[0] == "f" and f.endswith(".jpg")]


def flows(ref):
    """For each picture but the ends: where its points were in the one before and where they are in the one after (h, w, 2)."""
    import cv2
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    u = [np.clip(r * 255, 0, 255).astype(np.uint8) for r in ref]
    return {k: (dis.calc(u[k], u[k - 1], None), dis.calc(u[k], u[k + 1], None)) for k in range(1, len(u) - 1)}


def warp(a, f):
    import cv2
    h, w = a.shape
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    return cv2.remap(a, x + f[..., 0], y + f[..., 1], cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)


def grad(a):
    import cv2
    return cv2.Scharr(a, cv2.CV_32F, 1, 0) / 32, cv2.Scharr(a, cv2.CV_32F, 0, 1) / 32


def numbers(m, ref, fl, step=2):
    """One mode's numbers over one piece of film."""
    h, w = ref[0].shape
    out = {k: [] for k in ("err", "flick", "blink", "slow", "along", "across", "rider")}
    mid = (slice(int(0.25 * h), int(0.85 * h)), slice(int(0.36 * w), int(0.64 * w)))
    for k in range(2, len(ref) - 2, step):
        b, f = fl[k]
        pr, nr = warp(ref[k - 1], b), warp(ref[k + 1], f)
        same = (np.abs(pr - ref[k]) < 0.06) & (np.abs(nr - ref[k]) < 0.06)        # (where the movement is known)
        e = np.abs(m[k] - ref[k])
        out["err"].append(e.mean() * 1000)
        out["rider"].append(e[mid].mean() * 1000)
        d = np.abs(m[k] - (warp(m[k - 1], b) + warp(m[k + 1], f)) / 2)
        out["flick"].append(d[same].mean() * 1000)
        out["blink"].append((d[same] > 0.03).mean() * 1000)
        v = np.hypot(b[..., 0], b[..., 1])
        gm, gr = grad(m[k]), grad(ref[k])
        s = same & (v < 2.0)
        s[mid] = False
        if s.sum() > 2000:
            out["slow"].append(np.hypot(*gm)[s].sum() / np.hypot(*gr)[s].sum())
        q = v > 8.0
        q[mid] = False
        if q.sum() > 5000:
            ux, uy = b[..., 0] / np.maximum(v, 1e-3), b[..., 1] / np.maximum(v, 1e-3)
            for name, (cx, cy) in (("along", (ux, uy)), ("across", (-uy, ux))):
                out[name].append(np.abs(gm[0] * cx + gm[1] * cy)[q].sum() / np.abs(gr[0] * cx + gr[1] * cy)[q].sum())
    return {k: float(np.mean(v)) if v else float("nan") for k, v in out.items()}


def measure(a):
    job = json.load(open(a[0]))
    keep = int(a[a.index("--keep") + 1]) if "--keep" in a else 3
    out = job["out"]
    names = [q["name"] for q in job["modes"]]
    res = {}
    for s in range(len(job["segs"])):
        rd = os.path.join(out, "ref", str(s))
        if not os.path.isdir(rd):
            continue
        ref = frames(rd)
        fl = flows(ref)
        for n in names:
            d = os.path.join(out, n, str(s))
            if not os.path.isdir(d):
                continue
            m = ref if n == "ref" else frames(d)
            if len(m) != len(ref):
                print("%s seg %d: %d pictures, the truth has %d" % (n, s, len(m), len(ref)))
                continue
            res.setdefault(n, []).append(numbers(m, ref, fl))
    keys = ("err", "flick", "blink", "slow", "along", "across", "rider")
    lines = ["%-22s" % "" + "".join("%9s" % k for k in keys)]
    for n in names:
        if n not in res:
            continue
        for s, r in enumerate(res[n]):
            lines.append("%-22s" % ("%s %d" % (n, s)) + "".join("%9.2f" % r[k] for k in keys))
        lines.append("%-22s" % (n + " all") + "".join("%9.2f" % np.nanmean([r[k] for r in res[n]]) for k in keys))
    print("\n".join(lines))
    json.dump(res, open(os.path.join(out, "numbers.json"), "w"), indent=1)
    open(os.path.join(out, "numbers.txt"), "w").write("\n".join(lines) + "\n")
    if keep:
        for n in names:
            for s in range(len(job["segs"])):
                d = os.path.join(out, n, str(s))
                fs = sorted(os.listdir(d)) if os.path.isdir(d) else []
                mid = len(fs) // 2
                for i, f in enumerate(fs):
                    if not mid <= i < mid + keep:
                        os.remove(os.path.join(d, f))


def sheet(a):
    import cv2
    job, o, s, k = json.load(open(a[0])), a[1], a[2], int(a[3])
    x, y, w, h = (int(v) for v in a[4].split(","))
    names = a[5].split(",") if len(a) > 5 else [q["name"] for q in job["modes"]]
    rows = []
    for n in names:
        d = os.path.join(job["out"], n, s)
        fs = sorted(os.listdir(d))[k:k + 3]
        im = [cv2.imread(os.path.join(d, f))[y:y + h, x:x + w].copy() for f in fs]
        cv2.putText(im[0], n, (6, 16), 0, 0.5, (0, 255, 255), 1)
        rows.append(np.hstack(im))
    cv2.imwrite(o, np.vstack(rows), [1, 93])


if __name__ == "__main__":
    {"film": film, "measure": measure, "sheet": sheet}[sys.argv[1]](sys.argv[2:])
