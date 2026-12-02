#!/usr/bin/env python3
"""Losslessly repack Rocketbox TGA textures as PNG (saves about two thirds of the disk).
  .venv/bin/python -I tools/char/tga_to_png.py DIR [DIR ...]      (each is .../rocketbox/<avatar>)
A TGA is removed only after its PNG has been read back and matches it pixel for pixel."""
import glob, os, sys
import numpy as np
from PIL import Image
for d in sys.argv[1:]:
    for t in sorted(glob.glob(os.path.join(d, "Textures", "*.tga"))):
        a = np.array(Image.open(t)); p = t[:-4] + ".png"
        Image.fromarray(a).save(p, optimize=False, compress_level=6)
        if np.array_equal(a, np.array(Image.open(p))):
            os.remove(t)
        else:
            os.remove(p); print("kept", t)
    print(d, sum(os.path.getsize(x) for x in glob.glob(d + "/Textures/*")) // 1_000_000, "MB", flush=True)
