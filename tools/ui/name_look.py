"""The name on the title, over every start that can be chosen there (each is seen from its own place): pictures, and how far the logo stands out from what is round its letters.

  .venv/bin/python tools/ui/name_look.py COPY OUT [--size 1280x720] [--port 7935] [--as 1] [--shade 0.55] [--starts 12]

The contrast is WCAG's, of the logo's warm white against every point of the picture inside its box that is none of its letters (a point of the letters' edge belongs to neither): how many are 3:1 and more
(what large letters want), how many 4.5:1, and the worst tenth. Drawn without a window."""
import argparse
import os
import signal
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def lin(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


L = [lin(i) for i in range(256)]


def lum(p):
    return 0.2126 * L[p[0]] + 0.7152 * L[p[1]] + 0.0722 * L[p[2]]


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7935)
    a.add_argument("--as", dest="as_", type=int, default=1)
    a.add_argument("--shade", type=float, default=-1.0)
    a.add_argument("--starts", type=int, default=12)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    play.PORT = o.port
    os.makedirs(o.out, exist_ok=True)
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])
    mask = Image.open(os.path.join(ROOT, "design/every/every-logo-black.png")).split()[-1]
    w0 = mask.size
    white = lum((255, 254, 251))
    files = []
    try:
        n = 0
        while g.cmd(cmd="state")["state"]["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        g.step(60)
        g.cmd(cmd="call", method="test_name", args=[o.as_, o.shade])
        g.step(4)
        for k in range(o.starts):
            p = os.path.abspath(os.path.join(o.out, "start_%02d_%d_%s.jpg" % (k, o.as_, o.size)))
            g.shot(p)
            g.cmd(cmd="call", method="test_texts", args=[True])
            g.step(3)
            t = g.cmd(cmd="call", method="test_texts", args=[False])
            t = t.get("value", t.get("result", t))
            t = t if isinstance(t, list) else []
            e = next((x for x in t if x[0] == "EVERY"), None)
            files.append((p, e, next((x for x in t if x[0] == "SKATER"), None)))
            g.key("d", True)
            g.step(3)
            g.key("d", False)
            g.step(50)
        size = g.cmd(cmd="call", method="test_size", args=[])
        print("size", size)
    finally:
        try:
            g.s.settimeout(5)
            g.cmd(cmd="quit")
        except BaseException:
            pass
        try:
            g.proc.wait(8)
        except BaseException:
            g.proc.kill()
    def told(c, m, what, p):
        rs = []
        for yy in range(0, c.size[1], 2):
            for xx in range(0, c.size[0], 2):
                if m.getpixel((xx, yy)) < 5 and max(m.getpixel((min(c.size[0] - 1, max(0, xx + dx)), min(c.size[1] - 1, max(0, yy + dy)))) for dx in (-3, 3) for dy in (-3, 3)) < 5:
                    rs.append((white + 0.05) / (lum(c.getpixel((xx, yy))) + 0.05))
        rs.sort()
        print("%s, %s: 3:1 and more %.0f %%, 4.5:1 and more %.0f %%, the worst tenth %.1f" % (os.path.basename(p), what, 100.0 * sum(r >= 3 for r in rs) / len(rs), 100.0 * sum(r >= 4.5 for r in rs) / len(rs), rs[len(rs) // 10]))

    for p, e, s in files:
        im = Image.open(p).convert("RGB")
        if e is None:
            print(os.path.basename(p), "no logo found")
            continue
        k = im.size[0] / max(1920.0, 1920.0 * (im.size[0] / im.size[1]) / (16 / 9.0)) if im.size[0] / im.size[1] > 16 / 9.0 else im.size[0] / 1920.0
        if im.size[0] / im.size[1] > 16 / 9.0:
            k = im.size[1] / 1080.0
        x, y, w, h = [v * k for v in e[1:5]]
        box = (int(x), int(y), int(x + w), int(y + h))
        m = mask.resize((box[2] - box[0], box[3] - box[1]), Image.LANCZOS)
        c = im.crop(box)
        told(c, m, "EVERY", p)
        if s is not None:
            # (the other word: its letters as the type has them)
            x, y, w, h = [v * k for v in s[1:5]]
            size = float(s[6]) * k
            f = ImageFont.truetype(os.path.join(ROOT, "game/fonts/DINishCondensed-Medium.ttf"), int(round(size)))
            box = (int(x) - 4, int(y) - 4, int(x + w) + 4, int(y + h) + 4)
            m = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
            # (its line of writing: as the logo's)
            base = (e[2] + e[4] * 221.06 / 278.28) * k
            ImageDraw.Draw(m).text((x - box[0], base - box[1]), "SKATER", font=f, fill=255, anchor="ls")
            told(im.crop(box), m, "SKATER", p)


main()
