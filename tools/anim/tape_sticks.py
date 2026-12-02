#!/usr/bin/env python3
"""Airs of saved runs as stick figures, two states of the body under each other, from the game's own camera (cut out round him), from the side (along the coping). Two seconds, no card.

    tape_sticks.py OUT.jpg --dirs OLD,NEW --tape NAME --at 97.10 [--from -0.6 --to 0.5] [--fps 12] [--views cam,side,front] [--size 170]

The joints come from game/tests/tape_airs.gd. --from is before the lip, --to after the wheels (seconds).
"""
import argparse
import json
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SEG = [("LUL", "LLL", 'l'), ("LLL", "LF", 'l'), ("RUL", "RLL", 'r'), ("RLL", "RF", 'r'), ("HIPS", "CHEST", 't'), ("CHEST", "NECK", 't'), ("LUA", "RUA", 't'), ("LUL", "RUL", 't'),
       ("LUA", "LLA", 'L'), ("LLA", "LH", 'L'), ("RUA", "RLA", 'R'), ("RLA", "RH", 'R')]
COL = {'l': (40, 80, 190), 'r': (120, 160, 245), 't': (60, 60, 60), 'L': (190, 60, 30), 'R': (250, 160, 60)}
WID = {'l': 7, 'r': 7, 't': 9, 'L': 5, 'R': 5}


def load(d, tape):
    return json.load(open(os.path.join(d, tape + ".json")))


def air_at(d, at):
    return min(d["airs"], key=lambda a: abs(a["t0"] - at))


class Cam:
    def __init__(self, o, x, y, z, fov):
        self.o, self.x, self.y, self.z = [np.array(v, float) for v in (o, x, y, z)]
        self.f = 1.0 / math.tan(math.radians(fov) / 2)

    def px(self, p):
        v = np.array(p, float) - self.o
        d = -v @ self.z
        d = max(d, 0.1)
        return np.array([v @ self.x / d * self.f, -v @ self.y / d * self.f]), d


class Side:
    def __init__(self, at, x, y):
        self.o, self.x, self.y = np.array(at, float), np.array(x, float), np.array(y, float)
        self.z = np.cross(self.x, self.y)

    def px(self, p):
        v = np.array(p, float) - self.o
        return np.array([v @ self.x, -v @ self.y]), 10.0 - v @ self.z


def draw(dr, r, cam, box, scale, mid):
    x0, y0, w, h = box
    def P(k):
        q, d = cam.px(r[k])
        return (x0 + w / 2 + (q[0] - mid[0]) * scale, y0 + h / 2 + (q[1] - mid[1]) * scale), d
    it = []
    for a, b, c in SEG:
        pa, da = P(a)
        pb, db = P(b)
        it.append(((da + db) / 2, "seg", pa, pb, c))
    pa, da = P("B0")
    pb, db = P("B1")
    it.append(((da + db) / 2, "brd", pa, pb, None))
    ph, dh = P("HEAD")
    hf = [r["HEAD"][i] + 0.10 * [0, 1, 0][i] + 0.0 for i in range(3)]
    q, d = cam.px(hf)
    c = (x0 + w / 2 + (q[0] - mid[0]) * scale, y0 + h / 2 + (q[1] - mid[1]) * scale)
    nz = [hf[i] + 0.2 * r["HF"][i] for i in range(3)]
    q2, d2 = cam.px(nz)
    n = (x0 + w / 2 + (q2[0] - mid[0]) * scale, y0 + h / 2 + (q2[1] - mid[1]) * scale)
    it.append((d, "head", c, n, None))
    for e in sorted(it, key=lambda e: -e[0]):
        if e[1] == "seg":
            dr.line([e[2], e[3]], fill=COL[e[4]], width=WID[e[4]])
            dr.ellipse([e[3][0] - 2, e[3][1] - 2, e[3][0] + 2, e[3][1] + 2], fill=COL[e[4]])
        elif e[1] == "brd":
            dr.line([e[2], e[3]], fill=(0, 0, 0), width=5)
            dr.ellipse([e[2][0] - 4, e[2][1] - 4, e[2][0] + 4, e[2][1] + 4], fill=(0, 150, 0))
        else:
            k = 0.12 * scale if isinstance(cam, Side) else 0.12 * scale * cam.f / e[0]
            dr.ellipse([e[2][0] - k, e[2][1] - k, e[2][0] + k, e[2][1] + k], fill=(230, 200, 170), outline=(60, 60, 60))
            dr.line([e[2], e[3]], fill=(200, 0, 120), width=3)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--dirs", required=True)
    ap.add_argument("--tape", required=True)
    ap.add_argument("--at", type=float, required=True)
    ap.add_argument("--from", dest="fr", type=float, default=-0.6)
    ap.add_argument("--to", type=float, default=0.5)
    ap.add_argument("--fps", type=float, default=12.0)
    ap.add_argument("--views", default="side,cam")
    ap.add_argument("--size", type=int, default=150)
    ap.add_argument("--cols", type=int, default=16)
    a = ap.parse_args()
    ds = a.dirs.split(",")
    A = [air_at(load(d, a.tape), a.at) for d in ds]
    f0 = A[0]["frames"]
    n0 = A[0]["n0"]
    t0 = A[0]["t0"]
    step = int(round(60 / a.fps))
    idx = [i for i in range(len(f0)) if a.fr <= f0[i]["t"] - t0 <= A[0]["T"] + a.to and (i - n0) % step == 0]
    # the side: along the coping (from the wall's normal at the lip), or beside the way he goes
    up = np.array(f0[max(n0 - 2, 0)]["up"])
    v = np.array(f0[n0]["vel"])
    if up[1] < 0.8:
        y = np.array([0, 1, 0.0])
        out = np.array([up[0], 0, up[2]])
        out /= np.linalg.norm(out)
        xs = out          # into the bowl is to the right
    else:
        xs = np.array([v[0], 0, v[2]])
        xs /= max(np.linalg.norm(xs), 1e-6)
    sz = a.size
    vs = a.views.split(",")
    cols = a.cols
    lines = math.ceil(len(idx) / cols)
    H = int(sz * 1.25)
    im = Image.new("RGB", (cols * sz, lines * (len(vs) * len(ds) * H + 18)), (255, 255, 255))
    dr = ImageDraw.Draw(im)
    for k, i in enumerate(idx):
        cx = (k % cols) * sz
        ly = (k // cols) * (len(vs) * len(ds) * H + 18)
        r0 = f0[i]
        dr.text((cx + 4, ly + 2), "%+.2f  -%.2f" % (r0["t"] - t0, A[0]["T"] - (r0["t"] - t0)), fill=(0, 0, 0))
        row = 0
        for vw in vs:
            for j, B in enumerate(A):
                jj = i - n0 + B["n0"]
                if jj < 0 or jj >= len(B["frames"]):
                    continue
                r = B["frames"][jj]
                y0 = ly + 16 + row * H
                box = (cx, y0, sz, H)
                dr.rectangle([cx, y0, cx + sz - 2, y0 + H - 2], fill=(246, 246, 246) if j == 0 else (228, 240, 228))
                mid0 = (np.array(r0["HIPS"]) + 0 * np.array(r0["B0"]))
                if vw == "cam":
                    c = r0["cam"]
                    cam = Cam(*c)
                    q, d = cam.px(mid0)
                    draw(dr, r, cam, box, sz * 0.42 * d / cam.f, q)
                else:
                    if vw == "side":
                        cam = Side(mid0, xs, (0, 1, 0))
                    elif vw == "above":
                        # (from above the bowl and before the wall, looking down on man, lip and the wall he comes back to)
                        z_ = xs * 0.45 + np.array([0.0, 0.9, 0.0])
                        z_ = z_ / np.linalg.norm(z_)
                        x_ = np.cross((0.0, 1.0, 0.0), xs)
                        cam = Side(mid0, x_, np.cross(z_, x_))
                    else:
                        zz = np.cross(xs, (0, 1, 0))
                        cam = Side(mid0, zz, (0, 1, 0))
                    draw(dr, r, cam, box, sz * 0.42, np.zeros(2))
                    # the wall: the board's normal of the simulation
                    u = np.array(r["up"])
                    o = cam.px(np.array(r0["HIPS"]))[0]
                row += 1
    im.save(a.out, quality=88)


if __name__ == "__main__":
    main()
