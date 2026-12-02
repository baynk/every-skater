#!/usr/bin/env python3
"""How fast the ground comes out under a picture, in heights of the picture a second, at its bottom edge in the middle (nine tenths of the way down from
the middle, as game/tests/cam_judge.gd has it): what the games show, and what a lens of ours would.

  cam_flow.py                               the games (research/measure_games.md, 3.9) and what the lens's height, its angle and where he stands in the picture do
  cam_flow.py V UP BACK FOV FEET_ROW        one lens: m/s, m over the ground, m behind, degrees upright, where his feet are (0 top, 1 bottom)
"""
import sys

import numpy as np


def flow(v, up, fov, pitch_down):
    """Flat ground. pitch_down in degrees."""
    half = np.radians(fov / 2)
    th = np.radians(pitch_down) + 0.9 * half
    return v * np.sin(th) ** 2 / up / np.cos(0.9 * half) ** 2 / (2 * np.tan(half))


def pitch_of(up, back, fov, row):
    """How far down it looks when his feet are there in the picture."""
    return np.degrees(np.arctan2(up, back) - np.arctan((row - 0.5) * 2 * np.tan(np.radians(fov / 2))))


if __name__ == "__main__":
    if len(sys.argv) > 5:
        v, up, back, fov, row = map(float, sys.argv[1:6])
        p = pitch_of(up, back, fov, row)
        print("%.2f heights of the picture a second, looking %.1f degrees down" % (flow(v, up, fov, p), p))
        sys.exit()
    print("THPS 3+4 at 17.7 m/s: %.2f    THPS 1+2 at 15.7: %.2f" % (flow(17.7, 1.97, 54, 9), flow(15.7, 1.88, 54, 9)))
    print("ours at 7 m/s, he 1.6 m tall fills 40 %:")
    print("  lens     back   " + "  ".join("%.2f m up, feet %.2f" % (h, r) for h in (0.5, 0.65, 0.82) for r in (0.70, 0.76)))
    for f in (66, 75, 82, 88):
        d = 1.6 / (0.40 * 2 * np.tan(np.radians(f / 2)))
        print("  %d deg %6.2f   " % (f, d) + "  ".join("%18.2f" % flow(7.0, h, f, pitch_of(h, d, f, r)) for h in (0.5, 0.65, 0.82) for r in (0.70, 0.76)))
