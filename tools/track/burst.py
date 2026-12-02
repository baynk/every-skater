#!/usr/bin/env python3
"""The clock of the Tokyo photo bursts (commons-tokyo-2023-a/b/c.webm and refs/clips/open/tokyo-burst-*).

The three films are not slow motion: each is a burst of photographs, every photograph held on the screen for 29 (a) or 24 (b, c)
film frames. Their real time is the number of the photograph over the camera's rate. That rate is found twice:
  1. from the times the camera wrote into the photographs (whole seconds only): how many fell into each second;
  2. from free fall: the centre of mass of the rider in the air, the camera's turning taken from the background.

  burst.py                 writes research/track/burst_clock.json and prints it
"""
import json
import os
import subprocess
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import segio
import skeleton as sk
from annot import ANN
from segs import SEGS

OPEN = os.path.join(segio.CLIPS, "open")
FILMS = {"a": "tok_a", "b": "tok_b", "c": "tok_c"}
# photographs in which nothing touches the rider or the board: after the last wheel has left, before anything is down or locked in
# (oda_stair 2956-2959 is left out: the camera paused before 2959, see late())
FLIGHTS = {"tok_a": [(217, 304)], "tok_b_in": [(60, 132)], "tok_c_in": [(228, 276)], "tok_c_grind": [(300, 348)], "rus_kf50": [(5676, 5680)], "rus_heel": [(5620, 5626)],
           "rus_360shove": [(5591, 5594)], "oda_land": [(2925, 2927)], "oda_crook": [(2993, 2995)], "nis_heel": [(3821, 3827)], "nis5_heel": [(4480, 4486)]}
SIGMA = 0.012                                                     # metres: what single heights of the centre of mass miss a parabola by in the long flights
RATES = np.arange(8.0, 12.0005, 0.002)


# ---- 1. the times in the photographs --------------------------------------------------------------------------------------
def feasible(secs, rates=RATES):
    """Which rates could have put photograph i into second secs[i]."""
    s = np.asarray(secs, float)
    i = np.arange(len(s))
    lo = (s[None] - i[None] / rates[:, None]).max(1)
    hi = (s[None] + 1 - i[None] / rates[:, None]).min(1)
    return lo < hi


def rate_bounds(secs):
    """Lowest and highest rate (photographs a second) that fit the whole seconds of one unbroken burst."""
    ok = feasible(secs)
    r = RATES[ok]
    return (float(r[0]), float(r[-1])) if len(r) else (None, None)


def split(nums, secs, lo=9.0, hi=11.0):
    """Numbers of the photographs of each unbroken burst: the numbers run on and some rate between lo and hi fits."""
    r = RATES[(RATES >= lo) & (RATES <= hi)]
    runs, a = [], 0
    for b in range(1, len(nums) + 1):
        if b == len(nums) or nums[b] != nums[b - 1] + 1 or not feasible(secs[a:b + 1], r).any():
            runs.append(list(nums[a:b]))
            a = b
    return runs


def exif():
    """Per burst the bounds of the rate, and the rates that fit every burst of at least 15 photographs."""
    rows, ok = [], np.ones(len(RATES), bool)
    for key in sorted(os.listdir(OPEN)):
        p = os.path.join(OPEN, key, "source.json")
        if not key.startswith("tokyo-burst-") or not os.path.exists(p):
            continue
        j = json.load(open(p))
        taken = j.get("taken_all") or {n: q["taken"] for n, q in j["photos"].items()}
        nums = sorted(int(n) for n in taken)
        secs = [sum(int(v) * m for v, m in zip(taken[str(n)].split(" ")[1].split(":"), (3600, 60, 1))) for n in nums]
        at = dict(zip(nums, secs))
        for r in split(nums, secs):
            if len(r) < 15:
                continue
            s = [at[n] for n in r]
            lo, hi = rate_bounds(s)
            ok &= feasible(s)
            mid = [s.count(q) for q in range(s[0] + 1, s[-1])]
            rows.append(dict(burst=key, photos=[r[0], r[-1]], count=len(r), per_full_second=mid, rate_low=round(lo, 2), rate_high=round(hi, 2)))
    r = RATES[ok]
    return dict(bursts=rows, all_low=round(float(r[0]), 2), all_high=round(float(r[-1]), 2)) if len(r) else dict(bursts=rows)


# ---- how the film holds them ----------------------------------------------------------------------------------------------
def holds(diff, jump=5.0):
    """Lengths in frames between the big changes of picture (the first and last hold are cut by the film's ends)."""
    i = np.where(np.asarray(diff) > jump)[0]
    return np.diff(i).tolist()


def film_diff(path, w=320, h=180):
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-nostdin", "-threads", "3", "-i", path, "-map", "0:v:0", "-vf", f"scale={w}:{h}:flags=area", "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "gray", "-"],
                         stdout=subprocess.PIPE, bufsize=10 ** 7)
    last, out = None, []
    while True:
        b = p.stdout.read(w * h)
        if len(b) < w * h:
            break
        a = np.frombuffer(b, np.uint8).astype(np.int16)
        if last is not None:
            out.append(float(np.abs(a - last).mean()))
        last = a
    p.wait()
    return np.array(out)


def which_photos(name, key):
    """Which of the film's holds each small copy of a numbered photograph is in: (number, hold, correlation)."""
    ns = segio.frame_numbers(name)

    def small(im):
        g = cv2.resize(cv2.cvtColor(im, cv2.COLOR_BGR2GRAY), (96, 72), interpolation=cv2.INTER_AREA).astype(float).ravel()
        return (g - g.mean()) / (np.linalg.norm(g - g.mean()) + 1e-9)
    F = np.stack([small(segio.load_frame(name, n)) for n in ns])
    out = []
    for f in sorted(os.listdir(os.path.join(OPEN, key))):
        if f.endswith(".jpg"):
            c = F @ small(cv2.imread(os.path.join(OPEN, key, f)))
            out.append((int(f[:-4]), int(c.argmax()), round(float(c.max()), 3)))
    return out


# ---- 2. free fall ----------------------------------------------------------------------------------------------------------
LETTERING = {"tok_a": [(0, 0, 1920, 180), (0, 1340, 400, 1440)], "tok_b": [(0, 0, 1920, 180), (0, 1340, 400, 1440)], "tok_c": [(0, 0, 1920, 180), (0, 1340, 400, 1440)]}   # laid over the film


def shift(a, b, boxa, boxb, out=()):
    """How the background moved from photograph a to b, both grey: dx, dy at the middle of the picture (pixels), scale, turn (degrees).
    boxa, boxb = (x0, y0, x1, y1) round the rider, left out, like the boxes in out (lettering)."""
    det = cv2.SIFT_create(4000)
    k, d = [], []
    for im, box in ((a, boxa), (b, boxb)):
        m = np.full(im.shape, 255, np.uint8)
        for x0, y0, x1, y1 in [box, *out]:
            m[max(int(y0), 0):max(int(y1), 0), max(int(x0), 0):max(int(x1), 0)] = 0
        q, e = det.detectAndCompute(im, m)
        k.append(np.float32([p.pt for p in q]))
        d.append(e)
    g = [m for m, n in cv2.BFMatcher().knnMatch(d[0], d[1], k=2) if m.distance < 0.75 * n.distance]
    p, q = k[0][[m.queryIdx for m in g]], k[1][[m.trainIdx for m in g]]
    M, inl = cv2.estimateAffinePartial2D(p, q, method=cv2.RANSAC, ransacReprojThreshold=2.0, maxIters=5000)
    h, w = a.shape
    c = np.array([w / 2, h / 2])
    s = M @ np.r_[c, 1] - c
    return float(s[0]), float(s[1]), float(np.hypot(M[0, 0], M[1, 0])), float(np.degrees(np.arctan2(M[1, 0], M[0, 0])))


def rot(w):
    return cv2.Rodrigues(np.asarray(w, float))[0]


def heights(C, sh, f, g0, mid=None):
    """Height of the points C (camera axes of each photograph, y down) above the camera. sh[i] = shift of the background from photo i to i + 1,
    g0 = the way down in the axes of photograph mid."""
    n = len(C)
    mid = n // 2 if mid is None else mid
    R = [np.eye(3)]
    for i in range(n - 1):                                        # R[i] turns directions in photo 0 into photo i
        dx, dy, sc, deg = sh[i]
        R.append(rot([-dy / f[i + 1], dx / f[i + 1], np.radians(deg)]) @ R[-1])
    down = R[mid].T @ (np.asarray(g0, float) / np.linalg.norm(g0))
    return np.array([-(C[i] @ (R[i] @ down)) for i in range(n)])


def fall(k, h):
    """Downward acceleration in metres per photograph squared, and its standard error from the misfit of the parabola."""
    A = np.c_[np.ones(len(k)), k, np.square(k) * -0.5]
    x, *_ = np.linalg.lstsq(A, h, rcond=None)
    r = h - A @ x
    dof = len(k) - 3
    s = max(np.sqrt((r @ r) / dof), SIGMA) if dof > 0 else SIGMA
    return float(x[2]), float(s * np.sqrt(np.linalg.inv(A.T @ A)[2, 2]))


def photo_seconds(G, scale):
    """Seconds between photographs from the fall per photograph squared; scale = metres on the 1.78 m rider per real metre."""
    return float(np.sqrt(G / (9.81 * scale)))


def late(steps, factor=1.6):
    """Which steps (photo i to i + 1) are much longer than their neighbours: a photograph in between was not taken."""
    v = np.asarray(steps, float)
    out = []
    for i in range(len(v)):
        near = [v[j] for j in (i - 2, i - 1, i + 1, i + 2) if 0 <= j < len(v)]
        if near and v[i] > factor * max(np.median(near), 0.05):
            out.append(i)
    return out


def setting(name, i, z):
    """Photographs i of a fit: the points, focal lengths, the background's shifts."""
    ns = z["ns"].tolist()
    box = []
    for o, c in zip(z["obs"][i], z["conf"][i]):
        p = o[(c > 0.2) & np.isfinite(o).all(1)]
        (x0, y0), (x1, y1) = p.min(0), p.max(0)
        w, h = x1 - x0, y1 - y0
        box.append((x0 - 0.25 * w, y0 - 0.15 * h, x1 + 0.25 * w, y1 + 0.35 * h))
    im = [cv2.cvtColor(segio.load_frame(name, ns[j]), cv2.COLOR_BGR2GRAY) for j in i]
    return [shift(im[j], im[j + 1], box[j], box[j + 1], LETTERING.get(segio.base(name), [])) for j in range(len(i) - 1)]


def pace(name):
    """How far the rider got from each photograph to the next (real metres, across and up only: depth is not measured), and which photo came late."""
    import fit
    z = np.load(segio.d(name, "fit.npz"))
    ns = z["ns"].tolist()
    sh = setting(name, list(range(len(ns))), z)
    com = sum(z["X"][:, sk.J[k]] * w for k, w in fit.COM_W.items())
    uv = com[:, :2] / com[:, 2:]
    scale = float(z["mult"][list(sk.GROUPS).index("board")])
    st = []
    for k in range(len(ns) - 1):
        d = uv[k + 1] - uv[k] - np.array(sh[k][:2]) / z["f"][k + 1]
        st.append(float(np.linalg.norm(d) * com[k, 2] / scale))
    return dict(segment=name, photos=ns, metres=[round(v, 2) for v in st], late_after=[ns[k] for k in late(st)])


def combine(rows):
    """Weighted mean of the flights; its standard error from how far they scatter."""
    q = [(r["seconds_per_photo"], r["error"]) for r in rows if r["seconds_per_photo"]]
    v, e = np.array(q).T
    w = 1 / e ** 2
    m = float((v * w).sum() / w.sum())
    chi = float((((v - m) / e) ** 2).sum() / max(len(v) - 1, 1))
    return dict(flights=len(v), seconds_per_photo=round(m, 4), standard_error=round(float(np.sqrt(max(chi, 1) / w.sum())), 4))


def flight(name, a, b):
    import fit
    z = np.load(segio.d(name, "fit.npz"))
    ns = z["ns"].tolist()
    i = [j for j, n in enumerate(ns) if a <= n <= b]
    if len(i) < 3:
        return None
    X, f = z["X"][i], z["f"][i]
    com = sum(X[:, sk.J[k]] * w for k, w in fit.COM_W.items())
    depth = com[:, 2]
    k = np.arange(len(i))
    lin = np.polyval(np.polyfit(k, depth, 1), k)                  # in the air the speed along the line of sight does not change
    com = com * (lin / depth)[:, None]
    g = z["g"][i].mean(0)
    sh = setting(name, i, z)
    h = heights(com, sh, f, g)
    G, e = fall(k, h)
    scale = float(z["mult"][list(sk.GROUPS).index("board")])
    res = h - np.polyval(np.polyfit(k, h, 2), k)
    return dict(segment=name, photos=[ns[j] for j in i], drop_or_rise_m=round(float(h[-1] - h[0]), 2), residual_cm=round(100 * float(np.sqrt((res ** 2).mean())), 1), scale=round(scale, 3),
                seconds_per_photo=round(photo_seconds(G, scale), 4) if G > 0 else None, error=round(0.5 * photo_seconds(G, scale) * e / G, 4) if G > 0 else None,
                camera_turn_px=[[round(v, 1) for v in s[:2]] for s in sh], zoom=[round(s[2], 4) for s in sh])


def main():
    out = dict(what=__doc__.split("\n\n")[1].strip())
    out["exif"] = exif()
    out["films"] = {}
    for k, name in FILMS.items():
        path = os.path.join(segio.CLIPS, SEGS[name]["file"])
        h = holds(film_diff(path))
        v = segio.video(name)
        hold = sorted(set(h))
        out["films"][k] = dict(file="refs/clips/" + SEGS[name]["file"], film_fps=round(v.fps, 3), holds_frames=hold, photographs=len(segio.frame_numbers(name)))
    m = which_photos("tok_c", "tokyo-burst-c-check") if os.path.exists(os.path.join(OPEN, "tokyo-burst-c-check")) else []
    out["films"]["c"]["numbered_photographs_found_in_the_film"] = [dict(photo=n, hold=i, correlation=c) for n, i, c in m if c > 0.9]
    out["free_fall"] = []
    for name, spans in FLIGHTS.items():
        for a, b in spans:
            r = flight(name, a, b)
            if r:
                out["free_fall"].append(r)
                print(r)
    out["pace"] = []
    for name in ANN:
        if SEGS[name].get("cam") == "still" and os.path.exists(segio.d(name, "fit.npz")):
            r = pace(name)
            out["pace"].append(r)
            print(r["segment"], r["metres"], "LATE AFTER", r["late_after"])
    out["free_fall_all"] = combine(out["free_fall"])
    out["free_fall_films"] = combine([r for r in out["free_fall"] if r["segment"].startswith("tok_")])
    for k, name in FILMS.items():
        f = out["films"][k]
        per = f["holds_frames"][0] / f["film_fps"]
        ex = out["exif"]
        f.update(film_seconds_per_photo=round(per, 4), photographs_per_real_second=10.0, slow_down=round(per * 10, 2), slow_down_if_the_rate_is_at_its_bounds=[round(per * ex["all_low"], 2), round(per * ex["all_high"], 2)])
    json.dump(out, open(os.path.join(segio.OUT, "burst_clock.json"), "w"), indent=1, cls=segio.NpEnc)
    return out


if __name__ == "__main__":
    o = main()
    print(json.dumps({k: v for k, v in o.items() if k != "free_fall"}, indent=1, cls=segio.NpEnc)[:6000])
