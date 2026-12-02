#!/usr/bin/env python3
"""Pictures in lines of what game/tests/cam_air.gd --dump wrote (a man of sticks, the edges of the level, a grid on the wall and the ground by where he is): to see where things stand in a picture without drawing the game.
    .venv/bin/python tools/check/air_lines.py DUMP.jsonl OUT.png CAM PLAY FROM EVERY COUNT [COLS]"""
import json, math, sys
from PIL import Image, ImageDraw
W, H = 384, 216
dump, out, cam, play = sys.argv[1:5]
frm, every, n = map(int, sys.argv[5:8])
cols = int(sys.argv[8]) if len(sys.argv) > 8 else 6
edges, rows = [], {}
for l in open(dump):
    d = json.loads(l)
    if 'edge' in d:
        edges.append(d)
    elif d['cam'] == cam and play in d['play']:
        rows[d['f']] = d
BONES = [(0, 1), (1, 2), (1, 3), (1, 4), (2, 5), (2, 6), (5, 7), (6, 8), (9, 10)]
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def view(d, p):
    q = [p[i] - d['eye'][i] for i in range(3)]
    return dot(q, d['r']), dot(q, d['u']), dot(q, d['w'])
def px(d, v):
    t = math.tan(math.radians(d['fov']) / 2)
    return W / 2 + v[0] / (v[2] * t) * H / 2, H / 2 - v[1] / (v[2] * t) * H / 2
def line(dr, d, a, b, c, w=1):
    a, b = view(d, a), view(d, b)
    if a[2] < 0.05 and b[2] < 0.05: return
    if a[2] < 0.05 or b[2] < 0.05:
        k = (0.05 - a[2]) / (b[2] - a[2]); m = tuple(a[i] + (b[i] - a[i]) * k for i in range(3))
        a, b = (m, b) if a[2] < 0.05 else (a, m)
    p, q = px(d, a), px(d, b)
    if max(abs(p[0]), abs(p[1]), abs(q[0]), abs(q[1])) < 20000: dr.line([p, q], fill=c, width=w)
sheet = Image.new('RGB', (W * cols, H * ((n + cols - 1) // cols)), (20, 20, 24))
for k in range(n):
    d = rows.get(frm + k * every)
    if d is None: continue
    im = Image.new('RGB', (W, H), (44, 46, 52)); dr = ImageDraw.Draw(im)
    f = d['pts'][11]
    # the horizon
    hy = [d['eye'][i] + 1000 * d['w'][i] for i in range(3)]; hy[1] = d['eye'][1]
    line(dr, d, [hy[i] - 900 * d['r'][i] for i in range(3)], [hy[i] + 900 * d['r'][i] for i in range(3)], (90, 110, 140))
    for e in edges:
        p = e['edge']
        if min(math.dist(q, f) for q in p) > 22: continue
        for a, b in zip(p, p[1:]): line(dr, d, a, b, (190, 120, 60) if e['kind'] == 'coping' else (120, 120, 120))
    # a ladder down the wall under the lip, and the place he comes down
    l = d['lip']
    if d['vert']:
        for q in (d['land'],):
            v = view(d, q)
            if v[2] > 0.05:
                x, y = px(d, v); dr.ellipse([x - 4, y - 4, x + 4, y + 4], outline=(80, 220, 90), width=2)
        v = view(d, l)
        if v[2] > 0.05:
            x, y = px(d, v); dr.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(230, 60, 40))
    P = d['pts']
    for a, b in BONES: line(dr, d, P[a], P[b], (240, 240, 235) if (a, b) != (9, 10) else (255, 210, 60), 3)
    v = view(d, P[0])
    if v[2] > 0.05:
        x, y = px(d, v); r = 0.12 / (v[2] * math.tan(math.radians(d['fov']) / 2)) * H / 2; dr.ellipse([x - r, y - r, x + r, y + r], fill=(240, 240, 235))
    t = math.dist(d['eye'], P[1])
    dr.text((4, 2), '%d  %s  %.1f m  %.0f' % (d['f'], 'air' if d['state'] == 1 else 'ride', t, d['fov']), fill=(200, 200, 120))
    sheet.paste(im, (k % cols * W, k // cols * H))
sheet.save(out)
