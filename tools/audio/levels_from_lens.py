#!/usr/bin/env python3
"""What another camera and another `hears` (game/src/audio/skate_sound.gd) make of renders that are there: the skating of every render, played louder and softer picture by picture as the lens is nearer and farther.
   .venv/bin/python -I tools/audio/levels_from_lens.py DIR LENS_A 'CURVE_A' LENS_B 'CURVE_B' [...]
DIR: renders of ten_again.py (sNN_skate.wav, sNN_place.wav); LENS_*: folders of tests/cam_move.gd on the ten tapes (the lens of those renders, and another); CURVE: 'd/h d/h ...' as HEARS has it, '-' for none.
Further pairs LENS_B 'CURVE_B' are each put beside the first. LUFS of the whole skating, ours over the place's, and how quickly the level goes with the lens (dB a picture). It does not know takes nor the ceilings of single
players (wheels are taken at -9 dB, never turned up more than 6)."""
import csv, importlib.util, os, sys
from pathlib import Path
import numpy as np, soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/audio"))
import alib


def curve(text):
    if text.strip() == "-":
        return lambda d: d
    k = [tuple(map(float, q.split("/"))) for q in text.split()]
    k = ([] if k[0] == (0.0, 0.0) else [(0.0, 0.0)]) + k
    return lambda d: np.where(d <= k[-1][0], np.interp(d, [q[0] for q in k], [q[1] for q in k]), d)


def ear(d, db=-9.0, most=6.0):
    """at_ear of skate_sound.gd"""
    return np.minimum(db + 20 * np.log10(5.0 / np.maximum(d, 0.05)), most) - 3.01 + 20 * np.log10(np.maximum(1 - d / 90.0, 1e-4))


def lens(p):
    r = list(csv.DictReader(open(p)))
    g = lambda k: np.array([float(q[k]) for q in r])
    return np.linalg.norm(np.c_[g("ex"), g("ey"), g("ez")] - np.c_[g("px"), g("py") + 0.05, g("pz")], axis=1), np.array([q["state"] for q in r])


def moved(x, sr, gain):
    """x with the gain (dB, 60 a second) on it"""
    t = np.arange(len(x)) / sr
    return x * 10 ** (np.interp(t, np.arange(len(gain)) / 60.0, gain) / 20)


def main(a):
    spec = importlib.util.spec_from_file_location("final_ten", ROOT / "rounds/04/sound/final_ten/final_ten.py")
    F = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(F)
    by = F.rows()
    tape = {q[0]: os.path.basename(by[q[2].rsplit(":", 1)[0]]["file"])[:-5] for q in F.TEN}
    d, la, ca = Path(a[0]), Path(a[1]), curve(a[2])
    stems = {}
    for n, tp in tape.items():
        x, sr = sf.read(d / ("%s_skate.wav" % n), always_2d=True)
        y, _ = sf.read(d / ("%s_place.wav" % n), always_2d=True)
        stems[n] = (x.mean(axis=1), sr, float(alib.lufs(x.mean(axis=1))), float(alib.lufs(y.mean(axis=1))), tp)
    for lb, text in zip(a[3::2], a[4::2]):
        cb, D, tot, ch, by_state = curve(text), [], [0, 0, 0], [[], []], {}
        for n, (x, sr, was, place, tp) in stems.items():
            (da, st), (db, _) = lens(la / (tp + ".csv")), lens(Path(lb) / (tp + ".csv"))
            q = min(len(da), len(db), int(len(x) / sr * 60))
            g = ear(cb(db[:q])) - ear(ca(da[:q]))
            now = float(alib.lufs(moved(x, sr, g)))
            D.append(now - was)
            tot = [tot[0] + len(x) / sr * 10 ** (was / 10), tot[1] + len(x) / sr * 10 ** (now / 10), tot[2] + len(x) / sr]
            for i, (f, e) in enumerate(((ca, da), (cb, db))):
                c = np.abs(np.diff(ear(f(e[:q]))))
                ch[i] += list(c[c < 3.0])                      # (a cut is not a move)
            for s in set(st[:q]):
                by_state.setdefault(s, []).append((g[st[:q] == s]))
        p = lambda i, w: np.percentile(ch[i], w)
        print("%-46s skating by run %s" % (Path(lb).name + ": " + text, " ".join("%s %+.1f" % (n, q) for n, q in zip(stems, D))))
        print("%46s MIDDLE %+.2f  ALL TOGETHER %+.2f (over the place the same)   by state %s   level by the lens, dB a picture: 99th %.2f (was %.2f), 99.9th %.2f (was %.2f)" % (
            "", np.median(D), 10 * np.log10(tot[1] / tot[0]), " ".join("%s %+.2f" % (s, np.concatenate(v).mean()) for s, v in sorted(by_state.items()) if sum(map(len, v)) > 60), p(1, 99), p(0, 99), p(1, 99.9), p(0, 99.9)))


if __name__ == "__main__":
    main(sys.argv[1:])
