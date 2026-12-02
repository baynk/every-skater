"""picdiff7.py OLD NEW [NAMES]: how much of the frame is another picture, on the twelve moments of rounds/07/back_judges (work/falls2/r7/raw/MOMENT_back_BUILD.jpg, 32 pictures each, 20 a second):
the share of the frame's pixels that differ by more than 24 of 255 in any colour (what the JPEG does is under that), a picture and in the middle; the same of a build drawn twice says what moves by itself."""
import sys
import numpy as np
from PIL import Image
argv = sys.argv
sys.argv = ["x", argv[2]]
src = open("tools/falls/panel7.py").read().split("os.makedirs(OUT")[0]
exec(src)
OLD, NEW = argv[1], argv[2]
tot = []
for n in (argv[3].split(",") if len(argv) > 3 else N):
    a, b = [np.asarray(part(n, v).convert("RGB")).astype(int) for v in (OLD, NEW)]
    h, w = 225, 400
    rows = []
    for k in range(32):
        y, x = (k // 8) * h, (k % 8) * w
        if y + h > a.shape[0] or y + h > b.shape[0]:
            break
        d = np.abs(a[y:y + h, x:x + w] - b[y:y + h, x:x + w]).max(axis=2)[14:, :]
        rows.append(100.0 * (d > 24).mean())
    tot += rows
    print("%-11s mean %.2f %%  most in a picture %.2f %% (no. %d)  pictures over 1 %%: %d of %d" % (n, np.mean(rows), max(rows), int(np.argmax(rows)) + 1, sum(r > 1 for r in rows), len(rows)))
print("all %d pictures: mean %.3f %% of the frame, most %.2f %%, over 1 %%: %d" % (len(tot), np.mean(tot), max(tot), sum(r > 1 for r in tot)))
