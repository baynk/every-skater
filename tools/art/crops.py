"""Four crops of a set of shots on one sheet: crops.py DIR OUT.jpg name:x,y,w,h ..."""
import glob
import os
import sys

import cv2
import numpy as np


def main(d, out, *specs):
    tiles = []
    for s in specs:
        n, r = s.split(":")
        x, y, w, h = map(int, r.split(","))
        f = sorted(glob.glob(os.path.join(d, n + "*")))[0]
        im = cv2.imread(f)[y:y + h, x:x + w]
        tiles.append(cv2.resize(im, (960, 540), interpolation=cv2.INTER_CUBIC if w < 960 else cv2.INTER_AREA))
    while len(tiles) % 2:
        tiles.append(np.zeros((540, 960, 3), np.uint8))
    cv2.imwrite(out, np.vstack([np.hstack(tiles[i:i + 2]) for i in range(0, len(tiles), 2)]), [cv2.IMWRITE_JPEG_QUALITY, 90])


if __name__ == "__main__":
    main(*sys.argv[1:])
