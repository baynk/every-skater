#!/usr/bin/env python3
"""Ours beside the best games and the photographs of real spots, same kind of place (only to look at and judge: nothing of theirs goes anywhere else).
  beside.py OUT_PREFIX BEFORE_DIR AFTER_DIR     sheets OUT_PREFIX_1.jpg ...: before | after | theirs, with the score and the trick names of their picture cut off
Pictures of the games: work/awe/merge/cut (frames of refs/clips/games)."""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CUT = os.path.join(ROOT, "work", "awe", "merge", "cut")
PAIRS = [("r1_061_basin", "thps34-pc-c_132"), ("r1_065_penstock", "thps34-pc-c_117"), ("r1_077_rim", "thps34-pc-c_108"), ("r1_088_stack", "thps34-pc-c_006"), ("r1_118_spin", "thps34-pc-c_092"),
         ("r1_147_under", "refs/04"), ("r1_188_teal", "refs/08"), ("r1_163_pad", "thps12-pc-a_022"), ("r2_326_elbow", "thps12-pc-a_070"), ("r1_140_pit", "thps12-pc-b_048"), ("r2_276_low", "thps34-pc-a_055"), ("r2_312_pier", "thps34-pc-a_064"),
         ("r2_284_pads", "refs/05"), ("r3_371_rail", "refs/01"), ("r7_589_run2", "refs/07"), ("r6_571_out", "thps34-pc-c_065"), ("r6_580_mute", "thps34-pc-c_040"), ("r5_519_fish", "thps34-pc-a_024"), ("r6_555_spill", "thps34-pc-c_085"), ("r7_745_parapet", "thps34-pc-c_018")]
W = 640


def fit(im, w, h):
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((x, y, x + w, y + h))


def main():
    out, before, after = sys.argv[1:4]
    h = W * 9 // 16
    for k in range(0, len(PAIRS), 5):
        q = PAIRS[k:k + 5]
        o = Image.new("RGB", (3 * W + 8, len(q) * (h + 4)))
        for j, (name, theirs) in enumerate(q):
            p = os.path.join(ROOT, theirs + ".jpg") if theirs.startswith("refs") else os.path.join(CUT, theirs + ".jpg")
            t = Image.open(p).convert("RGB")
            if not theirs.startswith("refs"):
                t = t.crop((int(t.width * 0.12), int(t.height * 0.17), int(t.width * 0.88), int(t.height * 0.80)))
            for i, im in enumerate((Image.open(os.path.join(before, name + ".jpg")), Image.open(os.path.join(after, name + ".jpg")), t)):
                o.paste(fit(im.convert("RGB"), W, h), (i * (W + 4), j * (h + 4)))
            ImageDraw.Draw(o).text((6, j * (h + 4) + 4), "%s: before | after | %s" % (name, theirs), fill=(255, 255, 0))
        o.save("%s_%d.jpg" % (out, k // 5 + 1), quality=82)


if __name__ == "__main__":
    main()
