"""Repeated frames and the true clock of a clip, and left/right leg corrections.

Some clips were converted from 24 (or 25) pictures a second to 29.97 by repeating every fifth (or sixth) one. A repeat
looks like the skater stopping dead for a frame, so repeats are dropped and the clip keeps its true rate.
"""
import os
import numpy as np
from pose2d import JI


def find_dups(ns, diff, ratio=0.15):
    """Frames that only repeat the one before. diff[i] = mean absolute grey difference between ns[i] and ns[i-1]."""
    med = np.nanmedian(diff)
    return [int(n) for n, x in zip(ns, diff) if np.isfinite(x) and x < ratio * med]


def true_fps(fps, ns, dups):
    """Rate of the pictures that are not repeats. Fewer than one repeat in ten is a glitch, not a cadence."""
    if len(ns) < 12 or len(dups) < 0.1 * len(ns):
        return fps
    gap = np.median(np.diff(sorted(dups)))
    return fps * (gap - 1) / gap


def seconds(ns, fps, v):
    """Time in seconds of (fractional) video frame v, when ns are the frames kept and they are 1/fps apart."""
    ns = np.asarray(ns, float)
    k = np.arange(len(ns), dtype=float)
    v = np.asarray(v, float)
    rate = (len(ns) - 1) / (ns[-1] - ns[0]) if len(ns) > 1 else 1.0
    t = np.interp(v, ns, k) + np.minimum(v - ns[0], 0) * rate + np.maximum(v - ns[-1], 0) * rate
    return t / fps if t.ndim else float(t) / fps


def leg_rules(xy, cf, ns, rules, swapped=None):
    """Swap the legs below the hip wherever a rule read off the picture is broken. rules: [(from, to, 'R left of L')].
    The other words are 'right of', 'below' (nearer the camera) and 'above'. Returns how many frames were swapped;
    a list passed as `swapped` collects their indices, because the lifted depths must change legs with the points."""
    count = 0
    for a, b, rule in rules or []:
        rel = rule.replace("R ", "").replace(" L", "").strip()
        for i, n in enumerate(ns):
            if not a <= n <= b:
                continue
            d = xy[i, JI["rank"]] - xy[i, JI["lank"]]
            good = {"left of": d[0] <= 0, "right of": d[0] >= 0, "below": d[1] >= 0, "above": d[1] <= 0}[rel]
            if good:
                continue
            for k in ("kne", "ank", "heel", "bt", "st"):
                l, r = JI["l" + k], JI["r" + k]
                xy[i, [l, r]] = xy[i, [r, l]]
                cf[i, [l, r]] = cf[i, [r, l]]
            count += 1
            if swapped is not None:
                swapped.append(i)
    return count


SIDES = dict(shoulders=("sho", "elb", "wri", "hand"), hips=("hip",), ears=("ear",))


def side_rules(xy, cf, ns, rules):
    """Put shoulders with their arms, hips and ears each on the side that was read off the picture: [(from, to, 'R left of L' or 'R right of L')].
    A rider facing the camera is sometimes taken for one seen from the back. Returns {part: indices swapped}, because the lifted depths must change sides too."""
    got = {k: [] for k in SIDES}
    for a, b, rule in rules or []:
        for i, n in enumerate(ns):
            if not a <= n <= b:
                continue
            for part, names in SIDES.items():
                d = xy[i, JI["r" + names[0]], 0] - xy[i, JI["l" + names[0]], 0]
                if d == 0 or (d < 0) == ("left" in rule):
                    continue
                for k in names:
                    l, r = JI["l" + k], JI["r" + k]
                    xy[i, [l, r]] = xy[i, [r, l]]
                    cf[i, [l, r]] = cf[i, [r, l]]
                got[part].append(i)
    return got


def clip_dups(name):
    """Repeated frames of a segment, measured once and kept in work/track/seg/NAME/dups.json."""
    import cv2
    import segio
    p = os.path.join(segio.WORK, segio.base(name), "dups.json")
    got = segio.jload(p)
    if got is None:
        ns = np.load(segio.d(name, "fused.npz"))["ns"].tolist()
        diff, prev = [], None
        for n in ns:
            im = cv2.resize(cv2.cvtColor(segio.load_frame(name, n), cv2.COLOR_BGR2GRAY), (480, 270), interpolation=cv2.INTER_AREA).astype(np.float32)
            diff.append(np.nan if prev is None else float(np.abs(im - prev).mean()))
            prev = im
        got = dict(ns=[ns[0], ns[-1]], dups=find_dups(ns, np.array(diff)))
        got["share"] = len(got["dups"]) / max(1, len(ns))
        segio.jsave(p, got)
    return got["dups"] if got["share"] >= 0.1 else []
