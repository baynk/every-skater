#!/usr/bin/env python3
"""Pictures of any motion of the game without a window: the game's own code played headless (dump.gd), drawn by Blender (draw.py). See README.md.

    plain.py OUT.jpg --snap NAME --move "ollie" --side --every 2 --frames 24 --cols 6
    plain.py OUT.jpg --snap NAME --tape rounds/01/critic/tapes/run_12.json --from 2.9 --secs 4 --cam game --every 6 --cols 6
    plain.py OUT.jpg --snap NAME --move "ledge board" --close --orbit 60
    plain.py OUT.jpg --snap NEW --against OLD --move push --side            before/after
    plain.py OUT.mp4 ... --mp4                                              a film at 60 pictures a second
    plain.py --list [--snap NAME]                                           the moves there are
"""
import argparse
import ast
import fcntl
import hashlib
import json
import math
import os
import re
import shutil
import subprocess
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
import body

WORK = os.path.join(ROOT, "work", "plain")
SURF = {"granite": (0.40, 0.40, 0.41), "steel": (0.22, 0.23, 0.25), "brick": (0.34, 0.27, 0.23), "wood": (0.36, 0.30, 0.22), "plank": (0.36, 0.30, 0.22),
        "grass": (0.24, 0.29, 0.19), "dirt": (0.30, 0.26, 0.21), "water": (0.16, 0.22, 0.26), "glass": (0.30, 0.35, 0.36)}
GREY = (0.31, 0.31, 0.31)
KEY = {"space": "pop", "j": "flip", "k": "grab", "l": "lock", "q": "left", "e": "right", "shift": "push"}
ALIAS = {"boardslide on a ledge": "boardslide", "50-50": "grind", "5050": "grind", "5-0": "five0", "tre flip": "treflip", "360 flip": "treflip"}


def moves_of_the_lot():
    """The plays tools/film_lot.py knows: name -> ((what, numbers), [(frame, key, down)])."""
    tree = ast.parse(open(os.path.join(ROOT, "tools", "film_lot.py")).read())
    for n in tree.body:
        if isinstance(n, ast.Assign) and getattr(n.targets[0], "id", "") == "MOVES":
            return ast.literal_eval(n.value)
    return {}


def lot_script(keys):
    """Keys as film_lot presses them, as what the simulation is told: [seconds, field, value]."""
    down = {"w": 0, "a": 0, "s": 0, "d": 0}
    out = []
    for f, k, v in sorted(keys, key=lambda e: e[0]):
        if k in down:
            down[k] = v
            axis = "x" if k in "ad" else "y"
            out.append([f / 60.0, axis, float(down["d"] - down["a"]) if axis == "x" else float(down["w"] - down["s"])])
        else:
            out.append([f / 60.0, KEY[k], bool(v)])
    return out


class Slot:
    """Not more than so many of these at a time, whoever runs them."""

    def __init__(self, name, n):
        os.makedirs(WORK, exist_ok=True)
        self.files = [os.path.join(WORK, "slot_%s_%d" % (name, k)) for k in range(n)]

    def __enter__(self):
        told = False
        while True:
            for p in self.files:
                f = open(p, "w")
                try:
                    fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    self.f = f
                    return self
                except OSError:
                    f.close()
            if not told:
                print("plain: waiting for another one to finish", flush=True)
                told = True
            time.sleep(0.4)

    def __exit__(self, *a):
        self.f.close()


def snap_path(name):
    for p in (name, os.path.join(ROOT, name), os.path.join(ROOT, "work", "snap", name)):
        if os.path.isdir(p) and os.path.exists(os.path.join(p, "project.godot")):
            return os.path.abspath(p)
    sys.exit("plain: no copy of the game called " + name + " (tools/snap.sh " + name + ")")


def run(cmd, log, secs, show):
    with open(log, "a") as f:
        p = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT)
        try:
            p.wait(timeout=secs)
        except subprocess.TimeoutExpired:
            p.kill()
            p.wait()
            print("plain: gave up after %d s: %s" % (secs, log))
    text = open(log, errors="replace").read()
    for l in text.splitlines():
        if l.startswith("plain:") and show:
            print("  ", l, flush=True)
    return p.returncode, text


def dump(snap, job, folder, show=True):
    os.makedirs(folder, exist_ok=True)
    job["out"] = os.path.join(folder, "d")
    jp = os.path.join(folder, "job.json")
    json.dump(job, open(jp, "w"))
    log = os.path.join(folder, "godot.log")
    open(log, "w").close()
    with Slot("godot", 4):
        code, text = run(["godot", "--headless", "--fixed-fps", "60", "--path", snap, "-s", os.path.join(HERE, "dump.gd"), "--", "--job", jp], log, 900, show)
    if code != 0 or (job["kind"] != "list" and not os.path.exists(os.path.join(job["out"], "meta.json"))):
        print("\n".join(text.splitlines()[-25:]))
        sys.exit("plain: the game did not play it (%s)" % log)
    return job["out"]


# ---- what it looks like ------------------------------------------------------------------------------

def linear(c):
    c = np.asarray(c, np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def colours(b, snap, path):
    """One colour for every vertex: its place in the part's own texture, or the plain colour of what it is."""
    from PIL import Image
    out = np.zeros((b.count, 3), np.float32)
    seen = {}
    for p in b.parts:
        c = np.tile(np.asarray(body.PLAIN.get(p.name, (0.3, 0.3, 0.3)), np.float32), (len(p.v), 1))
        tex = p.mat.get("tex_a", "")
        fn = os.path.join(snap, tex.replace("res://", "")) if tex else ""
        if fn and os.path.exists(fn):
            if fn not in seen:
                im = Image.open(fn)
                im.draft("RGB", (640, 640))
                seen[fn] = linear(np.asarray(im.convert("RGB").resize((512, 512), Image.BOX), np.float32) / 255.0)
            t = seen[fn]
            uv = np.nan_to_num(p.uv)
            x = np.mod(uv[:, 0], 1.0) * 512 - 0.5
            y = np.mod(uv[:, 1], 1.0) * 512 - 0.5
            x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
            fx, fy = (x - x0)[:, None], (y - y0)[:, None]
            s = lambda yy, xx: t[np.mod(yy, 512), np.mod(xx, 512)]
            c = (s(y0, x0) * (1 - fx) + s(y0, x0 + 1) * fx) * (1 - fy) + (s(y0 + 1, x0) * (1 - fx) + s(y0 + 1, x0 + 1) * fx) * fy
            tint = p.mat.get("tint")
            if tint:
                c = c * linear(tint[:3])
        elif p.mat.get("tint"):
            c = np.tile(linear(p.mat["tint"][:3]), (len(p.v), 1))
        if p.mat.get("shader") == "skin.gdshader" and p.col is not None and p.mat.get("under"):
            u = p.mat["under"]
            on = p.col[:, 1] * u[3] >= 0.5
            c = np.where(on[:, None], linear(u[:3]), c)
        if p.name == "board_grip":
            c = np.maximum(c, 0.02)
        out[p.base:p.base + len(p.v)] = c
    out.astype(np.float32).tofile(path)


def near_ground(d, places, radius):
    tri, piece = d.ground()
    if not len(tri):
        return tri, np.zeros((0, 3), np.float32)
    lo, hi = tri.min(axis=1), tri.max(axis=1)
    keep = np.zeros(len(tri), bool)
    for q in places:
        e = np.maximum(np.maximum(lo - q, q - hi), 0.0)
        keep |= (e * e).sum(axis=1) < radius * radius
    tri = tri[keep]
    surf = np.array([SURF.get(g["surf"], GREY) for g in d.meta["ground"]], np.float32).reshape(-1, 3)
    return tri, surf[piece[keep]]


def tubes(lines, r=0.0075):
    v, t = [], []
    for l in lines:
        l = np.asarray(l, float)
        for a, c in zip(l[:-1], l[1:]):
            f = c - a
            n = np.linalg.norm(f)
            if n < 1e-4:
                continue
            f /= n
            s = np.cross(f, (0, 1, 0))
            if np.linalg.norm(s) < 0.05:
                s = np.array([1.0, 0, 0])
            s /= np.linalg.norm(s)
            u = np.cross(s, f)
            o = len(v)
            for p in (a, c):
                for k in range(6):
                    w = k * math.pi / 3
                    v.append(p + (s * math.cos(w) + u * math.sin(w)) * r)
            for k in range(6):
                q = (k + 1) % 6
                t += [[o + k, o + 6 + k, o + 6 + q], [o + k, o + 6 + q, o + q]]
    return np.asarray(v, np.float32).reshape(-1, 3), np.asarray(t, np.int32).reshape(-1, 3)


def look_at(eye, to):
    f = to - eye
    f = f / np.linalg.norm(f)
    r = np.cross(f, (0.0, 1.0, 0.0))
    r /= max(np.linalg.norm(r), 1e-9)
    u = np.cross(r, f)
    return np.stack([r, u, -f, eye], axis=1)


def heading(d, i):
    v = d.get("vel", i).astype(float).copy()
    v[1] = 0.0
    if np.linalg.norm(v) < 0.4:
        v = d.get("fwd", i).astype(float).copy()
        v[1] = 0.0
    if np.linalg.norm(v) < 0.05:
        return np.array([0.0, 0.0, -1.0])
    return v / np.linalg.norm(v)


def cameras(d, a, rows):
    """One for each picture, as the game would have it: (n, 13) 3x4 and the angle from top to bottom."""
    out = np.zeros((len(rows), 13), np.float32)
    if a.cam == "game":
        for k, i in enumerate(rows):
            out[k, :12] = d.get("cam", i)
            out[k, 12] = d.get("fov", i)
        return out
    W, H = a.px
    at = d.get("frame_pos").astype(float)[rows]
    fall = d.get("falling")[rows] > 0.5
    if fall.any():
        # in a fall he is where his hips are
        hips = d.meta["bones"].index("Hips")
        for k, i in enumerate(rows):
            if fall[k]:
                m = body.mul(d.xf("skel", i).astype(float), d.xf("bones", i)[hips].astype(float))
                at[k] = m[:, 3] - (0.0, 0.25, 0.0)
    h = heading(d, rows[0])
    right = np.array([-h[2], 0.0, h[0]])
    ang = math.radians(a.orbit if a.orbit is not None else 90.0)
    off = math.sin(ang) * right - math.cos(ang) * h
    if a.close:
        dist = a.dist or 1.25
        fov = a.fov or 42.0
        height = 0.38 if a.height is None else a.height
        look = 0.16 if a.look is None else a.look
        ref = at
    else:
        fov = a.fov or 34.0
        height = 0.55 if a.height is None else a.height
        span = at[:, 1].max() - at[:, 1].min()
        tan = math.tan(math.radians(fov) / 2)
        # he and the ground he left are in the picture; only what goes far up or down is followed
        follow = a.follow or span > 1.7
        tall = 1.95 + (0.0 if follow else span)
        look = (tall / 2 - 0.08) if a.look is None else a.look
        dist = a.dist or max(tall / 2 / tan * 1.08, 1.3 * H / W / tan)
        ref = at.copy()
        if not follow:
            ref[:, 1] = at[:, 1].min()
        elif not a.follow:
            n = len(at)
            ref[:, 1] = [at[max(0, k - 6):min(n, k + 7), 1].mean() for k in range(n)]
    for k in range(len(rows)):
        eye = ref[k] + off * dist + np.array([0.0, height, 0.0])
        out[k, :12] = look_at(eye, ref[k] + np.array([0.0, look, 0.0])).ravel()
        out[k, 12] = fov
    return out


# ---- which pictures ----------------------------------------------------------------------------------

def when(text, d):
    """Seconds, or the name of something that happened with so many seconds before or after it: pop-0.1, lock, land+0.2, pop#2"""
    try:
        return float(text)
    except ValueError:
        pass
    m = re.fullmatch(r"([a-z_]+)(?:#(\d+))?\s*([+-]\s*[\d.]+)?", text.strip())
    if not m:
        sys.exit("plain: --from " + text + "?")
    nth = int(m.group(2) or 1)
    hits = [s["f"] for s in d.meta["said"] if s["e"] == m.group(1)]
    if len(hits) < nth:
        sys.exit("plain: nothing called %s happens there; what happens: %s" % (m.group(1), ", ".join("%s %.2f" % (s["e"], s["f"] / 60) for s in d.meta["said"] if s["e"] != "score")))
    return hits[nth - 1] / 60.0 + float((m.group(3) or "0").replace(" ", ""))


def begin_of(d, kind, name):
    """Where a move that nobody gave a time for is looked at from."""
    first = {}
    for s in d.meta["said"]:
        first.setdefault(s["e"], s["f"] / 60.0)
    if kind == "lot":
        for e in ("lock", "stall"):
            if e in first and any(w in name for w in ("grind", "slide", "crook", "smith", "five0", "nose", "tail")) and "grab" not in name:
                return first[e] - 0.15
        if name in ("push", "powerslide", "revert", "revert_r", "carve", "brake", "manual"):
            return 1.0
        return 84 / 60.0
    for e, back in (("lock", 0.2), ("wall", 0.2), ("stall", 0.2)):
        if e in first and any(w in name for w in ("ledge", "rail", "stall", "wallride", "grind", "manual")):
            return max(first[e] - back, 0.0)
    for e, back in (("pop_start", 0.1), ("push", 0.1), ("pop", 0.15)):
        if e in first:
            return max(first[e] - back, 0.0)
    return 0.4


# ---- putting it together -----------------------------------------------------------------------------

def font(px):
    from PIL import ImageFont
    for p in ("/System/Library/Fonts/Menlo.ttc", "/System/Library/Fonts/Helvetica.ttc"):
        try:
            return ImageFont.truetype(p, px)
        except OSError:
            pass
    return ImageFont.load_default()


def label(d, i, last):
    f = float(d.get("frame", i))
    st = d.meta["states"][int(d.get("state", i))]
    if d.get("falling", i) > 0.5:
        st = "FALL"
    elif d.get("manual", i) != 0:
        st = "MANUAL" if d.get("manual", i) > 0 else "NOSE MANUAL"
    elif d.get("push_t", i) >= 0 and st == "RIDE":
        st = "PUSH"
    v = float(np.linalg.norm(d.get("vel", i)))
    words = []
    for s in d.words(last, f):
        if s["e"] == "score":
            if s.get("k") == "trick":
                words.append('"%s"' % s.get("name", ""))
        elif s["e"] not in ("load", "air", "roll", "surf"):
            words.append(s["e"])
    return "%.2f %s %.1f m/s" % (f / 60.0, st, v), " ".join(words)


def tile(path, w, text, sub, corner, bare, tag=""):
    from PIL import Image, ImageDraw
    im = Image.open(path).convert("RGB")
    h = round(im.height * w / im.width)
    if im.width != w:
        im = im.resize((w, h), Image.LANCZOS)
    if bare:
        return im
    dr = ImageDraw.Draw(im)
    px = max(9, min(15, w // 34))
    f = font(px)

    def put(x, y, s, right=False, low=False):
        if not s:
            return
        b = dr.textbbox((0, 0), s, font=f)
        tw, th = b[2], b[3]
        if right:
            x = im.width - tw - x
        if low:
            y = im.height - th - y
        dr.rectangle((x - 2, y - 1, x + tw + 2, y + th + 2), fill=(0, 0, 0))
        dr.text((x, y), s, font=f, fill=(255, 255, 255))
    put(3, 2, (tag + " " if tag else "") + text)
    put(3, 2 + px + 5, sub)
    put(3, 2, corner, low=True)
    return im


def strip(tiles, cols, gap=2):
    from PIL import Image
    rows = [tiles[k:k + cols] for k in range(0, len(tiles), cols)]
    w, h = tiles[0].size
    cols = max(len(r) for r in rows)
    sheet = Image.new("RGB", (cols * (w + gap) - gap, len(rows) * (h + gap) - gap), (0, 0, 0))
    for y, r in enumerate(rows):
        for x, t in enumerate(r):
            sheet.paste(t, (x * (w + gap), y * (h + gap)))
    return sheet


def make(a, snap, folder, tag=""):
    """Plays it on this copy of the game and draws the pictures; returned: their tiles."""
    t0 = time.time()
    name = a.move or ""
    if a.tape:
        tape = json.load(open(a.tape))
        job = {"kind": "tape", "at": tape["at"], "seconds": tape["seconds"], "tape": tape["tape"], "downs": tape.get("downs")}
        fr = float(a.from_ or 0.0)
        job["from"], job["to"] = fr, fr + (a.secs or 4.0)
    else:
        lot = moves_of_the_lot()
        low = name.lower().strip()
        low = ALIAS.get(low, low)
        if low in lot:
            (what, n), keys = lot[low]
            place = n if what == "place" else [n[0], n[1], n[3]]
            job = {"kind": "lot", "name": low, "place": place, "deg": 0.0 if what == "place" else n[2], "script": lot_script(keys)}
            job["secs"] = max([k[0] for k in keys] + [60]) / 60.0 + 3.0
            name = low
        else:
            job = {"kind": "audit", "name": a.move}
    job["goofy"] = a.goofy
    if a.checks:
        job["checks"] = a.checks
    print("plain: %s" % os.path.basename(snap), flush=True)
    dd = dump(snap, job, folder)
    d = body.Dump(dd)
    t1 = time.time()
    if d.n == 0:
        sys.exit("plain: nothing was recorded")
    frames = d.get("frame")
    start = when(a.from_, d) if a.from_ else (frames[0] / 60.0 if a.tape else begin_of(d, job["kind"], name))
    if a.secs:
        want = np.arange(round(start * 60), round((start + a.secs) * 60), a.every)
        if a.frames:
            want = want[:a.frames]
    else:
        want = round(start * 60) + np.arange(a.frames or 24) * a.every
    rows = [int(np.searchsorted(frames, w)) for w in want if frames[0] <= w <= frames[-1]]
    rows = [r for k, r in enumerate(rows) if k == 0 or r != rows[k - 1]]
    if not rows:
        sys.exit("plain: that is not in it (%.2f to %.2f s are)" % (frames[0] / 60, frames[-1] / 60))
    draws(a, d, snap, folder, rows)
    t2 = time.time()
    ts = []
    last = float(d.get("frame", rows[0])) - 1.0
    for k, i in enumerate(rows):
        text, sub = label(d, i, last)
        last = float(d.get("frame", i))
        corner = ""
        if k == 0:
            corner = "cloth as skinned" if d.meta["cloth"] == "skinned" or not a.cloth else ""
            if a.tape:
                corner = (d.meta["places"][0][1] + "  " if d.meta["places"] else "") + corner
        ts.append(tile(os.path.join(folder, "p", "p%04d.jpg" % k), a.width, text, sub, corner, a.bare, tag))
    print("plain: played in %.0f s, drawn in %.0f s (%d pictures)" % (t1 - t0, t2 - t1, len(rows)), flush=True)
    tricks = ["%s@%.2f" % (s["name"], s["f"] / 60) for s in d.meta["said"] if s["e"] == "score" and s.get("k") == "trick"]
    ev = ["%s@%.2f" % (s["e"], s["f"] / 60) for s in d.meta["said"] if s["e"] != "score"]
    print("plain: told: " + (", ".join(tricks) or "nothing"), flush=True)
    print("plain: happened: " + ", ".join(ev[:60]), flush=True)
    return ts


def draws(a, d, snap, folder, rows):
    p = os.path.join(folder, "p")
    shutil.rmtree(p, ignore_errors=True)
    os.makedirs(p)
    b = body.Body(d)
    colours(b, snap, os.path.join(folder, "colors.bin"))
    cams = cameras(d, a, rows)
    cams.tofile(os.path.join(folder, "cams.bin"))
    way = d.get("frame_pos")[rows].astype(float)
    step = max(1, len(way) // 24)
    radius = a.radius or (45.0 if a.cam == "game" else 14.0)
    tri, rgb = near_ground(d, np.concatenate([way[::step], way[-1:]]), radius)
    lines = [e["pts"] for e in d.meta["edges"] if e["kind"] != "rail" and np.min(np.linalg.norm(np.asarray(e["pts"])[:, None, :] - way[None, ::step, :], axis=2)) < radius + 6]
    ev, et = tubes(lines)
    np.savez(os.path.join(folder, "ground.npz"), tri=tri.astype(np.float32), rgb=rgb, edge_v=ev, edge_t=et)
    # the sun stands behind the left shoulder of the first picture's camera, all through
    c = cams[0, :12].reshape(3, 4)
    f = -c[:, 2].copy()
    f[1] = 0.0
    f /= max(np.linalg.norm(f), 1e-9)
    r = np.array([-f[2], 0.0, f[0]])
    sun = f * 0.55 + r * 0.50 - np.array([0.0, 1.0, 0.0])
    job = {"dump": d.folder, "out": p, "pictures": rows, "cams": os.path.join(folder, "cams.bin"), "size": list(a.px), "colors": os.path.join(folder, "colors.bin"),
           "ground": os.path.join(folder, "ground.npz"), "engine": a.engine, "samples": a.samples, "sun_dir": (sun / np.linalg.norm(sun)).tolist(), "no_layers": a.no_layers,
           "grid": 0.0 if a.no_grid else 0.55}
    jp = os.path.join(folder, "draw.json")
    json.dump(job, open(jp, "w"))
    log = os.path.join(folder, "blender.log")
    open(log, "w").close()
    with Slot("blender", 2):
        code, text = run(["blender", "-b", "--factory-startup", "-P", os.path.join(HERE, "draw.py"), "--", jp], log, 1800, True)
    if code != 0 or not os.path.exists(os.path.join(p, "p%04d.jpg" % (len(rows) - 1))):
        print("\n".join(text.splitlines()[-25:]))
        sys.exit("plain: Blender did not draw it (%s)" % log)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out", nargs="?")
    ap.add_argument("--snap", default="game")
    ap.add_argument("--against", help="another copy of the game, for before/after")
    ap.add_argument("--pair", choices=["rows", "side", "over"], default="rows")
    ap.add_argument("--move")
    ap.add_argument("--tape")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--from", dest="from_", help="seconds since the start, or what happened: pop-0.1, lock, land#2+0.2")
    ap.add_argument("--secs", type=float)
    ap.add_argument("--every", type=int)
    ap.add_argument("--frames", type=int, help="how many pictures (24)")
    ap.add_argument("--cols", type=int, default=6)
    ap.add_argument("--width", type=int, default=480)
    ap.add_argument("--size", default="960x540")
    ap.add_argument("--cam", choices=["game"], help="the game's own camera")
    ap.add_argument("--side", action="store_true", help="from his right, panning with him (as --orbit 90)")
    ap.add_argument("--orbit", type=float, help="from so many degrees: 0 behind him, 90 his right, 180 ahead, 270 his left (of the way he goes in the first picture)")
    ap.add_argument("--close", action="store_true", help="feet and board")
    ap.add_argument("--follow", action="store_true", help="the camera goes up and down with the board too")
    ap.add_argument("--dist", type=float)
    ap.add_argument("--height", type=float)
    ap.add_argument("--look", type=float)
    ap.add_argument("--fov", type=float)
    ap.add_argument("--radius", type=float)
    ap.add_argument("--goofy", action="store_true")
    ap.add_argument("--bare", action="store_true", help="nothing written into the pictures")
    ap.add_argument("--mp4", action="store_true")
    ap.add_argument("--slow", type=float, default=1.0)
    ap.add_argument("--no-layers", action="store_true", help="without the game's drawing of cloth over what is under it")
    ap.add_argument("--no-grid", action="store_true")
    ap.add_argument("--cloth", action="store_true")
    ap.add_argument("--engine", default="BLENDER_EEVEE")
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--checks", type=int, nargs="*")
    ap.add_argument("--keep", help="keep what was dumped and the single pictures in this folder")
    a = ap.parse_args()
    t0 = time.time()
    snap = snap_path(a.snap)
    run_id = "r%d_%d" % (os.getpid(), int(time.time()) % 100000)
    folder = os.path.abspath(a.keep) if a.keep else os.path.join(WORK, run_id)
    if a.list:
        print("the lot (tools/film_lot.py): " + ", ".join(sorted(moves_of_the_lot())))
        out = dump(snap, {"kind": "list"}, folder, False)
        print("motion_audit: " + ", ".join("%s (%.1f s)" % (n, s) for n, s in json.load(open(os.path.join(out, "list.json")))["audit"]))
        shutil.rmtree(folder, ignore_errors=True)
        return
    if not a.out or not (a.move or a.tape):
        ap.error("OUT and --move or --tape")
    if a.mp4 and not a.every:
        a.every = 1
    a.every = a.every or 2
    if a.mp4 and not a.frames and not a.secs:
        a.frames = 120
    if not (a.cam or a.side or a.orbit is not None or a.close):
        a.side = True
    a.px = tuple(int(x) for x in a.size.split("x"))
    try:
        ts = make(a, snap, os.path.join(folder, "a"), os.path.basename(snap) if a.against and not a.bare else "")
        other = make(a, snap_path(a.against), os.path.join(folder, "b"), os.path.basename(a.against.rstrip("/"))) if a.against else None
        os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
        if a.mp4:
            film(a, ts, other)
        else:
            sheet(a, ts, other).save(a.out, quality=90)
    finally:
        if not a.keep:
            shutil.rmtree(folder, ignore_errors=True)
    print("plain: %s  (%.0f s)" % (a.out, time.time() - t0))


def sheet(a, ts, other):
    from PIL import Image
    if other is None:
        return strip(ts, a.cols)
    if a.pair == "rows":
        n = max(len(ts), len(other))
        blank = Image.new("RGB", ts[0].size, (0, 0, 0))
        x = ts + [blank] * (n - len(ts))
        y = other + [blank] * (n - len(other))
        while n % a.cols:
            x.append(blank)
            y.append(blank)
            n += 1
        out = []
        for k in range(0, n, a.cols):
            out += x[k:k + a.cols] + y[k:k + a.cols]
        return strip(out, a.cols)
    p, q = strip(ts, a.cols), strip(other, a.cols)
    if a.pair == "side":
        s = Image.new("RGB", (p.width + q.width + 8, max(p.height, q.height)), (90, 20, 20))
        s.paste(p, (0, 0))
        s.paste(q, (p.width + 8, 0))
    else:
        s = Image.new("RGB", (max(p.width, q.width), p.height + q.height + 8), (90, 20, 20))
        s.paste(p, (0, 0))
        s.paste(q, (0, p.height + 8))
    return s


def film(a, ts, other):
    from PIL import Image
    n = len(ts) if other is None else min(len(ts), len(other))
    w, h = ts[0].size
    W = w if other is None else w * 2 + 4
    W, h2 = W // 2 * 2, h // 2 * 2
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, h2), "-r", "%g" % (60.0 / a.every / a.slow), "-i", "-",
           "-c:v", "libx264", "-preset", "fast", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", a.out]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for k in range(n):
        im = ts[k]
        if other is not None:
            im = Image.new("RGB", (w * 2 + 4, h))
            im.paste(ts[k], (0, 0))
            im.paste(other[k], (w + 4, 0))
        p.stdin.write(np.asarray(im)[:h2, :W].tobytes())
    p.stdin.close()
    p.wait()


if __name__ == "__main__":
    main()
