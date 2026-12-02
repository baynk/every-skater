"""panel7.py NEW: round 7's unnamed strips of getting back on the board (old i0 = main 2402a00e, or OLD, against NEW), A and B by the dice of a fixed seed, and the key
(work/arms_key/r7_falls.json of the project). 32 pictures each, 20 a second, from the first tap on."""
import json, os, random, sys
from PIL import Image
NEW = sys.argv[1]
# (panel7.py NEW OLD: another pair, with its own folder and key; nothing of the panel against i0 is written over)
OLD = sys.argv[2] if len(sys.argv) > 2 else "i0"
PAIR = NEW if OLD == "i0" else "%s_%s" % (NEW, OLD)
N = ["r02", "flat", "back", "ledge", "rail", "stairs", "transition", "wall", "bank", "crooked", "nose", "flip"]
POP = dict(x.split(":") for x in "flat:0.9,back:1.0,ledge:0.9,rail:0.8,stairs:1.2,transition:0.9,wall:0.7,bank:1.0,crooked:1.3,nose:1.4,flip:1.1".split(","))
RAW, OUT = "work/falls2/r7/raw", "work/falls2/r7/panel_" + PAIR
K = "./work/arms_key/r7_falls%s.json" % ("" if OLD == "i0" else "_" + PAIR)


def part(n, v):
    f = "%s/%s_back_%s" % (RAW, n, v)
    im = Image.open(f + ".jpg")
    if n == "r02":
        cw, ch, cols, idx = 400, 225, 8, list(range(4, 34))
    else:
        d = json.load(open(f + ".txt"))
        (cw, ch), cols = d["cell"], d["cols"]
        p = float(POP[n])
        idx = [i for i, t in enumerate(d["times"]) if p - 0.05 <= t <= p + 1.60][:32]
    rows = (len(idx) + 7) // 8
    o = Image.new("RGB", (cw * 8, ch * rows), (90, 90, 90))
    for k, i in enumerate(idx):
        c = im.crop(((i % cols) * cw, (i // cols) * ch, (i % cols + 1) * cw, (i // cols + 1) * ch))
        # (without the number in the corner)
        c.paste(c.crop((70, 0, 140, 12)), (0, 0))
        o.paste(c, ((k % 8) * cw, (k // 8) * ch))
    return o


os.makedirs(OUT, exist_ok=True)
r = random.Random("r7 falls " + PAIR)
order = N[:]
r.shuffle(order)
key, k = {}, 0
for n in order:
    if not all(os.path.exists("%s/%s_back_%s.jpg" % (RAW, n, v)) for v in (OLD, NEW)):
        print("missing", n)
        continue
    k += 1
    a = {"old": part(n, OLD), "new": part(n, NEW)}
    w, h = max(x.width for x in a.values()), max(x.height for x in a.values())
    ab = ["old", "new"]
    r.shuffle(ab)
    for s, who in zip("AB", ab):
        im = Image.new("RGB", (w, h), (90, 90, 90))
        im.paste(a[who], (0, 0))
        im.save("%s/%02d_%s.jpg" % (OUT, k, s), quality=86)
    key["%02d" % k] = {"moment": n, "A": ab[0], "B": ab[1]}
json.dump({"new": NEW, "old": OLD + (" (main 2402a00e)" if OLD == "i0" else ""), "sheets": key}, open(K, "w"), indent=1)
print(OUT, k)
