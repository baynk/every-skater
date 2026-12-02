"""The plan of the place for the game's own pages: an engineering drawing made from what the game loads.

  .venv/bin/python tools/ui/plan_draw.py            writes game/plan/{plan.bin, plan.json, tone.png}
  .venv/bin/python tools/ui/plan_draw.py --look P   and a picture of it at P, as the page draws it
  PLAN_LEVEL=... PLAN_OUT=...                       of another level than the game's, to another place

Run it again whenever the level has changed (game/tests/cases/t34_place.gd says so when it has not been).

Seen from above with everything over CUT metres taken off, as such drawings are: what is cut is drawn heavy, what can be seen
below it lighter the smaller the step it makes, what lies under something dashed, and the slopes by lines of equal height.
plan.bin holds straight pieces as int16 centimetres (x, z, x, z), one class after the other; plan.json says how many of each.
Plan space is the game's own: x to the right (east), z down (south).
"""
import hashlib
import json
import math
import os
import sys

import contourpy
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
LEVEL = os.environ.get("PLAN_LEVEL", os.path.join(ROOT, "game", "level"))
OUT = os.environ.get("PLAN_OUT", os.path.join(ROOT, "game", "plan"))
sys.path.insert(0, os.path.join(ROOT, "tools", "level"))

CUT = 6.9                           # m: two above the plaza, over the balcony, under every roof
BOX = (-54.0, -58.5, 70.0, 40.0)    # x0, z0, x1, z1
PX = 0.05                           # m: the grid things are looked up in
TONE_PX = 0.10                      # m: the soft relief under the lines
STEP = 0.5                          # m between lines of equal height
CLASSES = ["cut", "wall", "step", "fine", "shape", "under"]


def load():
    v = np.fromfile(os.path.join(LEVEL, "col.bin"), dtype="<f4").reshape(-1, 3, 3).astype(float)
    # the land behind the walls is solid too, so that nobody falls out of the world there: it is no part of the place
    keep = np.ones(len(v), bool)
    for o in json.load(open(os.path.join(LEVEL, "col.json")))["objects"]:
        if o["zone"] == "bounds" and o["name"] in ("Ground outside", "Boundary foot", "Boundary screen", "Boundary coping"):
            for a, n in o["ranges"]:
                keep[a:a + n] = False
    return v[keep], json.load(open(os.path.join(LEVEL, "meta.json")))


def height(t, box, px, top):
    """The highest ground below `top` in every cell; NaN where there is none. Only faces that look up."""
    from plan import raster
    x0, z0, x1, z1 = box
    nx, nz = int(round((x1 - x0) / px)), int(round((z1 - z0) / px))
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    L = np.linalg.norm(n, axis=1)
    keep = (t[:, :, 1].max(1) < top) & (t[:, :, 1].min(1) > -9.0) & (L > 1e-9) & (n[:, 1] > 0.03 * L)
    q = t[keep]
    p = np.stack([q[:, :, 0], q[:, :, 2], q[:, :, 1]], axis=2)          # raster wants (right, down, up)
    Z, V = raster(p, np.zeros(len(p), int), x0, z0, nx, nz, px)
    return np.where(V >= 0, Z, np.nan)


def at(Z, x, z, box, px):
    i = np.clip(((x - box[0]) / px).astype(int), 0, Z.shape[1] - 1)
    j = np.clip(((z - box[1]) / px).astype(int), 0, Z.shape[0] - 1)
    return Z[j, i]


def cut_lines(t, h):
    """Where the plane y = h goes through the faces."""
    y = t[:, :, 1]
    m = (y.min(1) < h) & (y.max(1) > h)
    q, s = t[m], y[m] - h
    out = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        f = s[:, a] / np.where(s[:, a] == s[:, b], 1e-9, s[:, a] - s[:, b])
        hit = (s[:, a] < 0) != (s[:, b] < 0)
        out.append(np.where(hit[:, None], q[:, a] + (q[:, b] - q[:, a]) * f[:, None], np.nan))
    P = np.stack(out, 1)
    seg = []
    for r in P:
        e = r[~np.isnan(r[:, 0])]
        if len(e) == 2 and np.hypot(e[0, 0] - e[1, 0], e[0, 2] - e[1, 2]) > 0.02:
            seg.append((e[0, 0], e[0, 2], e[1, 0], e[1, 2]))
    return np.array(seg).reshape(-1, 4)


def creases(t, box):
    """Edges of the mesh where two faces meet at more than 16 degrees, or that have one face only: (ax, ay, az, bx, by, bz)."""
    x0, z0, x1, z1 = box
    mid = t.mean(1)
    t = t[(mid[:, 0] > x0) & (mid[:, 0] < x1) & (mid[:, 2] > z0) & (mid[:, 2] < z1) & (t[:, :, 1].min(1) < CUT) & (t[:, :, 1].min(1) > -9.0)]
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    L = np.linalg.norm(n, axis=1)
    t, n = t[L > 1e-8], (n / np.maximum(L, 1e-12)[:, None])[L > 1e-8]
    key = np.round(t * 500.0).astype(np.int64)                         # 2 mm
    flat = key.reshape(-1, 3)
    _, idx = np.unique(flat, axis=0, return_inverse=True)
    idx = idx.reshape(-1, 3)
    pos = np.zeros((idx.max() + 1, 3))
    pos[idx.ravel()] = t.reshape(-1, 3)
    E, F = [], []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        E.append(np.sort(np.stack([idx[:, a], idx[:, b]], 1), 1))
        F.append(np.arange(len(t)))
    E, F = np.concatenate(E), np.concatenate(F)
    good = E[:, 0] != E[:, 1]
    E, F = E[good], F[good]
    o = np.lexsort((E[:, 1], E[:, 0]))
    E, F = E[o], F[o]
    new = np.r_[True, (E[1:] != E[:-1]).any(1)]
    first = np.where(new)[0]
    count = np.diff(np.r_[first, len(E)])
    keep = []
    cosmin = math.cos(math.radians(16.0))
    for k, c in zip(first, count):
        if c == 2:
            if abs(n[F[k]] @ n[F[k + 1]]) > cosmin and (n[F[k]] @ n[F[k + 1]]) > -0.5:
                continue
        keep.append(k)
    e = E[keep]
    return np.concatenate([pos[e[:, 0]], pos[e[:, 1]]], 1)


def join(seg, snap=0.01):
    """Straight pieces that lie on one line and touch become one; the same piece twice is once."""
    if len(seg) == 0:
        return seg
    d = seg[:, 2:] - seg[:, :2]
    L = np.hypot(d[:, 0], d[:, 1])
    seg, d, L = seg[L > 0.015], d[L > 0.015], L[L > 0.015]
    u = d / L[:, None]
    flip = (u[:, 0] < -1e-6) | ((np.abs(u[:, 0]) <= 1e-6) & (u[:, 1] < 0))
    u[flip] *= -1
    ang = np.round(np.arctan2(u[:, 1], u[:, 0]) / math.radians(0.5)).astype(int)
    off = np.round((seg[:, 0] * -u[:, 1] + seg[:, 1] * u[:, 0]) / 0.02).astype(int)
    s0 = seg[:, 0] * u[:, 0] + seg[:, 1] * u[:, 1]
    s1 = seg[:, 2] * u[:, 0] + seg[:, 3] * u[:, 1]
    lo, hi = np.minimum(s0, s1), np.maximum(s0, s1)
    o = np.lexsort((lo, off, ang))
    out = []
    k = 0
    while k < len(o):
        i = o[k]
        a, b = lo[i], hi[i]
        m = k + 1
        while m < len(o) and ang[o[m]] == ang[i] and off[o[m]] == off[i] and lo[o[m]] <= b + snap:
            b = max(b, hi[o[m]])
            m += 1
        c = seg[i, 0] * -u[i, 1] + seg[i, 1] * u[i, 0]
        p = u[i] * a + np.array([-u[i, 1], u[i, 0]]) * c
        q = u[i] * b + np.array([-u[i, 1], u[i, 0]]) * c
        out.append((p[0], p[1], q[0], q[1]))
        k = m
    return np.array(out).reshape(-1, 4)


def simplify(p, tol):
    """Douglas and Peucker, for lines of equal height."""
    keep = np.zeros(len(p), bool)
    keep[[0, -1]] = True
    stack = [(0, len(p) - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        d = p[b] - p[a]
        L = np.hypot(*d)
        w = p[a + 1:b] - p[a]
        dist = np.abs(w[:, 0] * d[1] - w[:, 1] * d[0]) / L if L > 1e-9 else np.hypot(w[:, 0], w[:, 1])
        k = int(dist.argmax())
        if dist[k] > tol:
            keep[a + 1 + k] = True
            stack += [(a, a + 1 + k), (a + 1 + k, b)]
    return p[keep]


def smooth(Z, r):
    k = np.ones(2 * r + 1) / (2 * r + 1)
    bad = np.isnan(Z)
    W = (~bad).astype(float)
    A = np.where(bad, 0.0, Z)
    for ax in (0, 1):
        A = np.apply_along_axis(lambda q: np.convolve(q, k, "same"), ax, A)
        W = np.apply_along_axis(lambda q: np.convolve(q, k, "same"), ax, W)
    return np.where(bad, np.nan, A / np.maximum(W, 1e-9))


def shape_lines(Z, box, px):
    """Lines of equal height where the ground is neither level nor upright."""
    dz, dx = np.gradient(Z, px)
    sl = np.hypot(dx, dz)
    ok = (sl > math.tan(math.radians(7.0))) & (sl < math.tan(math.radians(82.0)))
    # nothing next to a step
    jump = np.zeros_like(ok)
    for ax in (0, 1):
        d = np.abs(np.diff(Z, axis=ax)) > px * math.tan(math.radians(83.0))
        pad = [(0, 0), (0, 0)]
        pad[ax] = (1, 0)
        jump |= np.pad(d, pad)
        pad[ax] = (0, 1)
        jump |= np.pad(d, pad)
    ok &= ~jump
    M = np.ma.array(np.where(np.isnan(Z), 0.0, Z), mask=~ok | np.isnan(Z))
    xs = box[0] + (np.arange(Z.shape[1]) + 0.5) * px
    zs = box[1] + (np.arange(Z.shape[0]) + 0.5) * px
    gen = contourpy.contour_generator(xs, zs, M)
    out = []
    for h in np.arange(-3.0, CUT, STEP) + 0.12:
        for line in gen.lines(h):
            if np.hypot(*np.diff(line, axis=0).T).sum() < 0.7:
                continue
            q = simplify(line, 0.025)
            out += [(a[0], a[1], b[0], b[1]) for a, b in zip(q[:-1], q[1:])]
    return np.array(out).reshape(-1, 4)


def draw():
    t, meta = load()
    Z = height(t, BOX, PX, CUT)
    cut = join(cut_lines(t, CUT))
    c = creases(t, BOX)
    a, b = c[:, :3], c[:, 3:]
    d = b - a
    L = np.hypot(d[:, 0], d[:, 2])
    # (upright edges are points in a plan)
    k = (L > 0.02) & (np.maximum(a[:, 1], b[:, 1]) < CUT - 0.02)
    a, b, d, L = a[k], b[k], d[k], L[k]
    m = (a + b) / 2
    top = at(Z, m[:, 0], m[:, 2], BOX, PX)
    nx, nz = -d[:, 2] / L, d[:, 0] / L
    s = 0.11
    z1 = at(Z, m[:, 0] + nx * s, m[:, 2] + nz * s, BOX, PX)
    z2 = at(Z, m[:, 0] - nx * s, m[:, 2] - nz * s, BOX, PX)
    roof = np.fmax(top, np.fmax(z1, z2))
    over = roof - m[:, 1]
    seen = ~(over > 0.06)
    # the foot of a step is seen too: it has the step's height between its two sides
    drop = np.abs(np.nan_to_num(z1, nan=-9.0) - np.nan_to_num(z2, nan=-9.0))
    low = np.fmin(z1, z2)
    foot = np.abs(m[:, 1] - low) < 0.06
    seen |= foot & ~(top - m[:, 1] > 0.45)
    flat = np.c_[a[:, 0], a[:, 2], b[:, 0], b[:, 2]]
    inside = ~np.isnan(z1) | ~np.isnan(z2)
    cls = {"cut": cut}
    cls["wall"] = join(flat[seen & inside & (drop > 0.95)])
    cls["step"] = join(flat[seen & inside & (drop > 0.24) & (drop <= 0.95)])
    cls["fine"] = join(flat[seen & inside & (drop <= 0.24)])
    cls["shape"] = shape_lines(smooth(Z, 1), BOX, PX)
    # under something: only what makes a step of its own down there
    u = ~seen & inside & (over > 0.9) & (over < 6.0)
    n_low = []
    under = flat[u]
    hh = m[u, 1]
    inn = np.zeros(len(under), bool)
    for v in meta.get("volumes", []):
        if v.get("reverb") in ("tunnel", "pipe"):
            bx = v["box"]
            mx, mz = (under[:, 0] + under[:, 2]) / 2, (under[:, 1] + under[:, 3]) / 2
            inn |= (mx > bx[0][0] - 0.4) & (mx < bx[1][0] + 0.4) & (mz > bx[0][2] - 0.4) & (mz < bx[1][2] + 0.4) & (hh > bx[0][1] - 0.5) & (hh < bx[1][1] + 0.2)
    cls["under"] = join(under[inn & (np.hypot(under[:, 2] - under[:, 0], under[:, 3] - under[:, 1]) > 0.05)])
    cls["under"] = cls["under"][np.hypot(cls["under"][:, 2] - cls["under"][:, 0], cls["under"][:, 3] - cls["under"][:, 1]) > 0.5]
    return t, meta, Z, cls


def tone(Z):
    """Soft relief, light from the north-west, higher ground a little lighter."""
    r = int(round(TONE_PX / PX))
    h, w = Z.shape[0] // r, Z.shape[1] // r
    q = Z[:h * r, :w * r].reshape(h, r, w, r)
    with np.errstate(all="ignore"):
        import warnings
        warnings.simplefilter("ignore")
        S = np.nanmean(np.nanmean(q, axis=3), axis=1)
    cover = np.mean(~np.isnan(q), axis=(1, 3))
    ok = ~np.isnan(S)
    F = np.where(ok, S, 0.0)
    dz, dx = np.gradient(F, TONE_PX)
    dz, dx = np.where(ok, np.clip(dz, -3, 3), 0), np.where(ok, np.clip(dx, -3, 3), 0)
    n = np.sqrt(1 + dx * dx + dz * dz)
    # light from x -, z - (north-west), 45 degrees up
    s = (dx * 0.5 + dz * 0.5 + 0.7071) / n / 0.7071
    v = 0.40 + 0.20 * np.clip((F + 1.0) / 6.5, 0, 1) + 0.42 * (np.clip(s, 0.0, 1.6) - 1.0)
    L = (np.clip(v, 0.04, 1.0) * 255).astype(np.uint8)
    A = (np.clip(cover, 0, 1) * 255).astype(np.uint8)
    return Image.merge("LA", (Image.fromarray(L), Image.fromarray(A)))


def look(path, cls, tn, meta):
    k = 18.0
    W, H = int((BOX[2] - BOX[0]) * k), int((BOX[3] - BOX[1]) * k)
    im = Image.new("RGB", (W, H), (22, 20, 18))
    t2 = tn.resize((W, H), Image.BICUBIC)
    L, A = t2.split()
    cream = Image.new("RGB", (W, H), (241, 236, 223))
    mask = Image.fromarray((np.asarray(L).astype(float) * np.asarray(A).astype(float) / 255 * 0.42).astype(np.uint8))
    im.paste(cream, (0, 0), mask)
    dr = ImageDraw.Draw(im, "RGBA")
    style = {"shape": (70, 1), "fine": (90, 1), "step": (150, 1), "wall": (210, 2), "cut": (255, 3), "under": (90, 1)}
    for c in ("under", "shape", "fine", "step", "wall", "cut"):
        al, wd = style[c]
        for s in cls[c]:
            p = [((s[0] - BOX[0]) * k, (s[1] - BOX[1]) * k), ((s[2] - BOX[0]) * k, (s[3] - BOX[1]) * k)]
            if c == "under":
                ln = math.hypot(p[1][0] - p[0][0], p[1][1] - p[0][1])
                q = 0.0
                while q < ln:
                    a, b = q / ln, min(1.0, (q + 8) / ln)
                    dr.line([(p[0][0] + (p[1][0] - p[0][0]) * a, p[0][1] + (p[1][1] - p[0][1]) * a), (p[0][0] + (p[1][0] - p[0][0]) * b, p[0][1] + (p[1][1] - p[0][1]) * b)], fill=(241, 236, 223, al), width=wd)
                    q += 14
            else:
                dr.line(p, fill=(241, 236, 223, al), width=wd)
    im.save(path, quality=90)


def main():
    t, meta, Z, cls = draw()
    tn = tone(Z)
    os.makedirs(OUT, exist_ok=True)
    buf = b""
    counts = []
    for c in CLASSES:
        q = np.round(cls[c] * 100.0)
        q = q[np.hypot(q[:, 2] - q[:, 0], q[:, 3] - q[:, 1]) >= 2]
        q = np.clip(q, -32000, 32000).astype("<i2")
        counts.append([c, len(q)])
        buf += q.tobytes()
    open(os.path.join(OUT, "plan.bin"), "wb").write(buf)
    tn.save(os.path.join(OUT, "tone.png"), optimize=True)
    md5 = hashlib.md5(open(os.path.join(LEVEL, "col.bin"), "rb").read()).hexdigest()
    json.dump({"level": md5, "box": list(BOX), "classes": counts, "cut": CUT}, open(os.path.join(OUT, "plan.json"), "w"))
    print(counts, os.path.getsize(os.path.join(OUT, "plan.bin")), os.path.getsize(os.path.join(OUT, "tone.png")))
    if "--look" in sys.argv:
        look(sys.argv[sys.argv.index("--look") + 1], cls, tn, meta)


if __name__ == "__main__":
    main()
