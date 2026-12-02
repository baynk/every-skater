#!/usr/bin/env python3
"""Two sides of a clip as the judges' sheets (A_s00.jpg.. a second each, twenty pictures a second; A_whole.jpg a picture every quarter second) out of drawn frames (game/tests/cam_shots.gd --frames):
    .venv/bin/python tools/check/frame_sheets.py OUT_DIR KEY.json SEED OLD_DIR NEW_DIR NAME[=WORDS] ...      (DIR/NAME_0000.jpg.., twenty a second; which side is which goes to KEY alone)"""
import json, os, random, sys
from PIL import Image
out, key, seed, old, new = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
R = random.Random(seed)
K = {"seed": seed, "pairs": {}}
for a in sys.argv[6:]:
    name, _, words = a.partition('=')
    sides = [('old', old), ('new', new)]
    R.shuffle(sides)
    K['pairs'][name] = {'A': sides[0][0], 'B': sides[1][0]}
    d = os.path.join(out, name)
    os.makedirs(d, exist_ok=True)
    for letter, (_, src) in zip('AB', sides):
        n = len([f for f in os.listdir(src) if f.startswith(name + '_') and f.endswith('.jpg')]) // 20 * 20
        get = lambda k, w, h: Image.open(os.path.join(src, '%s_%04d.jpg' % (name, k))).resize((w, h), Image.LANCZOS)
        for s in range(n // 20):
            im = Image.new('RGB', (2200, 992))
            for k in range(20):
                im.paste(get(s * 20 + k, 440, 248), (k % 5 * 440, k // 5 * 248))
            im.save(os.path.join(d, '%s_s%02d.jpg' % (letter, s)), quality=88)
        im = Image.new('RGB', (2400, 2160))
        for k in range(n // 5):
            im.paste(get(k * 5, 480, 270), (k % 5 * 480, k // 5 * 270))
        im.save(os.path.join(d, letter + '_whole.jpg'), quality=88)
    open(os.path.join(d, 'what.txt'), 'w').write((words or name) + '\n')
os.makedirs(os.path.dirname(key), exist_ok=True)
json.dump(K, open(key, 'w'), indent=1)
print(len(K['pairs']), 'pairs')
