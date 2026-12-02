#!/usr/bin/env python3
"""Can the words on the screen be read against what is behind them? Plays a tape in the game and measures it in pictures.

    PLAY_PORT=7931 PLAY_GAME=DIR .venv/bin/python tools/ui/contrast.py TAPE.json OUT.json [pictures] [size, 1280x720]

For every piece of writing in a picture (the game says what is written where: main.test_texts) the rectangle is taken apart into
squares as wide as it is high; in each the letters (the lightest twentieth) are set against the ground (the darker half), as
WCAG does: (L1 + 0.05) / (L2 + 0.05). 3 is enough for large letters, 4.5 for small ones. What is fading (less than 0.6 there) is left out.
"""
import json
import os
import subprocess
import sys
import time

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import play  # noqa: E402


def luminance(rgb):
    c = rgb.astype(np.float32) / 255.0
    c = np.where(c <= 0.03928, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722


def contrast(lum, x, y, w, h):
    """The worst and the middle square of a piece of writing."""
    H, W = lum.shape
    out = []
    n = max(1, int(round(w / max(h, 1.0))))
    for k in range(n):
        x0 = int(max(0, x + w * k / n)); x1 = int(min(W, x + w * (k + 1) / n))
        y0 = int(max(0, y)); y1 = int(min(H, y + h))
        if x1 - x0 < 3 or y1 - y0 < 3:
            continue
        p = np.sort(lum[y0:y1, x0:x1].ravel())
        light = p[int(len(p) * 0.95):].mean()
        ground = p[: max(1, len(p) // 2)].mean()
        out.append((light + 0.05) / (ground + 0.05))
    if not out:
        return None
    return float(np.min(out)), float(np.median(out))


def main():
    tape, outp = sys.argv[1], sys.argv[2]
    pictures = int(sys.argv[3]) if len(sys.argv) > 3 else 60
    size = sys.argv[4] if len(sys.argv) > 4 else "1280x720"
    port = play.PORT
    env = dict(os.environ)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "play.py"), "launch", "--godot", "--port", str(port), "--size", size, "--state"], env=env, check=True)
    g = play.Game(port, 300)

    def call(m, *a):
        return g.cmd(cmd="call", method=m, args=list(a)).get("result")

    def state():
        return g.cmd(cmd="state").get("state") or {}

    while state().get("mode") != "title":
        g.step(10)
    g.step(20)
    call("play_tape", os.path.abspath(tape))
    tmp = os.path.splitext(outp)[0] + "_tmp.jpg"
    worst = {}
    n = 0
    k = 0
    every = max(20, int(7200 / pictures))
    while True:
        g.cmd(cmd="step", n=every, dark=True)
        n += every
        st = state()
        if st.get("mode") != "run":
            break
        call("test_texts", True)
        g.step(2)
        tx = call("test_texts")
        g.shot(tmp, int(size.split("x")[0]))
        im = np.asarray(Image.open(tmp).convert("RGB"))
        lum = luminance(im)
        s = im.shape[1] / 1920.0
        for t, x, y, w, h, a, sz in tx:
            if a < 0.6 or not t.strip():
                continue
            c = contrast(lum, x * s, y * s, w * s, h * s)
            if c is None:
                continue
            worst.setdefault("all", []).append([round(c[0], 2), round(c[1], 2), t, sz, n, st.get("state")])
        k += 1
        if k >= pictures:
            break
    g.cmd(cmd="quit")
    al = sorted(worst.get("all", []))
    mids = np.array([e[1] for e in al]) if al else np.zeros(1)
    mins = np.array([e[0] for e in al]) if al else np.zeros(1)
    r = {"tape": os.path.relpath(tape, ROOT), "pictures": k, "pieces": len(al), "size": size,
         "middle_square": {"worst": float(mids.min()), "p05": float(np.percentile(mids, 5)), "p50": float(np.percentile(mids, 50))},
         "worst_square": {"worst": float(mins.min()), "p05": float(np.percentile(mins, 5)), "p50": float(np.percentile(mins, 50))},
         "below_3_in_the_middle": int((mids < 3.0).sum()), "worst_ones": sorted(al, key=lambda e: e[1])[:12]}
    json.dump(r, open(outp, "w"), indent=1)
    if os.path.exists(tmp):
        os.remove(tmp)
    print(json.dumps(r, indent=1))


if __name__ == "__main__":
    main()
