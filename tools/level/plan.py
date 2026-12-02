"""Pictures of the level.

  .venv/bin/python tools/level/plan.py               the labelled plan and the undercroft plan (work/level/plan.png, plan_under.png)
  .venv/bin/python tools/level/plan.py --shots       perspective pictures from inside the engine (work/level/pics/*.png) and contact sheets
  .venv/bin/python tools/level/plan.py --shots basin,hall_pit1
  .venv/bin/python tools/level/plan.py --level DIR --out DIR       the two plans of a level that is built elsewhere

The plan is drawn from what the game loads (game/level/col.bin, edges.json, meta.json), seen from above with everything
over 7.5 m left off. Perspective pictures need a window: level_view.tscn opens one, saves the pictures and quits.
Camera positions are in shots.py.
"""
import json
import math
import os
import subprocess
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt                     # noqa: E402
import numpy as np                                  # noqa: E402
from PIL import Image, ImageDraw                    # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
LEVEL = os.path.abspath(sys.argv[sys.argv.index("--level") + 1]) if "--level" in sys.argv else os.path.join(ROOT, "game", "level")
WORK = os.path.abspath(sys.argv[sys.argv.index("--out") + 1]) if "--out" in sys.argv else os.path.join(ROOT, "work", "level")
sys.path.insert(0, HERE)

TINT = {"smooth": (0.62, 0.62, 0.61), "concrete": (0.55, 0.53, 0.49), "brick": (0.60, 0.36, 0.29), "granite": (0.60, 0.61, 0.64), "tile": (0.62, 0.66, 0.60),
        "wood": (0.55, 0.42, 0.28), "steel": (0.36, 0.40, 0.47), "rough": (0.40, 0.42, 0.36), "leaves": (0.45, 0.36, 0.16), "grass": (0.40, 0.46, 0.30), "gravel": (0.52, 0.49, 0.44),
        "asphalt": (0.40, 0.40, 0.41)}
LINE = {"ledge": ("#e07a10", 1.1), "rail": ("#d0102a", 1.8), "coping": ("#1478c8", 1.1), "kerb": ("#b8a000", 0.5)}


def load():
    col = json.load(open(os.path.join(LEVEL, "col.json")))
    v = np.fromfile(os.path.join(LEVEL, "col.bin"), dtype="<f4").reshape(-1, 3, 3)
    t = np.stack([v[:, :, 0], -v[:, :, 2], v[:, :, 1]], axis=2)       # plan space: x east, y north, z up
    surf = np.zeros(len(t), int)
    names = list(col["surfaces"])
    for k, nm in enumerate(names):
        a, n = col["surfaces"][nm]
        surf[a:a + n] = k
    return t, surf, names, json.load(open(os.path.join(LEVEL, "edges.json"))), json.load(open(os.path.join(LEVEL, "meta.json")))


def raster(t, val, x0, y0, nx, ny, px):
    """Height field seen from above: z-buffer of triangles, and val of the triangle on top (-1 where there is none)."""
    Z = np.full(nx * ny, -1e9)
    V = np.full(nx * ny, -1, int)
    p = np.empty((len(t), 3, 2))
    p[:, :, 0], p[:, :, 1] = (t[:, :, 0] - x0) / px - 0.5, (t[:, :, 1] - y0) / px - 0.5
    lo = np.clip(np.ceil(p.min(1) - 1e-6), 0, [nx - 1, ny - 1]).astype(int)
    hi = np.clip(np.floor(p.max(1) + 1e-6), 0, [nx - 1, ny - 1]).astype(int)
    size = (hi - lo + 1).max(1)
    a, b, c = p[:, 0], p[:, 1], p[:, 2]
    det = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
    good = np.abs(det) > 1e-9

    def put(ix, gx, gy):
        # gx, gy: (n, m) pixel positions for the triangles ix
        A, B, C, D = a[ix], b[ix], c[ix], det[ix][:, None]
        u = ((gx - A[:, :1]) * (C[:, 1:] - A[:, 1:]) - (C[:, :1] - A[:, :1]) * (gy - A[:, 1:])) / D
        w = ((B[:, :1] - A[:, :1]) * (gy - A[:, 1:]) - (gx - A[:, :1]) * (B[:, 1:] - A[:, 1:])) / D
        ok = (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6) & (gx <= hi[ix][:, :1]) & (gy <= hi[ix][:, 1:])
        z = t[ix, 0, 2][:, None] + u * (t[ix, 1, 2] - t[ix, 0, 2])[:, None] + w * (t[ix, 2, 2] - t[ix, 0, 2])[:, None]
        k = (gy * nx + gx)[ok]
        zz, vv = z[ok], np.repeat(val[ix][:, None], gx.shape[1], 1)[ok]
        o = np.argsort(zz, kind="stable")
        k, zz, vv = k[o], zz[o], vv[o]
        up = zz > Z[k]
        k, zz, vv = k[up], zz[up], vv[up]
        Z[k], V[k] = zz, vv                          # the last one written is the highest
    for s in (2, 4, 8, 16, 32):
        ix = np.where(good & (size <= s) & (size > s // 2 if s > 2 else size > 0))[0]
        for q in range(0, len(ix), 60000):
            i = ix[q:q + 60000]
            ox, oy = np.meshgrid(np.arange(s), np.arange(s))
            put(i, lo[i][:, :1] + ox.reshape(1, -1), lo[i][:, 1:] + oy.reshape(1, -1))
    for i in np.where(good & (size > 32))[0]:
        gx, gy = np.meshgrid(np.arange(lo[i, 0], hi[i, 0] + 1), np.arange(lo[i, 1], hi[i, 1] + 1))
        put(np.array([i]), gx.reshape(1, -1), gy.reshape(1, -1))
    return Z.reshape(ny, nx), V.reshape(ny, nx)


def base(ax, t, surf, names, box, top, px=0.05, low=-9.0):
    x0, y0, x1, y1 = box
    nx, ny = int(round((x1 - x0) / px)), int(round((y1 - y0) / px))
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    L = np.linalg.norm(n, axis=1)
    keep = (t[:, :, 2].max(1) < top) & (t[:, :, 2].min(1) > low) & (L > 0) & (n[:, 2] > 0.03 * L)
    Z, V = raster(t[keep], surf[keep], x0, y0, nx, ny, px)
    img = np.ones((ny, nx, 3)) * np.array([0.93, 0.92, 0.90])
    tab = np.array([TINT.get(k, (0.5, 0.5, 0.5)) for k in names])
    ok = V >= 0
    img[ok] = tab[V[ok]]
    zz = np.where(ok, Z, np.nan)
    gy, gx = np.gradient(np.where(ok, Z, 0.0), px)
    nz = 1 / np.sqrt(1 + gx ** 2 + gy ** 2)
    az, el = math.radians(315.0), math.radians(45.0)
    s = (-gx * math.sin(az) * math.cos(el) - gy * math.cos(az) * math.cos(el) + math.sin(el)) * nz
    shade = np.clip(0.35 + 0.92 * s, 0.25, 1.35)
    hgt = np.clip((np.nan_to_num(zz, nan=0.0) + 1.0) / 6.5, 0, 1)
    img = np.where(ok[:, :, None], np.clip(img * (0.72 + 0.36 * hgt[:, :, None]) * shade[:, :, None], 0, 1), img)
    ax.imshow(img, origin="lower", extent=(x0, x1, y0, y1), interpolation="bilinear", zorder=0)
    # walls: upright faces more than 2 m tall
    up = (np.abs(n[:, 2]) < 0.1 * L) & (t[:, :, 2].max(1) - t[:, :, 2].min(1) > 1.6) & (t[:, :, 2].min(1) < top - 1.0) & (t[:, :, 2].max(1) > low)
    w = t[up]
    inside = (w[:, :, 0].max(1) > x0) & (w[:, :, 0].min(1) < x1) & (w[:, :, 1].max(1) > y0) & (w[:, :, 1].min(1) < y1)
    w = w[inside]
    seg = []
    for q in w:
        d = [(np.hypot(*(q[i, :2] - q[j, :2])), i, j) for i, j in ((0, 1), (1, 2), (0, 2))]
        m = max(d)
        if m[0] > 0.02:
            seg.append((q[m[1], :2], q[m[2], :2]))
    from matplotlib.collections import LineCollection
    ax.add_collection(LineCollection(seg, colors="#1c1a18", linewidths=0.5, zorder=2))
    return np.where(ok, Z, np.nan), (x0, y0, px)


def edges_on(ax, edges, zlo=-9.0, zhi=9.0, box=None, seen=None):
    """Grind edges; those with something over them (seen: the height field) are drawn thin and dotted."""
    for e in edges:
        p = np.array(e["pts"])
        x, y, z = p[:, 0], -p[:, 2], p[:, 1]
        if z.mean() < zlo or z.mean() > zhi:
            continue
        if box and not ((x > box[0]) & (x < box[2]) & (y > box[1]) & (y < box[3])).any():
            continue
        c, lw = LINE.get(e["kind"], ("#333333", 0.6))
        under = False
        if seen is not None:
            Z, (x0, y0, px) = seen
            i, j = np.clip(((x - x0) / px).astype(int), 0, Z.shape[1] - 1), np.clip(((y - y0) / px).astype(int), 0, Z.shape[0] - 1)
            under = np.mean(np.nan_to_num(Z[j, i], nan=-9) > z + 1.0) > 0.5
        ax.plot(x, y, ":" if under else "-", color=c, lw=lw * (0.6 if under else 1.0), zorder=3, solid_capstyle="butt", alpha=0.6 if under else 1.0)


BIG = {"plaza", "doubleset", "forecourt", "elbow", "basin", "penstocks", "hall", "terrace", "channel", "spillway", "haulroad", "outfall", "fishladder"}


def labels(ax, meta, zones=True, zlo=-9.0, zhi=12.0, box=None, size=4.6):
    used = []
    for s in meta["spots"]:
        x, y, z = s["pos"][0], -s["pos"][2], s["pos"][1]
        if not (zlo <= z <= zhi) or (box and not (box[0] < x < box[2] and box[1] < y < box[3])):
            continue
        if s["kind"] in ("tree", "scenery"):
            continue
        yy = y
        for _ in range(12):                          # keep names off one another
            if all(abs(yy - b) > 0.62 or abs(x - a) > (len(s["name"]) + n) * 0.22 for a, b, n in used):
                break
            yy -= 0.64
        used.append((x, yy, len(s["name"])))
        ax.text(x, yy, s["name"], fontsize=size, ha="center", va="center", color="#101010", zorder=6,
                bbox=dict(boxstyle="round,pad=0.10", fc=(1, 1, 1, 0.62), ec="none"))
    if zones:
        for z in meta["zones"]:
            if z["name"] not in BIG or not z["area"]:
                continue
            a = np.array(z["area"])
            ax.plot(np.r_[a[:, 0], a[0, 0]], -np.r_[a[:, 1], a[0, 1]], "--", color="#ffffff", lw=0.5, alpha=0.7, zorder=4)


def spawns(ax, meta, zlo=-9.0, zhi=12.0, box=None):
    for k, s in enumerate(meta["spawns"]):
        x, y, z = s["pos"][0], -s["pos"][2], s["pos"][1]
        if not (zlo <= z <= zhi) or (box and not (box[0] < x < box[2] and box[1] < y < box[3])):
            continue
        ax.annotate("", (x + 2.0 * s["dir"][0], y - 2.0 * s["dir"][2]), (x, y), arrowprops=dict(arrowstyle="-|>", color="#0a6b2d", lw=1.3), zorder=7)
        ax.text(x, y, "%d" % (k + 1), fontsize=5.5, color="white", ha="center", va="center", zorder=8, bbox=dict(boxstyle="circle,pad=0.18", fc="#0a6b2d", ec="none"))


def plan():
    t, surf, names, edges, meta = load()
    box = (-54.0, -40.0, 70.0, 58.0)
    fig = plt.figure(figsize=(27, 22.5))
    ax = fig.add_axes([0.03, 0.03, 0.96, 0.94])
    seen = base(ax, t, surf, names, box, 7.5)
    edges_on(ax, edges, zlo=-9, zhi=8, seen=seen)
    labels(ax, meta, zlo=0.2)
    spawns(ax, meta)
    for g in meta["gaps"]:
        def mid(k):
            if k + "_box" in g:
                b = g[k + "_box"]
                return (b[0][0] + b[1][0]) / 2, -(b[0][2] + b[1][2]) / 2
            for s in meta["spots"]:
                if s["group"] == g.get(k + "_group"):
                    return s["pos"][0], -s["pos"][2]
        a, b = mid("from"), mid("to")
        if a and b and math.hypot(a[0] - b[0], a[1] - b[1]) > 0.5:
            ax.annotate("", b, a, arrowprops=dict(arrowstyle="->", color="#7a1fa2", lw=0.9, ls="--", alpha=0.8), zorder=5)
    ax.set_xlim(box[0], box[2])
    ax.set_ylim(box[1], box[3])
    ax.set_aspect("equal")
    ax.set_xticks(range(-50, 71, 5))
    ax.set_yticks(range(-35, 58, 5))
    ax.grid(color="white", lw=0.25, alpha=0.5, zorder=1)
    ax.tick_params(labelsize=7)
    ax.set_title("Tailrace, plan in metres: x east, y north. Orange ledges, red rails, blue copings, yellow kerbs, green numbered spawns, purple named gaps; %d edges, %.0f m"
                 % (len(edges), sum(np.linalg.norm(np.diff(np.array(e["pts"]), axis=0), axis=1).sum() for e in edges)), fontsize=12)
    for k, s in enumerate(meta["spawns"]):
        ax.text(box[0] + 1.0 + 9.0 * (k // 6), 56.6 - 0.95 * (k % 6), "%d %s" % (k + 1, s["name"]), fontsize=6.5, color="#0a6b2d", zorder=9)
    fig.savefig(os.path.join(WORK, "plan.png"), dpi=150)
    plt.close(fig)
    # the undercroft and the pits, under the terrace and the hall floor
    box = (-10.0, -17.0, 49.0, 2.0)
    fig = plt.figure(figsize=(22, 8))
    ax = fig.add_axes([0.03, 0.05, 0.96, 0.88])
    base(ax, t, surf, names, box, 2.0)
    edges_on(ax, edges, zlo=-9, zhi=1.6, box=box)
    labels(ax, meta, zones=False, zlo=-2.0, zhi=1.6, box=box, size=7)
    spawns(ax, meta, zhi=1.5, box=box)
    ax.set_xlim(box[0], box[2])
    ax.set_ylim(box[1], box[3])
    ax.set_aspect("equal")
    ax.grid(color="white", lw=0.25, alpha=0.5)
    ax.set_title("The undercroft: everything below 2 m", fontsize=12)
    fig.savefig(os.path.join(WORK, "plan_under.png"), dpi=110)
    plt.close(fig)
    print("saved", os.path.join(WORK, "plan.png"), os.path.join(WORK, "plan_under.png"))


def shots(only):
    import shots as S
    out = os.path.join(WORK, "pics")
    os.makedirs(out, exist_ok=True)
    todo = {k: v for k, v in S.SHOTS.items() if not only or any(k.startswith(o) for o in only)}
    g = lambda p: [float(p[0]), float(p[2]), float(-p[1])]
    lst = []
    for nm, (eye, at, lens) in todo.items():
        h = 2 * math.atan(18.0 / lens)
        lst.append({"name": nm, "pos": g(eye), "look": g(at), "fov": math.degrees(2 * math.atan(math.tan(h / 2) * 9 / 16))})
    js = os.path.join(out, "shots.json")
    json.dump(lst, open(js, "w"), indent=1)
    # the engine draws what it last imported, not the glb files themselves
    subprocess.run(["godot", "--headless", "--path", os.path.join(ROOT, "game"), "--import"], capture_output=True, timeout=900)
    r = subprocess.run(["godot", "--path", os.path.join(ROOT, "game"), "res://level/level_view.tscn", "--resolution", "1600x900", "--", "--shots=" + js, "--out=" + out, "--figures"],
                       capture_output=True, text=True, timeout=600)
    open(os.path.join(out, "shots.log"), "w").write(r.stdout + r.stderr)
    have = [nm for nm in todo if os.path.exists(os.path.join(out, nm + ".png"))]
    print("%d of %d pictures in %s" % (len(have), len(todo), out))
    for k in range(0, len(have), 6):
        sheet(out, have[k:k + 6], os.path.join(out, "%s_%02d.jpg" % ("some" if only else "sheet", k // 6 + 1)))


def sheet(d, names, path, w=960):
    h = w * 9 // 16
    im = Image.new("RGB", (2 * w, 3 * h))
    dr = ImageDraw.Draw(im)
    for k, nm in enumerate(names):
        q = Image.open(os.path.join(d, nm + ".png")).convert("RGB").resize((w, h), Image.LANCZOS)
        x, y = (k % 2) * w, (k // 2) * h
        im.paste(q, (x, y))
        dr.rectangle((x, y, x + 8 + 8 * len(nm), y + 18), fill=(0, 0, 0))
        dr.text((x + 5, y + 3), nm, fill=(255, 255, 255))
    im.save(path, quality=88)


if __name__ == "__main__":
    if "--shots" in sys.argv:
        k = sys.argv.index("--shots") + 1
        shots(sys.argv[k].split(",") if len(sys.argv) > k else [])
    else:
        plan()
