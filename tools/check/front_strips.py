#!/usr/bin/env python3
"""Unnamed strips for a blind panel ("is something in the way?"): twelve pictures at ten a second round a fault, from pictures at twenty a second.
  front_strips.py SPEC.json OUTDIR KEY.json    SPEC: [{"of","dir","pre","mid"}] (pictures DIR/PRE_%04d.jpg, every third one; mid: the picture in the middle)"""
import json, os, random, sys, hashlib
from PIL import Image, ImageDraw, ImageFont
spec = json.load(open(sys.argv[1])); out = sys.argv[2]
os.makedirs(out, exist_ok=True)
rng = random.Random(hashlib.sha256(os.urandom(8)).hexdigest()); rng.shuffle(spec)
font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 24)
key = {}
for n, s in enumerate(spec):
    W, H, C, N = 480, 270, 4, 12
    im = Image.new("RGB", (C * (W + 3) - 3, 40 + (N // C) * (H + 3)), "black")
    ImageDraw.Draw(im).text((8, 6), "%02d   (1.2 seconds, ten pictures a second)" % (n + 1), fill="white", font=font)
    a = s["mid"] - 33
    for i in range(N):
        f = a + i * 6
        f -= f % 3
        p = os.path.join(s["dir"], "%s_%04d.jpg" % (s["pre"], f))
        if os.path.exists(p):
            im.paste(Image.open(p).resize((W, H), Image.LANCZOS), (i % C * (W + 3), 40 + i // C * (H + 3)))
        else:
            print("missing", p)
    name = "way_%02d" % (n + 1)
    im.save(os.path.join(out, name + ".jpg"), quality=88)
    key[name] = s["of"]
os.makedirs(os.path.dirname(os.path.abspath(sys.argv[3])), exist_ok=True)
json.dump(key, open(sys.argv[3], "w"), indent=1)
print(len(spec), "strips")
