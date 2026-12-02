"""panel.py NEW: the unnamed strips (old x0 against NEW), A and B by the dice of a fixed seed, and the key (work/arms_key/r5_falls.json of the project)."""
import json, os, random, sys
from PIL import Image
NEW = sys.argv[1]
RAW, OUT = "work/falls2/r5/panel_raw", "work/falls2/r5/panel_" + NEW
N = ["flat", "back", "ledge", "rail", "stairs", "transition", "wall", "bank", "crooked", "nose", "flip", "run3_1170"]
os.makedirs(OUT, exist_ok=True)
r = random.Random("r5 falls " + NEW)
key = {}
order = N[:]
r.shuffle(order)
for i, n in enumerate(order, 1):
    a = {"old": Image.open("%s/%s_x0.jpg" % (RAW, n)), "new": Image.open("%s/%s_%s.jpg" % (RAW, n, NEW))}
    w, h = max(x.width for x in a.values()), max(x.height for x in a.values())
    ab = ["old", "new"]
    r.shuffle(ab)
    for s, who in zip("AB", ab):
        im = Image.new("RGB", (w, h), (90, 90, 90))
        im.paste(a[who], (0, 0))
        im.save("%s/%02d_%s.jpg" % (OUT, i, s), quality=86)
    key["%02d" % i] = {"fall": n, "A": ab[0], "B": ab[1]}
print(OUT, len(order))
K = "./work/arms_key/r5_falls.json"
json.dump({"new": NEW, "old": "x0 (main af7e5cb7)", "falls": key}, open(K, "w"), indent=1)
