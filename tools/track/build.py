#!/usr/bin/env python3
"""Assemble and run the 3D fit for a segment.

  build.py NAME [NAME ...]      writes work/track/seg/NAME/fit.npz and fit.jpg
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter1d, median_filter
import fit
import segio
import skeleton as sk
import timing
from annot import ANN
from pose2d import JI
from segs import SEGS

J, NJ = sk.J, sk.NJ
MB = {"pelvis": 0, "rhip": 1, "rkne": 2, "rank": 3, "lhip": 4, "lkne": 5, "lank": 6, "spine": 7, "neck": 8, "headtop": 10,
      "lsho": 11, "lelb": 12, "lwri": 13, "rsho": 14, "relb": 15, "rwri": 16}


def mask(ns, ranges):
    n = np.array(ns)
    m = np.zeros(len(n), bool)
    for a, b in ranges or []:
        m |= (n >= a) & (n <= b)
    return m


CHORD = {"lkne": ("lhip", "lank"), "rkne": ("rhip", "rank"), "lelb": ("lsho", "lwri"), "relb": ("rsho", "rwri")}


def flip_depth(zp, jn, m):
    """A knee or elbow lifted to the wrong side of the line from hip to ankle (shoulder to wrist): mirror its depth about that line."""
    a, b = (zp[m, J[q]] for q in CHORD[jn])
    zp[m, J[jn]] = a + b - zp[m, J[jn]]


def untip_angle(zp, xy, g, on, ray=None, ahead=None):
    """How far (rad, each frame, nan where not `on`) the lifted pose is tipped over towards or away from the camera, from the frames where
    the rider stands over his feet: the lifter does not know that the camera looks down on him, or up at him.
    zp: depth about the pelvis along the line of sight `ray`; xy: right and down about the pelvis (m); ahead: how far the centre of mass
    should be from the middle of the ankles, away from the camera along the level (m)."""
    T = len(zp)
    com, tot = np.zeros((T, 3)), np.zeros(T)
    P = np.concatenate([xy, zp[..., None]], -1)
    for k, w in fit.COM_W.items():
        ok = np.isfinite(P[:, J[k]]).all(-1)
        com[ok] += w * P[ok, J[k]]
        tot[ok] += w
    feet = (P[:, J["lank"]] + P[:, J["rank"]]) / 2
    v = com / np.maximum(tot, 1e-9)[:, None] - feet
    ez = np.array([0, 0, 1.0])
    fw = fit.unit(ez - (g @ ez)[:, None] * g)
    ur = np.tile(ez, (T, 1)) if ray is None else ray
    ey = fit.unit(np.array([0, 1.0, 0]) - ur * ur[:, 1:2])
    ex = np.cross(ey, ur)
    V = v[:, :1] * ex + v[:, 1:2] * ey + v[:, 2:] * ur
    k = v[:, 1] * (ur * fw).sum(1)
    q = -((V * fw).sum(1) - (0.0 if ahead is None else ahead)) / np.where(np.abs(k) < .2, np.nan, k)
    return np.where(on & (tot > .5), np.arctan(q), np.nan)


def untip_schedule(u, raw, ns, fps):
    """The angle (rad) to use in each frame. u True: the measured angles `raw`, smoothed over 0.4 s and carried over the gaps;
    [(a, b), ...]: their median over those frames; a number or {frame: number}: degrees read off by hand."""
    T = len(ns)
    if isinstance(u, dict):
        return np.radians(np.interp(ns, sorted(u), [u[q] for q in sorted(u)]))
    if u is not True and isinstance(u, (int, float)):
        return np.full(T, np.radians(float(u)))
    ok = np.isfinite(raw) & (np.ones(T, bool) if u is True else mask(ns, u))
    if not ok.any():
        return np.zeros(T)
    if u is not True:
        return np.full(T, float(np.median(raw[ok])))
    i = np.arange(T)
    x = np.interp(i, i[ok], median_filter(raw[ok], min(5, ok.sum()), mode="nearest"))
    return gaussian_filter1d(x, 0.4 * fps, mode="nearest") if T > 5 else np.full(T, float(np.median(raw[ok])))


def untip(zp, y, a):
    """Turn the lifted depths by the angles a (T,) about the camera's x axis (y: metres below the pelvis in the picture)."""
    return zp + np.tan(a)[:, None] * y


def balance_weights(ns, roll, ann):
    """Where the centre of mass has to be over the board: while rolling, where the deck is level, and where `bal` says so (a sloping ledge)."""
    return (roll | mask(ns, ann.get("level")) | mask(ns, ann.get("bal"))) * ann.get("balance", 1.0)


def heading(ns, ann):
    """Where the board should point (radians in the picture's frame, see `travel`): along the travel, plus the half turns read off by
    eye in `turn` {frame: degrees}, so that a 180 ends with the old nose trailing while the travel itself goes straight on."""
    if "travel" not in ann:
        return None
    at = lambda d: np.interp(ns, sorted(d), [d[q] for q in sorted(d)])
    return np.radians(at(ann["travel"]) + (at(ann["turn"]) if "turn" in ann else 0.0))


def box_ends(tips, tc, psi, g, f, cxy, most=15.0):
    """Board ends taken from the detector's box lie at one height in the picture, which is only so for a board side on. With the heading psi known,
    the line through them is laid as a board with that heading lies on the ground; more than `most` degrees from side on they are switched off
    (the box is then as much the width of the board as its length). Ends read by eye are not exactly level and are left alone."""
    tips, tc = tips.copy(), tc.copy()
    for t in range(len(tips)):
        if not np.isfinite(tips[t]).all() or tc[t].min() <= 0 or tips[t, 0, 1] != tips[t, 1, 1]:
            continue
        if abs(np.sin(psi[t])) > np.sin(np.radians(most)):
            tc[t] = 0
            continue
        up = -g[t]
        e1 = fit.unit(np.array([1.0, 0, 0]) - up[0] * up)
        a = np.cos(psi[t]) * e1 + np.sin(psi[t]) * np.cross(e1, up)
        mid = tips[t].mean(0)
        u, v = (mid - cxy) / f[t]
        slope = (a[1] - v * a[2]) / (a[0] - u * a[2])
        tips[t, :, 1] = mid[1] + slope * (tips[t, :, 0] - mid[0])
    return tips, tc


def heading_lock(ns, roll, tipsok, ann, psi):
    """How hard the board is held to its heading in each picture. On the ground the wheels roll where the board points, so there it is held to the known
    travel (`rollw`), harder than in the air or on a ledge (`lockw`); not at all while it is spun (`spin`), and where it skids (`skid`: a revert, a slide,
    a crooked landing) only as in the air. In a manual (`manual`) two wheels roll, so it is held as on the ground. Without a known travel its own ends say
    where it points, where they are seen."""
    spin = mask(ns, ann.get("spin"))
    if psi is None:
        return np.where((roll & tipsok) | spin, 0.0, 1.0)
    w = np.where(spin, 0.0, ann.get("lockw", 1.5))
    if "rollw" in ann:
        on_wheels = roll | mask(ns, ann.get("manual"))
        w = np.where(on_wheels & ~spin & ~mask(ns, ann.get("skid")), np.maximum(w, ann["rollw"]), w)
    return w


def scale_from_lift(lift, xy, conf):
    """px per metre each frame: lifted bone lengths over standard lengths, robust over bones, then over time."""
    pairs = [("lhip", "lkne"), ("rhip", "rkne"), ("lkne", "lank"), ("rkne", "rank"), ("lsho", "lelb"), ("rsho", "relb"),
             ("lelb", "lwri"), ("relb", "rwri"), ("pelvis", "spine"), ("spine", "neck")]
    L = {("lhip", "lkne"): sk.THIGH, ("rhip", "rkne"): sk.THIGH, ("lkne", "lank"): sk.SHANK, ("rkne", "rank"): sk.SHANK,
         ("lsho", "lelb"): sk.UARM, ("rsho", "relb"): sk.UARM, ("lelb", "lwri"): sk.FARM, ("relb", "rwri"): sk.FARM,
         ("pelvis", "spine"): sk.PEL_SPI, ("spine", "neck"): sk.SPI_NECK}
    q = np.array([np.linalg.norm(lift[:, MB[a]] - lift[:, MB[b]], axis=1) / L[(a, b)] for a, b in pairs])
    w = np.array([L[p] for p in pairs])
    s = np.zeros(q.shape[1])
    for t in range(len(s)):
        o = np.argsort(q[:, t])
        c = np.cumsum(w[o])
        s[t] = q[o, t][np.searchsorted(c, .75 * c[-1])]        # lifted bones come out short in a crouch, hardly ever long
    return s


def smooth(x, k=9, g=3):
    if len(x) < k:
        return np.full_like(x, np.median(x))
    return gaussian_filter1d(median_filter(x, k, mode="nearest"), g, mode="nearest")


def camera(name, ns, W, H, ann):
    cj = {int(k): v for k, v in segio.jload(segio.d(name, "cam.json"), {}).items()}
    T = len(ns)
    if not cj:
        f = np.full(T, 1.2 * W)
        g = np.tile([0, 1.0, 0], (T, 1))
        return f, g
    k = np.array(sorted(cj))
    f = np.array([cj[i]["f"][0] for i in k])
    up = np.array([cj[i]["g"] for i in k])
    if SEGS[name]["cam"] == "static":
        f = np.full(T, np.median(f))
        g = -np.tile(fit.unit(np.median(up, 0)), (T, 1))
    elif SEGS[name]["cam"] == "still":
        f = np.array([cj[n]["f"][0] for n in ns])
        g = -fit.unit(np.array([cj[n]["g"] for n in ns]))
    else:
        f = np.full(T, np.median(f))
        g = np.stack([np.interp(ns, k, smooth(up[:, i], 5, 2)) for i in range(3)], 1)
        g = -fit.unit(g)
    at = lambda v: np.interp(ns, sorted(v), [v[q] for q in sorted(v)]) if isinstance(v, dict) else np.full(T, float(v))       # one value, or {frame: value}
    if "f" in ann:                                         # pixels, or "exif" for what each photo says
        f = segio.focal_px(name, ns) if ann["f"] == "exif" else at(ann["f"])
    if "pitch" in ann:
        roll = np.arctan2(-g[:, 0], g[:, 1])
        p = np.radians(at(ann["pitch"]))
        g = np.stack([-np.sin(roll) * np.cos(p), np.cos(roll) * np.cos(p), np.sin(p)], 1)
    if "roll_deg" in ann:
        r = np.radians(at(ann["roll_deg"]))
        p = np.arcsin(g[:, 2])
        g = np.stack([-np.sin(r) * np.cos(p), np.cos(r) * np.cos(p), np.sin(p)], 1)
    return f, g


def assemble(name):
    ann = ANN[name]
    z = np.load(segio.d(name, "fused.npz"))
    ns_all = z["ns"].tolist()
    moving = SEGS[name]["cam"] != "still"
    dups = timing.clip_dups(name) if moving else []          # frames that only repeat the one before
    keep = [i for i, n in enumerate(ns_all) if ann["use"][0] <= n <= ann["use"][1] and n not in ann.get("drop", []) and n not in dups]
    ns = [ns_all[i] for i in keep]
    T = len(ns)
    xy, cf = z["xy"][keep].copy(), z["conf"][keep].copy()
    swapped = []
    timing.leg_rules(xy, cf, ns, ann.get("legs"), swapped)
    sides = timing.side_rules(xy, cf, ns, ann.get("sides"))
    H, W = segio.load_frame(name, ns[0]).shape[:2]
    # key points at or beyond the picture's edge are guesses
    out = (xy[..., 0] < 4) | (xy[..., 0] > W - 5) | (xy[..., 1] < 4) | (xy[..., 1] > H - 5)
    cf[out | ~np.isfinite(xy[..., 0])] *= 0.15
    xy = np.nan_to_num(xy)
    obs = np.zeros((T, NJ, 2))
    conf = np.zeros((T, NJ))
    for n in ("nose", "lear", "rear", "headtop", "neck", "lsho", "rsho", "lelb", "relb", "lwri", "rwri", "lhand", "rhand",
              "lhip", "rhip", "lkne", "rkne", "lank", "rank", "lheel", "rheel"):
        obs[:, J[n]], conf[:, J[n]] = xy[:, JI[n]], cf[:, JI[n]]
    for n in ("lear", "rear", "headtop"):
        conf[:, J[n]] *= 0.75
    for n in ("lheel", "rheel"):                   # often hidden behind the foot and then guessed too high
        conf[:, J[n]] *= 0.7
    conf[:, J["lhand"]] *= .8
    conf[:, J["rhand"]] *= .8
    obs[:, J["pelvis"]] = (xy[:, JI["lhip"]] + xy[:, JI["rhip"]]) / 2
    conf[:, J["pelvis"]] = 0
    for s in "lr":
        b, m = JI[s + "bt"], JI[s + "st"]
        obs[:, J[s + "toe"]] = (xy[:, b] + xy[:, m]) / 2
        conf[:, J[s + "toe"]] = np.minimum(cf[:, b], cf[:, m])
    # board
    tips, tc = z["tips"][keep].copy(), z["tipc"][keep].copy()
    if ann.get("noboard"):
        tc[:] = 0
    nf, side = ann.get("nose", (ns[0], "right"))
    i0 = int(np.argmin([abs(n - nf) if np.isfinite(tips[i]).all() else 1e9 for i, n in enumerate(ns)]))
    a = tips[i0]
    first = {"left": a[0, 0] < a[1, 0], "right": a[0, 0] > a[1, 0], "near": a[0, 1] > a[1, 1], "far": a[0, 1] < a[1, 1]}[side]
    if not first:
        tips, tc = tips[:, ::-1], tc[:, ::-1]
    for fr in ann.get("tipswap", []):              # ranges where the two ends were followed wrongly
        m = mask(ns, [fr])
        tips[m], tc[m] = tips[m][:, ::-1], tc[m][:, ::-1]
    for fr in ann.get("notips", []):
        tc[mask(ns, [fr])] = 0
    f, g = camera(name, ns, W, H, ann)
    psi = heading(ns, ann)
    if psi is not None and ann.get("boxtips") == "heading":      # (the first round's fits were made without this)
        tips, tc = box_ends(tips, tc, psi, g, f, np.array([W / 2, H / 2]))
    for n, p in ann.get("tips", {}).items():       # ends read off by eye: frame -> (nose xy, tail xy), None keeps
        if n in ns:
            i = ns.index(n)
            for k in (0, 1):
                if p[k] is not None:
                    tips[i, k], tc[i, k] = p[k], 0.8
    for fr in ann.get("nonose", []):
        tc[mask(ns, [fr]), 0] = 0
    for fr in ann.get("notail", []):
        tc[mask(ns, [fr]), 1] = 0
    obs[:, J["nose_b"]], obs[:, J["tail_b"]] = np.nan_to_num(tips[:, 0]), np.nan_to_num(tips[:, 1])
    conf[:, J["nose_b"]], conf[:, J["tail_b"]] = tc[:, 0], tc[:, 1]
    for n, dct in ann.get("pts", {}).items():      # key points corrected by eye: frame -> {joint: (x, y)} (None = ignore)
        if n in ns:
            i = ns.index(n)
            for jn, p in dct.items():
                if p is None:
                    conf[i, J[jn]] = 0
                else:
                    obs[i, J[jn]], conf[i, J[jn]] = p, .85
    for jn, fr in ann.get("ignore", []):           # joints hidden over a range
        conf[mask(ns, [fr]), J[jn]] = 0
    s = scale_from_lift(z["lift"][keep], xy, cf)
    if SEGS[name]["cam"] != "still" and T > 12:
        from scipy.ndimage import percentile_filter
        s = gaussian_filter1d(percentile_filter(s, 70, size=17, mode="nearest"), 5, mode="nearest")
    zp = np.full((T, NJ), np.nan)
    zm = z["z"][keep].copy()
    for i in swapped:                              # the lifter saw the legs the other way round
        zm[i, [MB["lkne"], MB["rkne"]]] = zm[i, [MB["rkne"], MB["lkne"]]]
        zm[i, [MB["lank"], MB["rank"]]] = zm[i, [MB["rank"], MB["lank"]]]
    for part, names in (("shoulders", ("sho", "elb", "wri")), ("hips", ("hip",))):
        for i in sides[part]:
            for k in names:
                zm[i, [MB["l" + k], MB["r" + k]]] = zm[i, [MB["r" + k], MB["l" + k]]]
    for n, i in MB.items():
        zp[:, J[n]] = (zm[:, i] - zm[:, 0]) / s
    for jn, fr in ann.get("zflip", []):
        flip_depth(zp, jn, mask(ns, [fr]))
    if ann.get("untip"):                           # True, degrees, {frame: degrees} or the frames to take it from: see untip_schedule
        xm = (obs - obs[:, [J["pelvis"]]]) / s[:, None, None]
        xm[:, J["spine"]] = (xm[:, J["pelvis"]] + xm[:, J["neck"]]) / 2
        pel = (obs[:, J["pelvis"]] - np.array([W / 2, H / 2])) / f[:, None]
        ray = fit.unit(np.concatenate([pel, np.ones((T, 1))], 1))
        h = heading(ns, ann)
        chest = None if h is None else h + np.radians(90 if ann.get("stance") == "regular" else -90)
        raw = untip_angle(zp, xm, g, mask(ns, ann.get("roll")) if ann["untip"] is True else np.ones(T, bool), ray,
                          None if chest is None else -0.05 * np.sin(chest))      # the middle of the feet is 5 cm ahead of the ankles
        a = np.clip(untip_schedule(ann["untip"], raw, ns, SEGS[name].get("fps") or segio.fps(name)), -np.radians(25), np.radians(25))
        zp = untip(zp, np.where(np.isfinite(zp), xm[..., 1], 0.0), a)
    # head and feet: depth about the head, and toe against heel, from RTMW3D (metres)
    zh = z["zh"][keep].copy()
    for i in swapped:
        for k in ("heel", "bt", "st", "ank"):
            zh[i, [JI["l" + k], JI["r" + k]]] = zh[i, [JI["r" + k], JI["l" + k]]]
    for i in sides["ears"]:
        zh[i, [JI["lear"], JI["rear"]]] = zh[i, [JI["rear"], JI["lear"]]]
    mid = np.nanmean(zh[:, [JI["lear"], JI["rear"]]], 1)
    for n in ("nose", "lear", "rear"):
        zp[:, J[n]] = (zh[:, JI[n]] - mid) + zp[:, J["neck"]]
    for sd in "lr":
        d = np.clip((zh[:, JI[sd + "bt"]] + zh[:, JI[sd + "st"]]) / 2 - zh[:, JI[sd + "heel"]], -.2, .2)
        d = gaussian_filter1d(np.nan_to_num(d), 2, mode="nearest") if SEGS[name]["cam"] != "still" and T > 5 else np.nan_to_num(d)
        zp[:, J[sd + "heel"]] = zp[:, J[sd + "ank"]] - d / 3
        zp[:, J[sd + "toe"]] = zp[:, J[sd + "ank"]] + 2 * d / 3
    fps = SEGS[name].get("fps") or timing.true_fps(segio.fps(name), ns_all, dups)
    roll = mask(ns, ann.get("roll"))
    contact = np.stack([mask(ns, ann.get("L")), mask(ns, ann.get("R"))], 1)
    flat = np.stack([mask(ns, ann.get("flatL", ann.get("L"))), mask(ns, ann.get("flatR", ann.get("R")))], 1)
    gf = np.stack([mask(ns, ann.get("gL")), mask(ns, ann.get("gR"))], 1)
    slide = np.stack([mask(ns, ann.get("slideL")), mask(ns, ann.get("slideR"))], 1)
    grip = np.zeros((T, 2))                        # hands on an edge of the board: (hand as filmed, "toe" or "heel", frames)
    for hand, edge, fr in ann.get("grip", []):
        grip[mask(ns, [fr]), "lr".index(hand)] = (1 if edge == "toe" else -1) * (1 if ann["stance"] == "regular" else -1)
    loose = np.ones(T)
    ev = ann.get("ev", {})
    for k in ("pop", "touchdown", "kick"):
        if k in ev:
            loose += 2.0 * np.exp(-0.5 * ((np.array(ns) - ev[k]) / 1.0) ** 2)
    for q in ann.get("loose", []):
        loose += 2.0 * np.exp(-0.5 * ((np.array(ns) - q) / 1.0) ** 2)
    tipsok = np.minimum(tc[:, 0], tc[:, 1]) > 0.12
    lock = heading_lock(ns, roll, tipsok, ann, psi)
    tilt = None
    if "tilt" in ann:                              # ranges on a wall or in the air: eased in and out over a few frames
        tilt = gaussian_filter1d(mask(ns, ann["tilt"]).astype(float), 1.0, mode="nearest")
        roll = roll & (tilt < .05)
    p = fit.Problem(obs=obs, conf=conf, tilt=tilt, level=mask(ns, ann["level"]) if "level" in ann else None, f=f, cxy=np.array([W / 2, H / 2]), g=g, fps=fps, zprior=zp, rolling=roll, contact=contact,
                    static=SEGS[name]["cam"] == "static", scale0=s, loose=loose, ground_foot=gf if gf.any() else None,
                    board_mult=ann.get("board", 1.03), board_sig=ann.get("board_sig", 0.08), mult0=ann.get("mult"), balance=balance_weights(ns, roll, ann), flat=flat, slide=slide,
                    yaw_lock=lock, psi=psi, knee_w=ann.get("kneew", 1.0), grip=grip if grip.any() else None)
    return p, ns


def view(X, c, right, up, k, sz):
    """Orthographic picture coordinates of X seen with given right and up directions."""
    d = X - c
    return np.stack([sz / 2 + (d @ right) * k, sz / 2 - (d @ up) * k], -1)


def draw3(im, P, off=(0, 0), depth=None, thick=2, skip=()):
    segs = []
    for a, b in sk.LIMBS:
        if a in skip or b in skip:
            continue
        i, j = J[a], J[b]
        segs.append(((depth[i] + depth[j]) / 2 if depth is not None else 0, a, b))
    for _, a, b in sorted(segs, key=lambda x: -x[0]):
        p = tuple(int(round(v)) for v in P[J[a]] + off)
        q = tuple(int(round(v)) for v in P[J[b]] + off)
        cv2.line(im, p, q, (0, 0, 0), thick + 2, cv2.LINE_AA)
        cv2.line(im, p, q, sk.limb_colour(a, b), thick, cv2.LINE_AA)


def panels(name, n, X, p, i, sz=220):
    """[source crop + reprojection, side view in camera's vertical plane, from the left of the camera, from above]"""
    im = segio.load_frame(name, n)
    f, c = p.f[i], p.cxy
    uv = np.stack([f * X[:, 0] / X[:, 2] + c[0], f * X[:, 1] / X[:, 2] + c[1]], -1)
    lo, hi = uv.min(0), uv.max(0)
    r = max(hi - lo) * 0.58 + 8
    cx, cy = (lo + hi) / 2
    k = sz / (2 * r)
    t = cv2.warpAffine(im, np.array([[k, 0, sz / 2 - cx * k], [0, k, sz / 2 - cy * k]]), (sz, sz), flags=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    ov = t.copy()
    draw3(ov, (uv - (cx, cy)) * k + sz / 2, depth=X[:, 2], thick=1)
    up = -p.g[i]
    fw = np.array([0, 0, 1.0])
    fw = fit.unit(fw - (fw @ up) * up)
    rt = np.cross(up, fw)                                    # x right for camera y-down axes
    rt = -rt if rt[0] < 0 else rt
    ctr = (X[J["pelvis"]] + X[J["nose_b"]] / 2 + X[J["tail_b"]] / 2) / 2
    kk = sz / 2.3
    vs = []
    for right, u, dp in ((rt, up, fw), (fw, up, -rt), (rt, fw, -up)):
        v = np.full((sz, sz, 3), 35, np.uint8)
        draw3(v, view(X, ctr, right, u, kk, sz), depth=(X - ctr) @ dp)
        vs.append(v)
    cv2.putText(ov, str(n), (3, 13), 0, 0.45, (0, 255, 255), 1, cv2.LINE_AA)
    return [t, ov] + vs


def sheet(name, r, p, ns, out, n=14, frames=None, cols=2, sz=170):
    X = r["X"]
    idx = [ns.index(q) for q in frames] if frames else np.unique(np.linspace(0, len(ns) - 1, n).astype(int))
    rows = [np.hstack(panels(name, ns[i], X[i], p, i, sz)) for i in idx]
    while len(rows) % cols:
        rows.append(np.zeros_like(rows[0]))
    m = len(rows) // cols
    sheet = np.hstack([np.vstack(rows[c * m:(c + 1) * m]) for c in range(cols)])
    cv2.imwrite(out, sheet, [cv2.IMWRITE_JPEG_QUALITY, 80])


def run(name, verbose=True):
    p, ns = assemble(name)
    r = fit.solve(p, iters=ANN[name].get("iters", 60))
    X = r["X"]
    uv = np.stack([p.f[:, None] * X[..., 0] / X[..., 2] + p.cxy[0], p.f[:, None] * X[..., 1] / X[..., 2] + p.cxy[1]], -1)
    e = np.linalg.norm(uv - p.obs, axis=-1) / (p.f / X[:, J["pelvis"], 2])[:, None]
    ok = (p.conf > .4)
    np.savez_compressed(segio.d(name, "fit.npz"), X=X, ns=ns, f=p.f, g=p.g, cxy=p.cxy, fps=p.fps, obs=p.obs, conf=p.conf, err=e,
                        rolling=p.rolling, contact=p.contact, mult=np.array([r["mult"][k] for k in sk.GROUPS]), y0=r["y0"], zprior=p.zprior, ray=r["ray"],
                        normal=r["normal"], tilt=p.tilt if p.tilt is not None else np.zeros(len(ns)))
    sheet(name, r, p, ns, segio.d(name, "fit.jpg"))
    body = [i for i in sk.BODY]
    print(name, "frames", len(ns), "reproj cm", round(100 * float(np.median(e[:, body][ok[:, body]])), 2), "p95", round(100 * float(np.percentile(e[:, body][ok[:, body]], 95)), 2),
          "board cm", round(100 * float(np.median(e[:, 26:][ok[:, 26:]])), 2) if ok[:, 26:].any() else None, {k: round(v, 2) for k, v in r["mult"].items()}, {k: round(v) for k, v in r["cost"].items()}, flush=True)
    return r, p, ns


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(ANN):
        run(nm)
