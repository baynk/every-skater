#!/usr/bin/env python3
"""Do the wheels click over every joint in the ground, when they are over it, truck by truck, and is it heard over the rolling?

  .venv/bin/python -I tools/audio/joints.py DIR [DIR ...] [--json OUT.json]

DIR holds runs of tools/audio/sound_only.sh: NAME.json has where he was ten times a second, NAME_played.json what was played when, NAME_skate.wav the sound.
Where the joints are: as they are drawn (game/src/art/materials.gd, panel_size): poured smooth concrete every 5.2 m along x, slabs of 3 m (forecourt,
terrace, elbow), worn concrete 3.6 m. From his way over the ground follows when the front and when the back wheels cross each of them: that is compared with
what was played (within 45 ms) and with the level there (loudest 10 ms within 30 ms over the middle of the level 0.30 to 0.06 s before).
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

ROOT = alib.ROOT
PITCH = {"smooth": (5.2, 0.0), "slab": (3.0, 3.0), "concrete": (3.6, 3.6)}
SLABS = ("forecourt", "terrace", "elbow")
AXLE = 0.19
NEAR_T = 0.045
SPEEDS = ((0.8, 3.0), (3.0, 5.0), (5.0, 12.0))


def inside(poly, x, z):
    c = False
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        if (z0 > z) != (z1 > z) and x < (x1 - x0) * (z - z0) / (z1 - z0) + x0:
            c = not c
    return c


def zone_of(zones, x, z):
    best = ""
    for q in zones:
        if len(q["area"]) > 2 and inside([tuple(a) for a in q["area"]], x, z):
            best = q["name"]
            if q["name"] not in ("channel", "outfall"):
                break
    return best


def crossings(track, zones):
    """[{t, axle (0 front, 1 back), v, of}] from samples {frame, x, z, v, surf, state, y} in order."""
    out = []
    for a, b in zip(track, track[1:]):
        if b["frame"] - a["frame"] > 12 or a["state"] != 0 or b["state"] != 0 or a["surf"] != b["surf"] or min(a["y"], b["y"]) < 0.9 or min(a["v"], b["v"]) < 0.8:
            continue
        of = a["surf"]
        if of == "smooth" and zone_of(zones, a["x"], a["z"]) in SLABS:
            of = "slab"
        if of not in PITCH:
            continue
        px, pz = PITCH[of]
        dx, dz = b["x"] - a["x"], b["z"] - a["z"]
        d = float(np.hypot(dx, dz))
        if d < 0.02:
            continue
        n = max(2, int((b["frame"] - a["frame"]) / 60.0 / 0.002))
        u = np.arange(n + 1) / n
        for axle, s in ((0, AXLE), (1, -AXLE)):
            x, z = a["x"] + dx * u + dx / d * s, a["z"] + dz * u + dz / d * s
            for p, w in ((x, px), (z, pz)):
                if w <= 0:
                    continue
                c = np.floor(p / w)
                for i in np.nonzero(np.diff(c))[0]:
                    out.append(dict(t=(a["frame"] + (b["frame"] - a["frame"]) * float(u[i + 1])) / 60.0, axle=axle, v=float((a["v"] + b["v"]) / 2), of=of))
    return sorted(out, key=lambda q: q["t"])


def match(cross, played):
    """Every crossing with the click nearest to it, each click once: adds dt (None when there is none)."""
    left = sorted(float(p["t"]) for p in played if p["cat"] == "crack_one")
    for q in cross:
        near = [t for t in left if abs(t - q["t"]) <= NEAR_T]
        q["dt"] = None
        if near:
            t = min(near, key=lambda t: abs(t - q["t"]))
            left.remove(t)
            q["dt"] = t - q["t"]
    return left


def rows_of(j, zones):
    d = json.load(open(j))
    ev = d["events"]
    track = [e for e in ev if e["e"] == "_"]
    played = json.load(open(j.with_name(j.stem + "_played.json")))
    cross = crossings(track, zones)
    more = match(cross, played)
    w = next((f for f in (j.with_name(j.stem + "_skate.wav"), j.with_name(j.stem + "_skate.flac")) if f.exists()), None)
    if w is not None:
        from mix_check import HOP, envelope, part
        e = envelope(alib.load(w))
        busy = [x["frame"] / 60.0 for x in ev if x["e"] not in ("_", "flip", "manual", "manual_end")]
        for q in cross:
            if q["dt"] is None or any(-0.35 < b - q["t"] < 0.15 for b in busy):
                continue
            t = q["t"] + q["dt"]
            before = part(e, t - 0.30, t - 0.06)
            here = part(e, t - 0.02, t + 0.05)
            if len(before) and len(here):
                q["over"] = float(here.max() - np.median(before))
    for q in cross:
        q["run"] = j.stem
    return cross, more


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dirs", nargs="+")
    ap.add_argument("--json")
    a = ap.parse_args()
    zones = json.load(open(ROOT / "game/level/meta.json"))["zones"]
    rows, more = [], 0
    for d in map(Path, a.dirs):
        for j in sorted(d.glob("*.json")):
            if j.stem.endswith("_played") or not j.with_name(j.stem + "_played.json").exists():
                continue
            r, m = rows_of(j, zones)
            rows += r
            more += len(m)
    for of in PITCH:
        v = [q for q in rows if q["of"] == of]
        if not v:
            continue
        hit = [q for q in v if q["dt"] is not None]
        dt = np.array([q["dt"] for q in hit]) * 1000
        print("%-9s joints crossed (each truck by itself) %4d   heard %4d (%.0f %%)   off by %+.0f ms (nine in ten within %.0f)" % (
            of, len(v), len(hit), 100.0 * len(hit) / len(v), np.median(dt) if len(dt) else 0, np.percentile(np.abs(dt), 90) if len(dt) else 0))
    for lo, hi in SPEEDS:
        v = [q for q in rows if lo <= q["v"] < hi]
        o = [q["over"] for q in v if q.get("over") is not None]
        print("%.1f to %.1f m/s: %d crossings, heard %d; over the rolling %s" % (lo, hi, len(v), sum(q["dt"] is not None for q in v), "%.1f dB (%.1f..%.1f), %d measured" % (
            np.median(o), np.percentile(o, 20), np.percentile(o, 80), len(o)) if o else "-"))
    pairs = []
    for q, r in zip(rows, rows[1:]):
        if q["run"] == r["run"] and q["axle"] == 0 and r["axle"] == 1 and q["dt"] is not None and r["dt"] is not None and r["t"] - q["t"] < 0.6:
            pairs.append((r["t"] + r["dt"] - q["t"] - q["dt"]) * (q["v"] + r["v"]) / 2)
    if pairs:
        print("from the front truck's click to the back one's: %.2f m of way (%.2f..%.2f), %d pairs; the trucks are %.2f m apart" % (
            np.median(pairs), np.percentile(pairs, 10), np.percentile(pairs, 90), len(pairs), 2 * AXLE))
    print("clicks at no joint (edges of a ground, kerbs, drops): %d" % more)
    if a.json:
        json.dump(rows, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
