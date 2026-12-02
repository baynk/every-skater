#!/usr/bin/env python3
"""Unnamed sheets for judges out of drawn frames (game/tests/cam_shots.gd --frames): .venv/bin/python tools/check/blind_sheets.py SPEC.json OUT_DIR KEY.json SEED [WIDTH] [COLS]
SPEC: [{"case": "a1", "words": "...", "sides": {"n271": "DIR/a1_%04d.jpg", "new": ...}, "n": 32}, ...]. OUT_DIR/kNN/{A,B,C}.jpg and what.txt; which is which goes to KEY alone."""
import json, os, random, sys
from PIL import Image
spec, out, key, seed = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3], int(sys.argv[4])
W = int(sys.argv[5]) if len(sys.argv) > 5 else 480
cols = int(sys.argv[6]) if len(sys.argv) > 6 else 6
R = random.Random(seed)
order = list(range(len(spec)))
R.shuffle(order)
K = {"seed": seed, "cases": {}}
for i, s in enumerate(order):
    c = spec[s]
    d = os.path.join(out, 'k%02d' % (i + 1))
    os.makedirs(d, exist_ok=True)
    names = list(c['sides'])
    R.shuffle(names)
    K['cases']['k%02d' % (i + 1)] = {'case': c['case'], 'sides': dict(zip('ABC', names))}
    for letter, nm in zip('ABC', names):
        ims = [Image.open(c['sides'][nm] % k) for k in range(c['n'])]
        h = round(ims[0].height * W / ims[0].width)
        sheet = Image.new('RGB', (W * cols, h * ((c['n'] + cols - 1) // cols)))
        for k, im in enumerate(ims):
            sheet.paste(im.resize((W, h), Image.LANCZOS), (k % cols * W, k // cols * h))
        sheet.save(os.path.join(d, letter + '.jpg'), quality=88)
    open(os.path.join(d, 'what.txt'), 'w').write(c['words'] + '\n')
os.makedirs(os.path.dirname(key), exist_ok=True)
json.dump(K, open(key, 'w'), indent=1)
print(len(spec), 'cases')
