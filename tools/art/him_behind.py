"""How much lighter he is than what is behind him, in pictures of the same moment: him_behind.py DIR [DIR2 ...]
The moments of rounds/02/world/set13_him.jpg with boxes of his shirt, of his jeans and of what is right behind him (parts of the picture, of 1280 x 720). Linear light, shares of white."""
import pathlib
import sys

import numpy as np
from PIL import Image

#          the shirt                  the jeans                  behind
BOXES = {"m01_05.50": ((586, 108, 600, 124), (592, 130, 606, 150), (530, 90, 570, 150)),
         "m01_05.90": ((578, 190, 588, 202), (606, 150, 622, 166), (500, 120, 550, 190)),
         "m01_08.70": ((592, 148, 612, 162), (586, 186, 600, 212), (500, 150, 550, 190)),
         "m01_12.20": ((620, 226, 640, 240), (596, 262, 616, 290), (520, 180, 560, 230)),
         "m06_10.60": ((655, 138, 668, 148), (688, 176, 702, 188), (700, 120, 740, 132)),
         "m07_09.20": ((650, 280, 680, 300), (674, 364, 700, 386), (760, 340, 800, 400))}


def lum(im, b):
    a = np.asarray(im.crop(b)).astype(float) / 255
    a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    return float((a @ [0.2126, 0.7152, 0.0722]).mean())


if __name__ == "__main__":
    for n, bs in BOXES.items():
        r = []
        for d in sys.argv[1:]:
            im = Image.open(pathlib.Path(d) / (n + ".png")).convert("RGB")
            s, j, b = (lum(im, q) for q in bs)
            r.append("shirt %.3f jeans %.3f behind %.3f: %.1f and %.1f times" % (s, j, b, s / b, j / b))
        print(n, " | ".join(r))
