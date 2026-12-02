#!/usr/bin/env python3
"""How fast real skaters roll, grind and ride manuals: the board against the ground behind it, on the tracked pieces of film.

  real_speed.py OUT.json [segment ...]        (all tracked pieces with a board, if none is named)

For every pair of pictures: corners of the background beside the board (not on the rider), followed into the next picture (pyramidal LK, there and
back within half a pixel), and the similarity that takes them there (RANSAC). The board's middle is taken along by it: what is left is its own way
over the ground. Works for a still camera, one that pans, and one that goes along, as long as the background is at the board's depth: corners are
taken from a band about the board. A pair counts if at least 12 corners agree.

`ruler`: where the board rolls (or grinds, or rides a manual) along itself, its own picture is the ruler: how many board lengths (0.80 m) it goes
along itself. Depth, lens and slant are in both and fall out; counted where the board is seen at 0.87 of its length and more
(30 degrees, as PROTOCOL.md says).
`fit`: pixels made metres by the fit of the piece (research/track), in the direction he travels: for boards that lie across their way (slides);
counted where the way lies within 30 degrees of the picture's plane (share of a metre that is seen 0.87 and more). How far the two differ on the
same pieces is told: it is the error of the second.
(The path that the fits of still cameras export, `origin_world`, is not used: its frame turns with the direction of travel about the camera, which adds speed that is not there.)
"""
import json
import os
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
TRACK = os.environ.get("TRACK_TOOLS", os.path.join(ROOT, "tools", "track"))
SEEN, PART = 0.87, 0.87


def background(a, b, box, area):
    """(2x3 similarity from picture a to picture b of the background, how many corners agree). box: the rider (left out). area: x0, x1, y0, y1 to look in."""
    h, w = a.shape[:2]
    m = np.zeros((h, w), np.uint8)
    x0, x1, y0, y1 = [int(v) for v in area]
    m[max(y0, 0):min(y1, h), max(x0, 0):min(x1, w)] = 255
    bx0, by0, bx1, by1 = [int(v) for v in box]
    m[max(by0, 0):max(by1, 0), max(bx0, 0):max(bx1, 0)] = 0
    p = cv2.goodFeaturesToTrack(a, 300, 0.01, 5, mask=m)
    if p is None or len(p) < 8:
        return None, 0
    kw = dict(winSize=(21, 21), maxLevel=4, criteria=(cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 30, 0.01))
    q, s1, _ = cv2.calcOpticalFlowPyrLK(a, b, p, None, **kw)
    r, s2, _ = cv2.calcOpticalFlowPyrLK(b, a, q, None, **kw)
    ok = (s1[:, 0] == 1) & (s2[:, 0] == 1) & (np.linalg.norm((p - r)[:, 0], axis=1) < 0.5)
    if ok.sum() < 8:
        return None, 0
    G, inl = cv2.estimateAffinePartial2D(p[ok], q[ok], method=cv2.RANSAC, ransacReprojThreshold=1.0, maxIters=2000, confidence=0.995)
    return (G, int(inl.sum())) if G is not None else (None, 0)


def per_metre(f, P, d):
    """(pixels that one metre along d moves at P, how much of a metre is seen: 1 where d lies in the picture's plane)."""
    m = f / P[2] * (d[:2] - P[:2] / P[2] * d[2])
    return m, float(np.linalg.norm(m) / (f / P[2]))


def ruler(step, board, length=0.80):
    """Metres along itself: the board's picture (nose less tail) is 0.80 m."""
    return float(step @ board / (board @ board)) * length


def stretches(ok, t, least):
    out, a = [], None
    for i in range(len(ok) + 1):
        on = i < len(ok) and ok[i]
        if on and a is None:
            a = i
        elif not on and a is not None:
            if t[i - 1] - t[a] >= least - 1e-9:
                out.append((a, i - 1))
            a = None
    return out


def tools():
    if TRACK not in sys.path:
        sys.path.insert(0, TRACK)
    import export
    import segio
    import skeleton as sk
    from annot import ANN
    from segs import SEGS
    return export, segio, sk, ANN, SEGS


def grays(segio, SEGS, name, ns):
    """The pictures of a piece, as its track was made on (cropped, straightened, scaled), in memory."""
    import lens
    base = segio.base(name)
    s = SEGS[base]
    want = set(int(n) for n in ns)
    out = {}
    for n, im in segio.pictures(base, min(want), max(want)):
        if n not in want:
            continue
        if "crop" in s:
            x0, y0, x1, y1 = s["crop"]
            im = im[y0:y1, x0:x1]
        if "fisheye" in s:
            im = lens.straighten(im, *s["fisheye"])
        if "size" in s:
            im = cv2.resize(im, s["size"], interpolation=cv2.INTER_AREA)
        out[int(n)] = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
    return out


def piece(name):
    """Speed over the ground at every picture of a piece: {t, speed, seen, corners, world}; real metres (the board is 0.80 m)."""
    export, segio, sk, ANN, SEGS = tools()
    J = sk.J
    d = json.load(open(os.path.join(ROOT, "research", "track", name + ".json")))
    z = np.load(segio.d(name, "fit.npz"))
    ns, X, f, cxy = z["ns"], z["X"], z["f"], z["cxy"]
    ann = ANN[name]
    static = SEGS[name]["cam"] == "static"
    fixed = None
    nl = ns.tolist()
    if "travel" in ann:
        k = sorted(ann["travel"])
        fixed = ([nl.index(n) if n in nl else (0 if n < nl[0] else len(nl) - 1) for n in k], [ann["travel"][n] for n in k])
    W = export.to_world(X, z["g"], z["rolling"], static and not ann.get("moving"), fixed)
    way = W["R"][:, 0]                                             # the way he travels, as the camera sees it
    scale = d["person_scale"]["normalised_over_real"] if d.get("person_scale") else None
    k = 1.0 / scale if scale else 1.0
    byn = {fr["n"]: fr for fr in d["frames"]}
    t = np.array([byn[int(n)]["t"] if int(n) in byn else np.nan for n in ns])
    im = grays(segio, SEGS, name, ns)
    B = 0.5 * (X[:, J["nose_b"]] + X[:, J["tail_b"]]) if d.get("board") else 0.5 * (X[:, J["lank"]] + X[:, J["rank"]])
    px = f[:, None] * B[:, :2] / B[:, 2:] + cxy
    joints = f[:, None, None] * X[:, :, :2] / X[:, :, 2:] + cxy
    tall = 1.6 * f / B[:, 2]
    v, seen, cor = np.full(len(ns), np.nan), np.full(len(ns), np.nan), np.zeros(len(ns), int)
    vr, part = np.full(len(ns), np.nan), np.full(len(ns), np.nan)
    tn, tt_ = f[:, None] * X[:, J["nose_b"], :2] / X[:, J["nose_b"], 2:] + cxy, f[:, None] * X[:, J["tail_b"], :2] / X[:, J["tail_b"], 2:] + cxy
    ob = z["conf"][:, [J["nose_b"], J["tail_b"]]].min(1) > 0.2
    tips = np.where(ob[:, None], z["obs"][:, J["nose_b"]] - z["obs"][:, J["tail_b"]], tn - tt_)
    tips = np.stack([np.median(tips[max(0, i - 2):i + 3], axis=0) for i in range(len(tips))])
    for i in range(len(ns) - 1):
        if int(ns[i]) not in im or int(ns[i + 1]) not in im or not np.isfinite(t[i] + t[i + 1]) or t[i + 1] - t[i] > 0.15:
            continue
        a, b = im[int(ns[i])], im[int(ns[i + 1])]
        h, w = a.shape
        H = tall[i]
        jx, jy = joints[i, :, 0], joints[i, :, 1]
        box = (jx.min() - 0.12 * H, jy.min() - 0.1 * H, jx.max() + 0.12 * H, jy.max() + 0.06 * H)
        area = (px[i, 0] - 2.6 * H, px[i, 0] + 2.6 * H, px[i, 1] - 0.45 * H, px[i, 1] + 0.7 * H)
        G, n = background(a, b, box, area)
        if n < 12:
            continue
        m, share = per_metre(f[i], B[i], way[i])
        s = px[i + 1] - (G[:, :2] @ px[i] + G[:, 2])
        v[i] = k * float(s @ m / (m @ m)) / (t[i + 1] - t[i])
        seen[i], cor[i] = share, n
        if d.get("board"):
            vr[i] = abs(ruler(s, tips[i])) / (t[i + 1] - t[i])
            part[i] = np.linalg.norm(tips[i]) / (f[i] / B[i, 2] * d["board"]["length"])
    world = None
    ow = [fr.get("origin_world") for fr in d["frames"]]
    if ow[0] is not None:
        P = np.array(ow) * k
        tt = np.array([fr["t"] for fr in d["frames"]])
        world = [None if not np.isfinite(x) else float(np.interp(x, tt[:-1], np.hypot(np.diff(P[:, 0]), np.diff(P[:, 2])) / np.diff(tt))) for x in t]
    pitch = np.array([byn[int(n)]["board"]["pitch"] if int(n) in byn and byn[int(n)].get("board") else np.nan for n in ns])
    up = z["normal"] if "normal" in z.files else None
    lvl = np.ones(len(ns)) if up is None else np.abs(np.einsum("ij,ij->i", up, z["g"]))
    return dict(name=name, view=d["view"], camera=d["camera"], grade=d["grade"], moves=d["moves"], film=d["source"]["file"], start=d["source"].get("start"), frame_start=d["source"]["frame_start"], frame_end=d["source"]["frame_end"], open=d["source"]["open_licence"],
                events={e: q["t"] for e, q in d["events"].items()}, scale=scale, ns=[int(n) for n in ns], t=[float(x) for x in t], speed=[None if not np.isfinite(x) else float(x) for x in v],
                seen=[None if not np.isfinite(x) else float(x) for x in seen], ruler=[None if not np.isfinite(x) else float(x) for x in vr], part=[None if not np.isfinite(x) else float(x) for x in part], tips_seen=[bool(x) for x in ob], corners=[int(c) for c in cor], world=world, rolling=[bool(x) for x in z["rolling"]], contact=[[bool(a), bool(b)] for a, b in z["contact"]],
                pitch=[None if not np.isfinite(x) else float(x) for x in pitch], level=[float(x) for x in lvl])


def main():
    out = sys.argv[1]
    names = sys.argv[2:]
    if not names:
        for f in sorted(os.listdir(os.path.join(ROOT, "research", "track"))):
            if f.endswith(".json"):
                d = json.load(open(os.path.join(ROOT, "research", "track", f)))
                if "frames" in d and d.get("board") and not str(d["source"]["file"]).startswith("refs/clips/open/tokyo"):
                    names.append(f[:-5])
    res = {}
    for n in names:
        try:
            res[n] = piece(n)
            g = lambda k: np.array([np.nan if x is None else x for x in res[n][k]], float)
            r, q = g("ruler"), g("part") >= PART
            fs, w = g("speed"), g("seen") >= SEEN
            print("%-18s %3d pictures; ruler %3d, median %.2f; fit %3d, median %.2f%s" % (n, len(r), q.sum(), np.nanmedian(r[q]) if q.any() else np.nan, w.sum(), np.nanmedian(fs[w]) if w.any() else np.nan,
                  "" if not res[n]["world"] else "; exported path %.2f" % np.nanmedian([np.nan if x is None else x for x in res[n]["world"]])), flush=True)
        except Exception as e:                               # noqa: BLE001  (one piece whose film or fit is not there must not stop the others; it is told)
            print("%-18s NOT READ: %s: %s" % (n, type(e).__name__, e), flush=True)
        json.dump(res, open(out, "w"))


if __name__ == "__main__":
    main()
