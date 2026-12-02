#!/usr/bin/env python3
"""How long tracked skaters are in the air for how high the board goes, against a thrown stone.

  .venv/bin/python tools/measure/ollies.py [OUT.json]

Reads the fits of the static-camera clips in research/track (board and joints per picture, events by hand).  For each jump: how far the
middle of the board rises over where it rolls, how far the hips rise over where they are at the pop, seconds from the pop to the
touchdown, when the board is at its highest, and the seconds a stone would take that is thrown as high as the board went.
Ryan's "he also seems to float in the air a little bit too long at times" (R5) was measured with this before anything was changed.
"""
import json
import sys
import numpy as np

CLIPS = ["ollie_c1", "ollie_c2", "high_ollie", "par_barrel1", "par_barrel2", "kickflip_c"]
G = 9.81


def jump(name):
    d = json.load(open(f"research/track/{name}.json"))
    fr, ev = d["frames"], d["events"]
    real = 1.0 / d["person_scale"]["normalised_over_real"]
    t = np.array([f["t"] for f in fr])
    board = np.array([0.5 * (f["board"]["nose"][1] + f["board"]["tail"][1]) + f["origin_world"][1] for f in fr])
    hips = np.array([f["joints"]["pelvis"][1] + f["origin_world"][1] for f in fr])
    pop, td = ev["pop"]["t"], ev["touchdown"]["t"]
    # at rest: before he starts up, and after the touchdown
    rest = np.median(np.r_[board[t < pop - 0.06], board[(t > td) & (t < td + 0.12)]])
    air = (t >= pop - 1e-6) & (t <= td + 1e-6)
    rise = (board[air].max() - rest) * real
    top = t[air][board[air].argmax()]
    hip0 = np.interp(pop, t, hips)
    T = td - pop
    return dict(clip=name, fps=d["fps"], grade=d["grade"], board_rise=rise, hip_rise=(hips[air].max() - hip0) * real, seconds=T,
                to_top=(top - pop) / T, stone=2.0 * np.sqrt(2.0 * rise / G), share=T / (2.0 * np.sqrt(2.0 * rise / G)),
                hip_over_board_pop=float((hip0 - np.interp(pop, t, board)) * real),
                hip_over_board_top=float((np.interp(top, t, hips) - np.interp(top, t, board)) * real))


rows = [jump(c) for c in CLIPS]
print("%-12s %5s %5s %9s %9s %7s %7s %6s %6s  %s" % ("clip", "fps", "grade", "board up", "hips up", "air", "stone", "share", "to top", "hip over board at the pop / at the top"))
for r in rows:
    print("%-12s %5.1f %5s %8.2fm %8.2fm %6.2fs %6.2fs %6.2f %6.2f  %.2f / %.2f m" % (
        r["clip"], r["fps"], r["grade"], r["board_rise"], r["hip_rise"], r["seconds"], r["stone"], r["share"], r["to_top"], r["hip_over_board_pop"], r["hip_over_board_top"]))
s = [r["share"] for r in rows]
print("share of the stone's time: %.2f to %.2f, middle %.2f (n=%d); air %.2f to %.2f s; board %.2f to %.2f m; hips %.2f to %.2f m" % (
    min(s), max(s), float(np.median(s)), len(s), min(r["seconds"] for r in rows), max(r["seconds"] for r in rows),
    min(r["board_rise"] for r in rows), max(r["board_rise"] for r in rows), min(r["hip_rise"] for r in rows), max(r["hip_rise"] for r in rows)))
if len(sys.argv) > 1:
    json.dump(rows, open(sys.argv[1], "w"), indent=1)
