"""stick.py V [name,name...]: numbers of all falls of a build and stick figures of them (work/falls2/dump/V.json -> work/falls2/strips/stick/V_k.jpg)."""
import json, os, sys, statistics as st
from PIL import Image, ImageDraw
V = sys.argv[1]
only = sys.argv[2].split(",") if len(sys.argv) > 2 else None
D = json.load(open("work/falls2/dump/%s.json" % V))
F = D["falls"]
med = lambda v: st.median_high(v) if v else -1
S = ["flat", "flip", "ground", "hung", "rail", "drop", "grind", "ledge", "bump"]
mid = [f for f in F if 4.0 < f["v0"] < 9.0]
print(V, len(F), "falls | long %.2f | laid most %.2f share %.3f | hands %.2f %.2f feet %.2f %.2f | spun (all 4-9) %.0f" % (
    med([f["long"] for f in F if f["long"] > 0]), max(f["laid"] for f in F), sum(f["share"] * f["lies"] for f in F) / max(1, sum(f["lies"] for f in F)),
    med([f["hb"] for f in mid]), med([f["ha"] for f in mid]), med([f["fb"] for f in mid]), med([f["fa"] for f in mid]), med([f["spun"] for f in mid])))
par = D["par"]
col = {}
for i in range(len(par)):
    col[i] = (60, 60, 60)
for i in (6, 7, 8, 9): col[i] = (200, 90, 40)
for i in (10, 11, 12, 13): col[i] = (230, 170, 60)
for i in (14, 15, 16, 17): col[i] = (40, 80, 180)
for i in (18, 19, 20, 21): col[i] = (90, 160, 230)
W, H, SC = 150, 104, 52.0
def strip(f):
    pics = [p for p in f["pics"] if -0.16 <= p["t"] <= 2.3]
    n = 15
    rows = (len(pics) + n - 1) // n
    im = Image.new("RGB", (W * n, H * rows + 14), "white")
    d = ImageDraw.Draw(im)
    d.text((2, 1), "%s (%s) v %.1f spun %.0f long %.2f dist %.1f feet %.1f %.1f hands %.1f %.1f" % (f["name"], f["why"], f["v0"], f["spun"], f["long"], f["dist"], f["fb"], f["fa"], f["hb"], f["ha"]), fill="black")
    for k, p in enumerate(pics):
        x0, y0 = (k % n) * W, 14 + (k // n) * H
        cx = p["p"][0][0]
        g = p["g"]
        X = lambda q: (x0 + W / 2 + (q[0] - cx) * SC, y0 + H - 8 - (q[1] - g) * SC)
        d.line([(x0, y0 + H - 8), (x0 + W - 4, y0 + H - 8)], fill=(170, 170, 170))
        # (where he is along the way)
        m = (-cx * SC) % 52
        d.line([(x0 + m, y0 + H - 8), (x0 + m, y0 + H - 3)], fill=(120, 120, 120))
        b = p["b"]
        for sg in (1,):
            a = (b[0] - b[2] * 0.4, b[1] - b[3] * 0.4); c = (b[0] + b[2] * 0.4, b[1] + b[3] * 0.4)
            if abs(b[0] - cx) < 1.2:
                d.line([X(a), X(c)], fill=(160, 40, 160), width=3)
        for i in range(1, min(len(par), len(p["p"]))):
            if par[i] >= 0:
                d.line([X(p["p"][par[i]]), X(p["p"][i])], fill=col[i], width=4 if i < 6 or i in (14, 15, 18, 19) else 3)
        if len(p["p"]) > 22:
            h = X(p["p"][22]); q = X(p["p"][4])
            cxy = ((h[0] * 0.6 + q[0] * 0.4), (h[1] * 0.6 + q[1] * 0.4))
            d.ellipse([cxy[0] - 5.5, cxy[1] - 5.5, cxy[0] + 5.5, cxy[1] + 5.5], fill=(60, 60, 60))
        d.text((x0 + 2, y0), "%.2f%s" % (p["t"], "u" if p["up"] else ""), fill=(0, 110, 0))
        d.line([(x0 + W - 1, y0), (x0 + W - 1, y0 + H)], fill=(225, 225, 225))
    return im
os.makedirs("work/falls2/strips/stick", exist_ok=True)
L = [f for f in F if (only is None or f["name"] in only)]
per = 8
for k in range(0, len(L), per):
    ims = [strip(f) for f in L[k:k + per]]
    im = Image.new("RGB", (ims[0].width, sum(i.height for i in ims)), "white")
    y = 0
    for i in ims:
        im.paste(i, (0, y)); y += i.height
    p = "work/falls2/strips/stick/%s_%s%02d.jpg" % (V, "o" if only else "", k // per)
    im.save(p, quality=80)
    print(p, [f["name"] for f in L[k:k + per]])
