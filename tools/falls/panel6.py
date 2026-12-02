"""panel6.py NEW [back|fall]: round 6's unnamed strips (old y9 = main 99d8e554 against NEW), A and B by the dice of a fixed seed, and the key (work/arms_key/r6_falls.json of the project).
back: twelve moments of getting back on the board in haste (POP twice); fall: eight falls (the curl, and round 5's winners again)."""
import json, os, random, sys
from PIL import Image
NEW = sys.argv[1]
OLD = "y9"
SETS = {"back": ["r02", "flat", "back", "ledge", "rail", "stairs", "transition", "wall", "bank", "crooked", "nose", "flip"],
        "fall": ["r02", "nose", "flip", "wall", "rail", "crooked", "bank", "ledge"]}
POP = dict(x.split(":") for x in "flat:0.6,back:1.0,ledge:0.9,rail:0.8,stairs:1.2,transition:0.9,wall:0.7,slow:0.6,bank:1.0,crooked:0.4,nose:1.4,flip:1.1".split(","))


def part(f, n, kind):
    """The moment out of a strip: what lies between 0.22 s before the first tap and 1.22 s after it (24 pictures), or the fall from three pictures before it."""
    im = Image.open(f)
    if not os.path.exists(f[:-4] + ".txt"):
        cw, ch, cols = 400, 225, 8
        idx = list(range(0, 24 if kind == "back" else 22))
    else:
        d = json.load(open(f[:-4] + ".txt"))
        (cw, ch), cols, t = d["cell"], d["cols"], d["times"]
        if kind == "back":
            p = float(POP[n])
            idx = [i for i, x in enumerate(t) if p - 0.22 <= x <= p + 1.22][:24]
        else:
            a = min(i for i, x in enumerate(t) if x >= 0.0)
            idx = [i for i in range(max(0, a - 3), len(t))][:32]
    rows = (len(idx) + cols - 1) // cols
    o = Image.new("RGB", (cw * cols, ch * rows), (90, 90, 90))
    for k, i in enumerate(idx):
        # (without the number in the corner)
        c = im.crop(((i % cols) * cw, (i // cols) * ch, (i % cols + 1) * cw, (i // cols + 1) * ch))
        o.paste(c, ((k % cols) * cw, (k // cols) * ch))
    return o


K = "./work/arms_key/r6_falls.json"
keys = json.load(open(K)) if os.path.exists(K) else {}
for kind in sys.argv[2:] or ["back", "fall"]:
    raw, out = "work/falls2/r6/raw", "work/falls2/r6/panel_%s_%s" % (kind, NEW)
    os.makedirs(out, exist_ok=True)
    r = random.Random("r6 %s %s" % (kind, NEW))
    order = SETS[kind][:]
    r.shuffle(order)
    key = {}
    k = 0
    for n in order:
        f = {w: "%s/%s_%s_%s.jpg" % (raw, n, kind, v) for w, v in (("old", OLD), ("new", NEW))}
        if not all(os.path.exists(x) for x in f.values()):
            print("missing", n, kind)
            continue
        k += 1
        a = {w: part(x, n, kind) for w, x in f.items()}
        w, h = max(x.width for x in a.values()), max(x.height for x in a.values())
        ab = ["old", "new"]
        r.shuffle(ab)
        for s, who in zip("AB", ab):
            im = Image.new("RGB", (w, h), (90, 90, 90))
            im.paste(a[who], (0, 0))
            im.save("%s/%02d_%s.jpg" % (out, k, s), quality=86)
        key["%02d" % k] = {"moment": n, "A": ab[0], "B": ab[1]}
    print(out, k)
    keys[kind] = {"new": NEW, "old": OLD + " (main 99d8e554)", "sheets": key}
json.dump(keys, open(K, "w"), indent=1)
