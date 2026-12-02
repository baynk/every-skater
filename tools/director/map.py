#!/usr/bin/env python3
"""A plan of a level (north up), with the ways of runs drawn on it.

    map.py LEVEL_DIR OUT.png [--runs A.json ...] [--scale 14] [--names]

A run's way is the list "path" in the json beside a tape ([t, x, y, z, state] ten times a second; 1 in the air blue, 2 on an edge orange, 3 on a wall green, 4 fallen black, 5 in a manual violet), as dress.gd writes it.
"""
import argparse
import json
import os
from PIL import Image, ImageDraw, ImageFont

ap = argparse.ArgumentParser()
ap.add_argument("level")
ap.add_argument("out")
ap.add_argument("--runs", nargs="*", default=[])
ap.add_argument("--scale", type=float, default=14.0)
ap.add_argument("--names", action="store_true")
ap.add_argument("--gaps", action="store_true")
ap.add_argument("--box", default="")          # x0,z0,x1,z1
a = ap.parse_args()
m = json.load(open(os.path.join(a.level, "meta.json")))
edges = json.load(open(os.path.join(a.level, "edges.json")))
x0, z0, x1, z1 = [float(v) for v in a.box.split(",")] if a.box else (-54.0, -60.0, 70.0, 40.0)
S = a.scale
im = Image.new("RGB", (int((x1 - x0) * S), int((z1 - z0) * S)), (250, 248, 244))
d = ImageDraw.Draw(im)


def font(n):
    for f in ["/System/Library/Fonts/Helvetica.ttc", "/System/Library/Fonts/Supplemental/Arial.ttf"]:
        try:
            return ImageFont.truetype(f, n)
        except OSError:
            pass
    return ImageFont.load_default()


def P(x, z):
    return ((x - x0) * S, (z - z0) * S)


F = font(int(S * 0.75))
FS = font(int(S * 0.62))
tint = {"plaza": (238, 232, 220), "basin": (222, 232, 240), "penstocks": (224, 218, 210), "hall": (232, 222, 226), "terrace": (228, 234, 220), "forecourt": (240, 230, 214), "doubleset": (236, 226, 210),
        "channel": (218, 228, 232), "spillway": (226, 236, 232), "haulroad": (238, 224, 214), "fishladder": (222, 234, 224), "outfall": (230, 226, 240), "elbow": (236, 236, 226)}
for z in m["zones"]:
    if z.get("area"):
        d.polygon([P(*p) for p in z["area"]], fill=tint.get(z["name"], (240, 240, 240)), outline=(200, 196, 190))
for v in m["volumes"]:
    b = v["box"]
    d.rectangle([P(b[0][0], b[0][2]), P(b[1][0], b[1][2])], outline=(170, 160, 170))
col = {"coping": (40, 90, 200), "rail": (200, 40, 40), "ledge": (30, 120, 60), "kerb": (120, 110, 60)}
for e in edges:
    pts = [P(p[0], p[2]) for p in e["pts"]]
    d.line(pts, fill=col.get(e.get("kind", ""), (90, 90, 90)), width=max(1, int(S * 0.16)))
if a.gaps:
    for g in m["gaps"]:
        if "from_box" in g:
            b = g["from_box"]
            d.rectangle([P(b[0][0], b[0][2]), P(b[1][0], b[1][2])], outline=(220, 120, 0))
            b = g["to_box"]
            d.rectangle([P(b[0][0], b[0][2]), P(b[1][0], b[1][2])], outline=(240, 190, 90))
if a.names:
    mid = {}
    for e in edges:
        for p in e["pts"]:
            mid.setdefault(e.get("group", 0), []).append(p)
    for g, ps in mid.items():
        info = m["groups"].get(str(g))
        if not info:
            continue
        x = sum(p[0] for p in ps) / len(ps)
        z = sum(p[2] for p in ps) / len(ps)
        y = max(p[1] for p in ps)
        d.text(P(x, z), "%s %s %.1f" % (g, info["name"], y), fill=(20, 20, 20), font=FS)
for s in m["spawns"]:
    x, y, z = s["pos"]
    u = P(x, z)
    d.ellipse([u[0] - 4, u[1] - 4, u[0] + 4, u[1] + 4], fill=(150, 0, 150))
    d.line([u, P(x + s["dir"][0] * 2, z + s["dir"][2] * 2)], fill=(150, 0, 150), width=2)
    if a.names:
        d.text((u[0] + 5, u[1] - 8), s["name"], fill=(150, 0, 150), font=FS)
cols = [(220, 0, 60), (0, 90, 220), (0, 150, 60), (230, 130, 0), (120, 0, 200)]
for i, r in enumerate(a.runs):
    j = json.load(open(r))
    way = j["path"]
    c = cols[i % len(cols)]
    for u, v in zip(way, way[1:]):
        st = v[4]
        w = 2 if st == 0 else 4
        cc = c if st == 0 else {1: (0, 120, 255), 2: (255, 120, 0), 3: (0, 180, 0), 4: (0, 0, 0), 5: (150, 0, 200)}.get(st, c)
        if abs(u[1] - v[1]) + abs(u[3] - v[3]) < 8:
            d.line([P(u[1], u[3]), P(v[1], v[3])], fill=cc, width=w)
    for q in way[::50]:
        u = P(q[1], q[3])
        d.text(u, "%d" % round(q[0]), fill=(0, 0, 0), font=F)
im.save(a.out)
print(a.out, im.size)
