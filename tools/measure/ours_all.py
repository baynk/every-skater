#!/usr/bin/env python3
"""Our numbers for every row of rows_all.py, read off recordings of the game (game/tests/measure_rec.gd) the way the games were read.

  ours_all.py place OUT.json REC [REC ...]        the ten runs on the real place (REC: a recording's path without .bin / .json)
  ours_all.py falls OUT.json REC [REC ...]        only what falls tell (the fresh critic's runs on the place)
  ours_all.py lot   OUT.json REC [REC ...]        the test lot
  ours_all.py film  OUT.json FILM.mp4 REC         the sound of a film of ours against the recording of the run it shows (sound.py's arithmetic)

How theirs were read is in research/measure_games.md and in the scripts beside this one; the same definitions are used here, on the drawn
skeleton instead of a pose found in the picture. Where ours has to be read otherwise, the row's note says so. A recording is a row a
picture at 60 a second. Nothing is left out because of what it says; what is left out is left out by a rule that is written here.
"""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

JOINTS = ["hips", "neck", "head", "top", "lsh", "rsh", "lel", "rel", "lha", "rha", "lhi", "rhi", "lkn", "rkn", "lan", "ran", "lto", "rto"]
BODY = ["lsh", "rsh", "lel", "rel", "lhi", "rhi", "lkn", "rkn"]
RIDE, AIR, GRIND, WALL, BAIL = range(5)
FPS, HEIGHT, BOARD, ASPECT, DECK = 60.0, 1.80, 0.80, 16.0 / 9.0, 0.11
GRINDS = ("50-50", "5-0", "Nosegrind", "Crooked", "Smith", "Feeble", "Boardslide", "Lipslide", "Noseslide", "Tailslide")
FLAT = 0.97
TICK = 1 / 120.0
ON = 0.9                       # so much of a foot is on the board (the animator's own measure, which a push is told by)
SOLE = 0.05                    # m: the toe joints are so far over the soles (standing on the board they are 0.16 over the ground; soles 0.11, as the games' were taken)
TOE, ANKLE = 0.160, 0.200      # m over the board's origin (the bottom of its wheels), standing on it: lot, first play
K_THEIRS = 3.679


class Rec:
    def __init__(self, c, ev, meta):
        self.c, self.ev, self.meta = c, ev, meta

    @property
    def n(self):
        return len(self.c["t"])

    def f(self, t, play=None):
        """The first picture that shows what had happened by t."""
        tt = self.c["t"]
        if play is None:
            return int(np.searchsorted(tt, t - 1e-4))
        idx = np.nonzero(self.c["play"] == play)[0]
        if len(idx) == 0:
            return self.n
        return int(idx[0] + np.searchsorted(tt[idx], t - 1e-4))


def load(prefix):
    h = json.load(open(prefix + ".json"))
    a = np.fromfile(prefix + ".bin", "<f4").reshape(h["rows"], len(h["cols"])).astype(float)
    c = {}
    for i, name in enumerate(h["cols"]):
        if "." in name:
            b, k = name.split(".")
            c.setdefault(b, np.zeros((h["rows"], 3)))[:, "xyz".index(k)] = a[:, i]
        else:
            c[name] = a[:, i]
    # the recorder writes when the drawn place is of (a tick behind); the pose is of the tick that was just worked out: that is the picture's time
    c["t"] = c["t"] + TICK
    for e in h["events"]:
        if e["e"] in ("hud_name", "hud_note"):
            e["t"] += TICK
    return Rec(c, h["events"], h.get("meta", {}))


def cut(r):
    """What comes after the end of the tape (nobody's hands) is not of the run."""
    if not r.meta.get("tape_ticks"):
        return r
    end = r.meta["tape_ticks"] * TICK + 1e-6
    m = r.c["t"] <= end
    return Rec({k: v[m] for k, v in r.c.items()}, [e for e in r.ev if e["t"] <= end], r.meta)


def split(r):
    """A recording of many plays as one recording a play."""
    if "play" not in r.c or r.n == 0:
        return [r]
    out = []
    for p in np.unique(r.c["play"]):
        m = r.c["play"] == p
        out.append(Rec({k: v[m] for k, v in r.c.items()}, [e for e in r.ev if e.get("play", p) == p], dict(r.meta, play=int(p))))
    return out


def stat(v, unit="", note=""):
    v = [float(x) for x in v if x is not None and np.isfinite(x)]
    if not v:
        return {"n": 0, "note": note}
    d = {"mean": float(np.mean(v)), "min": min(v), "max": max(v), "n": len(v), "samples": v}
    if unit:
        d["unit"] = unit
    if note:
        d["note"] = note
    return d


# --- pieces --------------------------------------------------------------------------------------------------------------------

def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def feet(r):
    """The middle of both soles (theirs: of the six foot points at their edges)."""
    return 0.5 * (r.c["lto"] + r.c["rto"]) - SOLE * r.c["up"]


def on_board(r, side):
    """Is this foot on the deck: its toes within 2.5 cm of where they are when he stands on it, its ankle not higher than a lifted heel's, over the deck, the board right way up?"""
    y, z = r.c["board_y"], r.c["board_z"]
    x = np.cross(y, z)
    ok = np.ones(r.n, bool)
    for j, h, most in (("to", TOE, 0.025), ("an", ANKLE, 0.07)):
        d = r.c[side + j] - r.c["board"]
        hh = np.einsum("ij,ij->i", d, y)
        ok &= (hh < h + most) & (hh > h - 0.05) & (np.abs(np.einsum("ij,ij->i", d, x)) < 0.20) & (np.abs(np.einsum("ij,ij->i", d, z)) < 0.50)
    return ok


def ankles(r):
    return 0.5 * (r.c["lan"] + r.c["ran"])


def hip_over_feet(r):
    return np.einsum("ij,ij->i", r.c["hips"] - feet(r), r.c["up"])


def med3(x):
    y = x.copy()
    if len(x) > 2:
        y[1:-1] = np.median(np.stack([x[:-2], x[1:-1], x[2:]]), axis=0)
    return y


def airs(r):
    """Every flight: from the wheels' leaving to the landing, the lock, the wall or the fall that ends it."""
    out, cur = [], None
    for e in r.ev:
        k = e["e"]
        if k == "air":
            cur = {"t0": e["t"], "kind": e.get("kind"), "vert": bool(e.get("vert")), "group": e.get("group"), "flips": [], "catches": [], "more": 0, "grabs": 0, "ev": e}
        elif cur is not None and k == "flip":
            cur["flips"].append(e["t"])
            cur.setdefault("flip_ids", []).append(e.get("id"))
        elif cur is not None and k == "flip_more":
            cur["more"] += 1
        elif cur is not None and k == "catch":
            cur["catches"].append(e["t"])
        elif cur is not None and k == "grab":
            cur["grabs"] += 1
        elif cur is not None and k in ("land", "lock", "wall", "bail"):
            cur.update(t1=e["t"], end=k, land=e, secs=e["t"] - cur["t0"], spin=float(e.get("spin") or 0.0))
            out.append(cur)
            cur = None
    return out


def parabola(t, y):
    """(gravity, height of the top) of a parabola through heights, as heights.py; what lies over 2.5 robust deviations off is left out."""
    t = np.asarray(t, float)
    A = np.stack([np.ones(len(t)), t, t * t], 1)
    ok = np.ones(len(t), bool)
    for _ in range(4):
        x, *_ = np.linalg.lstsq(A[ok], y[ok], rcond=None)
        res = y - A @ x
        mad = np.median(np.abs(res[ok])) * 1.4826 + 1e-6
        ok = np.abs(res) < 2.5 * max(mad, 0.1)
    tap = -x[1] / (2 * x[2])
    return float(-2 * x[2]), float(x[0] + x[1] * tap + x[2] * tap ** 2)


def landing(r, f0, roll, most=40):
    """Seconds from touchdown to the lowest hips and from there to nine tenths of the way back to rolling height; hips as shares of that height.
    What is read ends where he leaves the ground or loads the next jump: a crouch that is the next jump's is not a landing's."""
    H = med3(hip_over_feet(r))
    st, ld = r.c["st"], r.c["loading"]
    if f0 >= r.n:
        return {"down": None, "up": None, "lowest": None, "before": None}
    end = f0
    while end + 1 < r.n and end - f0 < most and st[end + 1] == RIDE and not (ld[end + 1] > 0.5):
        end += 1
    out = {"down": None, "up": None, "lowest": None, "before": float(np.median(H[max(0, f0 - 5):max(1, f0)])) / roll if f0 > 0 else None}
    if st[f0] != RIDE or ld[f0] > 0.5:
        return out
    k = f0 + int(np.argmin(H[f0:end + 1]))
    if k >= end:                      # still going down where the reading ends
        return out
    out["down"], out["lowest"] = (k - f0) / FPS, float(H[k]) / roll
    f = k
    while f + 1 < r.n and f - k < 120 and st[f] == RIDE and ld[f] < 0.5 and r.c["push_t"][f] < 0.0 and r.c["manual"][f] == 0:
        if H[f] > H[k] + 0.9 * (roll - H[k]):
            out["up"] = (f - k) / FPS
            break
        f += 1
    return out


def pop_at(r, f0):
    """The largest one-picture change of the pose near a touchdown: bodystats.py's rule."""
    F = np.arange(f0 - 6, f0 + 25)
    if F[0] < 0 or F[-1] >= r.n:
        return None
    fm = feet(r)[F]
    rel = np.stack([r.c[j][F] - fm for j in BODY], 1) / HEIGHT
    step = np.linalg.norm(np.diff(rel, axis=0), axis=2).mean(1)
    j = int(np.argmax(step[2:14])) + 2
    others = np.delete(step, [j])
    nb = max(step[j - 1], step[j + 1])
    iso, ratio = step[j] / max(nb, 1e-6), step[j] / max(float(np.median(others)), 1e-6)
    return {"step": float(step[j]), "iso": float(iso), "ratio": float(ratio), "replaced": bool(iso >= 2.4 and step[j] >= 0.07), "fast": bool(ratio > 3.5 and step[j] > 0.05)}


def own(r, f):
    """The eight joints in a frame at his feet, turned with the way he travels."""
    o = ankles(r)[f]
    z = -unit(r.c["fwd"][f])
    x = unit(np.cross(r.c["up"][f], z))
    y = np.cross(z, x)
    J = np.stack([r.c[j][f] for j in BODY], 1) - o[:, None, :]
    return np.stack([np.einsum("fjk,fk->fj", J, a) for a in (x, y, z)], 2)


def settled(r, f0, state):
    """measure_ours.gd's rule: seconds until the pose is the one he holds 0.55 to 0.80 s later (within 2 cm and 15 % of what it was)."""
    f2 = f0 + 48
    if f2 >= r.n or np.any(r.c["st"][f0:f2 + 1] != state):
        return None
    P = own(r, np.arange(f0, f2 + 1))
    mean = P[33:].mean(0)
    d = np.linalg.norm(P - mean, axis=2).mean(1)
    lim = 0.02 + 0.15 * d[0]
    k = len(d) - 1
    while k > 0 and d[k - 1] < lim:
        k -= 1
    return k / FPS


def pull(r, f0):
    """How far the drawn board moves across the edge (not along it) in the picture of the lock and the two after it, m. Its own fall is in it, as in theirs."""
    if f0 < 1 or f0 + 6 >= r.n:
        return None
    B = r.c["board"]
    g = unit(B[f0 + 6] - B[f0 + 3])
    w = 0.0
    for k in range(3):
        d = B[f0 + k] - B[f0 + k - 1]
        w += float(np.linalg.norm(d - (d @ g) * g))
    return w


def project(r, p, f):
    """Where world points are in the picture: share from the left, share from the top, distance before the lens."""
    d = p - r.c["cam"][f]
    x, y, z = np.einsum("ij,ij->i", d, r.c["cam_x"][f]), np.einsum("ij,ij->i", d, r.c["cam_y"][f]), -np.einsum("ij,ij->i", d, r.c["cam_z"][f])
    h = 2 * np.tan(np.radians(r.c["fov"][f]) / 2) * np.maximum(z, 1e-6)
    return 0.5 + x / (h * ASPECT), 0.5 - y / h, z


def extents(r, f):
    f = np.arange(r.n)[f]
    V = np.stack([project(r, r.c[j][f], f)[1] for j in JOINTS], 1)
    Z = np.stack([project(r, r.c[j][f], f)[2] for j in JOINTS], 1)
    e = V.max(1) - V.min(1)
    e[(Z < 0.2).any(1)] = np.nan
    return e


def extent(r, f):
    e = extents(r, f)
    return float(np.nanmedian(e)) if len(e) and np.isfinite(e).any() else None


def horizon_row(pitch, fov):
    """Share of the frame from the top; pitch in degrees, negative looks down."""
    return 0.5 + 0.5 * np.tan(np.radians(pitch)) / np.tan(np.radians(fov) / 2)


def cam_yaw(r):
    f = -r.c["cam_z"]
    return np.arctan2(f[:, 0], -f[:, 2])


def cam_pitch(r):
    return np.degrees(np.arcsin(np.clip(-r.c["cam_z"][:, 1], -1, 1)))


def cam_roll(r):
    fw, right = -r.c["cam_z"], r.c["cam_x"]
    n = np.array([0.0, 1.0, 0.0])
    hor = unit(np.cross(fw, n))
    up = np.cross(hor, fw)
    a = np.degrees(np.arctan2(np.einsum("ij,ij->i", right, up), np.einsum("ij,ij->i", right, hor)))
    return (a + 90.0) % 180.0 - 90.0


def wrap(a):
    return (a + np.pi) % (2 * np.pi) - np.pi


def heading(r):
    v = r.c["vel"]
    return np.arctan2(v[:, 0], -v[:, 2])


def yaw_lag(head, yaw, dt):
    """(time constant, correlation, offset) of a camera that follows: metrics.py's regression of the angle between travel and look on the camera's yaw rate."""
    yr = np.gradient(np.unwrap(yaw)) / dt
    lag = wrap(head - yaw)
    if len(yr) <= 12 or np.ptp(np.degrees(yr)) <= 25:
        return None, None, None
    A = np.stack([yr, np.ones(len(yr))], 1)
    x, *_ = np.linalg.lstsq(A, lag, rcond=None)
    return float(x[0]), float(np.corrcoef(yr, lag)[0, 1]), float(x[1])


def windows(r, least=24, after=18):
    """Unbroken rolling on flat ground, from 0.3 s after whatever was before it: (first picture, last picture)."""
    sp = np.linalg.norm(r.c["vel"], axis=1)
    ok = (r.c["st"] == RIDE) & (r.c["up"][:, 1] > FLAT) & (r.c["manual"] == 0) & (r.c["falling"] < 0.5) & (sp > 0.05)
    out, a = [], None
    for i in range(r.n + 1):
        on = i < r.n and ok[i] and (i == 0 or not (a is not None) or (r.c["cuts"][i] == r.c["cuts"][i - 1]))
        if on and a is None:
            a = i
        elif not on and a is not None:
            if i - 1 - (a + after) + 1 >= least:
                out.append((a + after, i - 1))
            a = None
    return out


def turn_at(r, f0, f1):
    """The largest turn of the ankles-to-neck line in the picture between two successive pictures, degrees."""
    f0, f1 = max(f0, 1), min(f1, r.n - 1)
    f = np.arange(f0 - 1, f1 + 1)
    ua, va, za = project(r, ankles(r)[f], f)
    un, vn, zn = project(r, r.c["neck"][f], f)
    a = np.unwrap(np.arctan2((un - ua) * ASPECT, va - vn))
    ok = (za > 0.2) & (zn > 0.2)
    d = np.abs(np.degrees(np.diff(a)))
    d = d[ok[1:] & ok[:-1]]
    return float(d.max()) if len(d) else None


def spans(mask):
    m = np.concatenate([[0], np.asarray(mask, int), [0]])
    d = np.diff(m)
    return list(zip(np.nonzero(d == 1)[0].tolist(), np.nonzero(d == -1)[0].tolist()))


def feet_back(r, t0, t1):
    """The picture in which both feet are on the board again for good (by the touchdown, or up to a quarter of a second after it); its time."""
    a, b = r.f(t0), min(r.f(t1), r.n - 1)
    on = on_board(r, "l") & on_board(r, "r")
    if on[a:b + 1].all():
        return None
    if on[b]:
        f = b
        while f > a and on[f - 1]:
            f -= 1
        return float(r.c["t"][f])
    for f in range(b, min(b + 16, r.n)):
        if on[f]:
            return float(r.c["t"][f])
    return None


def camera_jumps(r):
    """Pictures in which the view is somewhere else: 12 degrees or half a metre more than it was moving (camera_test.gd's rule). A cut after a fall is none of them."""
    yaw, pos = np.unwrap(cam_yaw(r)), r.c["cam"]
    n, have = 0, 0
    for i in range(1, r.n):
        if r.c["cuts"][i] != r.c["cuts"][i - 1] or r.c["falling"][i] > 0.5 or r.c["since_cut"][i] < 0.12 or r.c["play"][i] != r.c["play"][i - 1]:
            have = 0
            continue
        dy, dp = np.degrees(yaw[i] - yaw[i - 1]), pos[i] - pos[i - 1]
        if have and (abs(dy - dy0) > 12.0 or np.linalg.norm(dp - dp0) > 0.5):
            n += 1
            have = 0                  # (it is somewhere else now: from here on anew)
            continue
        dy0, dp0, have = dy, dp, 1
    return n


def foot_slide(r, f0, f1, side):
    """The share of the board's way that the foot on the ground goes along with it (pushslide.py: net, along the way)."""
    u = r.c["pos"][f1] - r.c["pos"][f0]
    L = float(np.linalg.norm(u))
    if L < 1e-6:
        return None
    P = 0.5 * (r.c[side + "an"] + r.c[side + "to"])
    return abs(float((P[f1] - P[f0]) @ (u / L))) / L


# --- all of it ------------------------------------------------------------------------------------------------------------------

def rolling_height(recs):
    """Hip height over the feet, rolling upright with nothing pressed, from the lot's first play."""
    for r in recs:
        if r.meta.get("name") == "roll":
            m = (np.arange(r.n) > 60) & (r.c["push_t"] < 0)
            return float(hip_over_feet(r)[m].mean())
    return None


def name_plays(recs):
    for r in recs:
        for p, name, _ in r.meta.get("plays", []):
            if p == r.meta.get("play"):
                r.meta["name"] = name
    return recs


class Bag(dict):
    def add(self, key, v):
        if v is not None and np.isfinite(v):
            self.setdefault(key, []).append(float(v))


def flat_at(r, t):
    f = min(max(r.f(t) - 1, 0), r.n - 1)
    return r.c["up"][f, 1] > FLAT


def land_flat(a):
    u = a["land"].get("up") or a["land"].get("up_now") or [0, 1, 0]
    return u[1] > FLAT


def ollies_and_flips(r, B, roll):
    FT = feet(r)[:, 1]
    A = airs(r)
    H = hip_over_feet(r)
    for a in A:
        f0, f1 = r.f(a["t0"]), r.f(a["t1"])
        if f1 >= r.n - 1 or f0 < 2 or a["vert"] or a["kind"] != "pop" or a["end"] != "land":
            continue
        flips = len(a["flips"])
        if flips == 0 and a["grabs"] == 0 and abs(a["spin"]) < 90 and flat_at(r, a["t0"]) and land_flat(a) and abs(float(a["land"].get("drop") or 0.0)) <= 0.15:
            rise = f0
            while rise > 1 and r.c["hips"][rise, 1] - r.c["hips"][rise - 1, 1] > 0.001:
                rise -= 1
            B.add("ollie.rise_to_wheels_off", (f0 - rise) / FPS)
            B.add("ollie.wheels_off_to_touchdown", a["secs"])
            B.add("ollie.rise_to_touchdown", a["secs"] + (f0 - rise) / FPS)
            pit = np.degrees(np.arcsin(np.clip(np.abs(r.c["board_z"][:, 1]), 0, 1)))
            on = on_board(r, "l") & on_board(r, "r")
            started = False
            for f in range(f0, f1):
                started = started or pit[f] > 12.0
                if started and pit[f] < 8.0 and on[f]:
                    B.add("ollie.wheels_off_to_board_level", r.c["t"][f] - a["t0"])
                    break
            B.add("ollie.apex_height", r.c["board"][f0:f1, 1].max() - r.c["pos"][f1, 1])
            t, y = r.c["t"][f0:f1], FT[f0:f1]
            if len(t) >= 6:
                B.add("ollie.gravity", parabola(t - t[0], y)[0])
            h = med3(H)
            pre = h[max(0, rise - 30):rise + 3]
            drop, i0, j0 = 0.0, 0, 0
            for i in range(len(pre)):
                j = i + int(np.argmin(pre[i:]))
                if pre[i] - pre[j] > drop:
                    drop, i0, j0 = pre[i] - pre[j], i, j
            B.add("ollie.hip_drop_before_pop", drop)
            base = max(0, rise - 30)
            if drop > 0.08:
                k0 = next((k for k in range(i0, j0 + 1) if pre[k] < pre[i0] - 0.2 * drop), i0)
                ups = [k for k in range(base, rise + 5) if h[k] <= pre[j0] + 0.02]
                B.add("ollie.visible_crouch_time", ((ups[-1] if ups else base + j0) - base - k0) / FPS)
            lowf = [f for f in range(rise - 8, rise + 4) if f >= 0 and h[f] <= h[max(rise - 8, 0):rise + 3].min() + 0.02]
            if lowf:
                top = max(lowf) + int(np.argmax(h[max(lowf):rise + 15]))
                B.add("ollie.leg_extension_time", (top - max(lowf)) / FPS)
            camera_of_ollie(r, B, f0, f1, FT)
        if flips:
            B.add("flip.wheels_off_to_touchdown", a["secs"])
            flat = a["secs"] <= 0.9
            if flat:
                B.add("flip.flat_wheels_off_to_touchdown", a["secs"])
            B.add("flip.start_delay_after_wheels_off", a["flips"][0] - a["t0"])
            if flips == 1 and a["more"] == 0 and a["catches"]:
                B.add("flip.rotation_time", a["catches"][0] - a["flips"][0])
                if flat:
                    B.add("flip.flat_rotation_time", a["catches"][0] - a["flips"][0])
            c = feet_back(r, a["flips"][-1], a["t1"])
            if c is not None:
                B.add("flip.wheels_off_to_catch", c - a["t0"])
                B.add("flip.catch_to_touchdown", a["t1"] - c)
                if flips == 1:
                    B.add("flip.catch_fraction_of_air", (c - a["t0"]) / a["secs"])
        if a["secs"] >= 0.2:
            mid = (f0 + f1) // 2
            B.add("picture_height.street_air_middle", extent(r, slice(mid - 3, mid + 4)))
    for a in A:
        if a["kind"] == "pop" and a["end"] == "land":
            B.add("air.wheels_off_to_touchdown", a["secs"])
        if a["kind"] == "pop" and a["end"] == "lock" and flat_at(r, a["t0"]):
            B.add("grind.wheels_off_to_contact", a["secs"])
    return A


def camera_of_ollie(r, B, f0, f1, FT):
    ground = r.c["pos"][max(f0 - 2, 0), 1]
    cam = r.c["cam"]
    ft = feet(r)
    dist = np.hypot(cam[:, 0] - ft[:, 0], cam[:, 2] - ft[:, 2])
    pit = cam_pitch(r)
    k = f0 + int(np.argmax(FT[f0:f1 + 1]))
    B.add("camera.ollie_cam_up_at_apex", cam[k, 1] - ground)
    B.add("camera.ollie_cam_over_feet_at_apex", cam[k, 1] - (FT[k] - DECK))
    B.add("camera.ollie_dist_at_apex", dist[k])
    B.add("camera.ollie_pitch_at_apex", pit[k])
    g1 = r.c["pos"][f1, 1]
    B.add("camera.ollie_cam_up_at_touchdown", cam[f1, 1] - g1)
    B.add("camera.ollie_dist_at_touchdown", dist[f1])
    B.add("camera.ollie_pitch_at_touchdown", pit[f1])
    for q in (10, 20, 30):
        if f1 + q < r.n and np.all(r.c["st"][f1:f1 + q + 1] == RIDE) and np.all(r.c["up"][f1:f1 + q + 1, 1] > FLAT):
            B.add("camera.ollie_height_%d_frames_after_touchdown" % q, cam[f1 + q, 1] - r.c["pos"][f1 + q, 1])


def vert(r, B, A, roll):
    FT = feet(r)[:, 1]
    pit, rol = cam_pitch(r), cam_roll(r)
    for a in A:
        if not a["vert"] or a["end"] not in ("land", "lock"):
            continue
        f0, f1 = r.f(a["t0"]), r.f(a["t1"])
        if f1 >= r.n - 1 or f0 < 2 or (a["end"] == "land" and land_flat(a)):
            continue                                  # (on to the deck or the flat: not back into a ramp)
        B.add("vert.air_coping_to_touchdown", a["secs"])
        trick = bool(a["flips"] or a["grabs"] or abs(a["spin"]) >= 180)
        if trick:
            B.add("_vert_secs_trick", a["secs"])
        y0 = FT[f0]
        top = f0 + int(np.argmax(FT[f0:f1 + 1]))
        cop = None
        for f in range(top, f1 + 1):
            if FT[f] <= y0:
                cop = f
                break
        if cop is None:                               # he comes down on something higher than the coping he left
            continue
        tc = r.c["t"][cop]
        if f1 > cop or a["end"] == "land":
            if cop <= f1:
                T = tc - a["t0"]
                B.add("vert.air_coping_to_coping", T)
                B.add("vert.coping_to_wheels_down", max(0.0, a["t1"] - tc))
                h = FT[f0:cop + 1].max() - 0.5 * (FT[f0] + FT[cop])
                B.add("vert.apex_over_coping", h)
                if trick:
                    B.add("_vert_h_trick", h)
                if T > 0.1:
                    B.add("vert.height_coefficient", h / T ** 2)
                    B.add("_vert_T", T)
                if cop - f0 >= 8:
                    B.add("vert.gravity", parabola(r.c["t"][f0:cop + 1] - a["t0"], FT[f0:cop + 1])[0])
                B.add("camera.vert_pitch_at_takeoff", pit[f0])
                B.add("camera.vert_pitch_at_reentry", pit[cop])
                w = slice(max(f0 - 10, 0), min(cop + 11, r.n))
                B.add("camera.vert_lowest_pitch", pit[w].min())
                d = [f for f in range(max(f0 - 10, 0), min(f1 + 1, r.n)) if pit[f] < -45.0]
                if d:
                    B.add("camera.vert_frames_to_45_down", d[0] - f0)
                q = [abs(rol[f]) for f in range(f0, cop + 1) if pit[f] > -60.0]
                if q:
                    B.add("camera.vert_largest_roll", max(q))
                B.add("camera.vert_fastest_pitch", np.abs(np.gradient(pit, 1 / FPS))[w].max())
        if a["secs"] >= 0.2:
            mid = (f0 + f1) // 2
            B.add("picture_height.vert_air_middle", extent(r, slice(mid - 5, mid + 6)))


def landings(r, B, A, roll):
    for a in A:
        if a["end"] != "land" or a["secs"] < 0.2:
            continue
        f = r.f(a["t1"])
        if f >= r.n - 1:
            continue
        p = pop_at(r, f)
        if p is not None:
            B.add("landing.share_with_pose_replaced_in_one_frame", float(p["replaced"]))
            B.add("landing.share_with_fast_first_frames", float(p["fast"]))
        flat = land_flat(a)
        if not flat:
            B.add("_slope_turns", turn_at(r, f - 1, f + 2))
        kind = "flat" if flat else ("vert" if a["vert"] else None)
        if kind is None:
            continue
        L = landing(r, f, roll)
        B.add("landing.%s_hip_height_just_before_touchdown" % kind, L["before"])
        B.add("landing.%s_lowest_hip_height" % kind, L["lowest"])
        B.add("landing.%s_touchdown_to_lowest" % kind, L["down"])
        B.add("landing.%s_lowest_to_rolling_stance" % kind, L["up"])
        if flat and L["down"] is not None and L["up"] is not None:
            B.add("landing.flat_touchdown_to_rolling_stance", L["down"] + L["up"])
            if L["before"] is not None:
                B.add("_compress", L["before"] - L["lowest"])


def grinds(r, B):
    H = med3(hip_over_feet(r))
    sp = np.linalg.norm(r.c["vel"], axis=1)
    names = [e for e in r.ev if e["e"] == "hud_name"]
    for e in r.ev:
        if e["e"] != "lock":
            continue
        f = r.f(e["t"])
        if f < 2 or f >= r.n - 1:
            continue
        g = f
        while g + 1 < r.n and r.c["st"][g + 1] == GRIND:
            g += 1
        w = pull(r, f)
        if w is not None:
            B.add("grind.pull_onto_rail", w)
            B.add("grind.pull_onto_rail_boards", w / BOARD)
        B.add("_grind_turns", turn_at(r, f - 1, f + 2))
        end = min(f + 22, g)
        k = f + int(np.argmin(H[f:end + 1]))
        if k < end:
            B.add("grind.contact_to_lowest", (k - f) / FPS)
        s = settled(r, f, GRIND)
        B.add("grind.contact_to_settled_pose", s)
        q = f + int(round((s if s is not None else 0.31) * FPS))
        if q + 10 <= g:
            B.add("picture_height.grind_settled", extent(r, slice(q, q + 11)))
        for x in names:
            if e["t"] - 0.02 <= x["t"] <= e["t"] + 1.5 and any(n in x["name"] for n in GRINDS):
                B.add("grind.contact_to_name_shown", max(0.0, x["t"] - e["t"]))
                break
        if g - f >= 18:
            d = np.linalg.norm(np.diff(r.c["pos"][f:g + 1], axis=0), axis=1).sum()
            B.add("speed.on_rail", d / ((g - f) / FPS))
            m = np.zeros(r.n, bool)
            m[max(0, f - 90):f] = True
            m &= (r.c["st"] == RIDE) & (r.c["up"][:, 1] > FLAT)
            if m.sum() >= 20:
                B.add("speed.rolling_next_to_rail", float(np.median(sp[m])))


def manuals(r, B):
    sp = np.linalg.norm(r.c["vel"], axis=1)
    names = [e for e in r.ev if e["e"] == "hud_name"]
    lands = [e["t"] for e in r.ev if e["e"] == "land"]
    has_hud = "h_meter" in r.c and r.c["h_meter"].max() > 0
    meter = (r.c["h_meter"] > 0.3) & (r.c["manual"] != 0) if has_hud else r.c["manual"] != 0
    for a, b in spans(r.c["manual"] != 0):
        if b - a < 6 or a < 2:
            continue
        t0 = r.c["t"][a]
        L = [t for t in lands if t0 - 0.25 <= t <= t0 + 0.03]
        on = next((f for f in range(a, b) if meter[f]), None)
        if L:
            B.add("manual.touchdown_to_settled_balance", settled(r, r.f(L[-1]), RIDE))
        if on is not None:
            s = settled(r, on, RIDE) if np.all(r.c["manual"][on:min(on + 49, r.n)] != 0) else None
            B.add("manual.meter_to_settled_balance", s)
            for x in names:
                if r.c["t"][on] - 0.02 <= x["t"] <= r.c["t"][on] + 1.5 and "Manual" in x["name"]:
                    B.add("manual.meter_to_name_shown", max(0.0, x["t"] - r.c["t"][on]))
                    break
            q = on + int(round((s if s is not None else 0.30) * FPS))
            if q + 8 <= b:
                B.add("picture_height.manual_settled", extent(r, slice(q, q + 9)))
        if b - a >= 20:
            B.add("speed.in_manual", float(np.median(sp[a:b])))
        nxt = [e for e in r.ev if e["e"] == "air" and r.c["t"][b - 1] - 0.05 <= e["t"] <= r.c["t"][b - 1] + 0.25]
        if nxt and on is not None:
            off = next((f for f in range(on, min(b + 3, r.n)) if not meter[f]), None)
            if off is not None:
                B.add("manual.meter_off_to_wheels_off", max(0.0, nxt[0]["t"] - r.c["t"][off]))


def falls(r, B):
    loss = None
    for e in r.ev:
        if e["e"] == "bail":
            loss = e["t"]
            f = r.f(loss)
            if 3 < f < r.n - 3:
                B.add("bail.body_turn_in_one_picture_at_start", turn_at(r, f - 1, f + 2))
        elif e["e"] == "respawn" and loss is not None:
            # (the lot: nothing pressed, and POP tapped until he is up, are two things)
            mash = r.meta.get("name", "").startswith(("bail1", "random"))
            if mash:
                B.add("_bail_mash", e["t"] - loss)
                loss = None
                continue
            B.add("bail.loss_to_upright_on_board", e["t"] - loss)
            # under control: rolling on the board in a picture that is not faded by a cut
            f = r.f(e["t"])
            while f < r.n and not (r.c["st"][f] == RIDE and r.c["falling"][f] < 0.5):
                f += 1
            if f < r.n:
                B.add("bail.loss_to_control_clean", max(e["t"], r.c["t"][f]) - loss)
            loss = None


def off_deck(r, s, a, b):
    """How far this foot is at most from the line of the deck between two pictures, m."""
    d = 0.5 * (r.c[s + "an"][a:b] + r.c[s + "to"][a:b]) - r.c["board"][a:b] - 0.18 * r.c["board_y"][a:b]
    z = r.c["board_z"][a:b]
    return float(np.linalg.norm(d - np.einsum("ij,ij->i", d, z)[:, None] * z, axis=1).max())


def pushes(r, B):
    """A single push: one foot off the board, once down on the ground, and on again, while he rolls."""
    sp = np.linalg.norm(r.c["vel"], axis=1)
    for k in (0, 1):
        for a, b in spans(r.c["att%d" % k] < ON):
            if b >= r.n or a == 0 or np.any(r.c["st"][a:b] != RIDE) or not np.any(r.c["push_t"][a:b] >= 0.0) or sp[a:b].min() < 0.5 or r.c["att%d" % k][a:b].min() > 0.5:
                continue
            down = [(a + x, a + y - 1) for x, y in spans(r.c["planted"][a:b] > 0.5)]
            if len(down) == 1:
                B.add("push.foot_off_to_foot_on", (b - a) / FPS)
            s = max("lr", key=lambda q: off_deck(r, q, a, b))
            for fa, fb in down:
                if fb - fa >= 3 and np.linalg.norm(r.c["pos"][fb] - r.c["pos"][fa]) > 0.15:
                    B.add("push.foot_slides_share_of_travel", foot_slide(r, fa, fb, s))


def rolling(r, B, roll):
    sp = np.linalg.norm(r.c["vel"], axis=1)
    yaw, head, pit = cam_yaw(r), heading(r), cam_pitch(r)
    ft = feet(r)
    body = 0.5 * (r.c["hips"] + r.c["neck"])
    H = hip_over_feet(r) / roll
    for a, b in windows(r):
        w = slice(a, b + 1)
        f = np.arange(a, b + 1)
        v = float(np.median(sp[w]))
        slow = v < 3.0
        kind = "slow" if slow else "cruise"
        dist = np.hypot(r.c["cam"][w, 0] - ft[w, 0], r.c["cam"][w, 2] - ft[w, 2])
        B.add("speed.slow_windows" if slow else "speed.cruise", v)
        B.add("camera.distance_behind_" + kind, float(np.median(dist)))
        yr = np.gradient(np.unwrap(yaw[w])) * FPS
        tau, corr, _ = yaw_lag(head[w], yaw[w], 1 / FPS)
        if tau is not None and corr > 0.85:
            B.add("camera.yaw_time_constant_" + kind, tau)
        u, vn, z = project(r, r.c["neck"][f], f)
        uf, vf, _ = project(r, ft[f], f)
        lean = np.degrees(np.arctan2((u - uf) * ASPECT, vf - vn))
        deg = np.degrees(np.abs(yr))
        # (theirs are told by the camera's turning, which follows him; ours also turns by itself after a landing: a carve is his own turning)
        hr = np.degrees(np.abs(np.gradient(np.unwrap(head[w])) * FPS))
        straight, turning = hr < 12, hr > 60
        if not slow and turning.sum() >= 3 and straight.sum() >= 4:
            B.add("turning.body_lean_change", float(np.median(np.abs(lean[turning] - np.median(lean[straight])))))
        if slow:
            continue
        B.add("camera.distance_3d_cruise", float(np.median(np.linalg.norm(r.c["cam"][w] - body[w], axis=1))))
        B.add("camera.height_above_ground_cruise", float(np.median(r.c["cam"][w, 1] - r.c["pos"][w, 1])))
        B.add("camera.pitch_cruise", float(np.median(pit[w])))
        B.add("camera.horizon_row", float(np.median(horizon_row(pit[w], r.c["fov"][w]))))
        B.add("camera.head_row", float(np.median(project(r, r.c["top"][f], f)[1])))
        B.add("camera.feet_row", float(np.median(vf)))
        B.add("camera.lateral_offset", float(np.median(uf)) - 0.5)
        B.add("camera.max_lag_angle", float(np.percentile(np.abs(np.degrees(wrap(head[w] - yaw[w]))), 95)))
        p90 = float(np.percentile(deg, 90))
        h90 = float(np.percentile(hr, 90))
        if p90 > 60 and h90 > 60:
            B.add("turning.camera_yaw_rate_in_carves", p90)
            B.add("turning.heading_rate_in_carves", h90)
        B.add("picture_height.rolling", extent(r, w))
        if float(np.median(H[w])) >= 0.95:
            B.add("picture_height.rolling_upright", extent(r, w))


def notices(ev, gap=1.0):
    """(words, from, to): what fades for a moment because he is there, and comes back, is one."""
    out = []
    N = [e for e in ev if e["e"] == "hud_note"]
    for i, e in enumerate(N[:-1]):
        if e["name"] == "":
            continue
        if out and out[-1][0].split("|")[0] == e["name"].split("|")[0] and e["t"] - out[-1][2] <= gap:
            out[-1] = (out[-1][0], out[-1][1], N[i + 1]["t"])
        else:
            out.append((e["name"], e["t"], N[i + 1]["t"]))
    return out


def screen(r, B):
    if "h_score" not in r.c or r.c["h_score"].max() <= 0:
        return
    S = r.meta.get("hud_size") or [1920, 1080]
    area = S[0] * S[1] / 100.0
    key = r.c["a_keyline"][r.c["h_keyline"] > 0.3]
    if "a_idle" in r.c:
        B.add("hud.coverage_idle", float(np.median(r.c["a_idle"][r.c["h_score"] > 0.3])) / area)
    else:                        # (a recording of before: the boxes that game kept for the sum and the clock)
        B.add("hud.coverage_idle", (360 * 112 + 200 * 76 + (float(np.median(key)) if len(key) else 0.0)) / area)
    m = (r.c["h_rows"] > 0.5) & (r.c["h_number"] > 0.5)
    if m.sum() > 30:
        B.add("hud.coverage_trick_line", float(np.median(r.c["a_line"][m])) / area)
    for key, st in (("hud.coverage_grind_arc", r.c["st"] == GRIND), ("hud.coverage_manual_arc", (r.c["manual"] != 0) & (r.c["st"] == RIDE))):
        m = (r.c["h_meter"] > 0.3) & st
        if m.sum() > 5:
            B.add(key, float(np.median(r.c["a_meter"][m])) / area)
    for name, t0, t1 in notices(r.ev):
        f0, f1 = r.f(t0), r.f(t1)
        seen = r.c["h_note"][f0:f1] > 0.3
        if not seen.any():
            continue
        goal = name.split("|")[-1].startswith(("Goal done", "Line found"))
        k = np.nonzero(seen)[0]
        B.add("hud.goal_banner_on_screen" if goal else "hud.notice_on_screen", (k[-1] - k[0] + 1) / FPS)
        B.add("hud.coverage_goal_banner" if goal else "hud.coverage_notice", float(np.median(r.c["a_note"][f0:f1][seen])) / area)
    lands = [e["t"] for e in r.ev if e["e"] in ("land", "grind_end", "manual_end")]
    up = (r.c["h_paid"] > 0.3) | (r.c["h_paid_b"] > 0.3) | (r.c["h_out"] > 0.3)
    sp = spans(up)
    for e in r.ev:
        if e["e"] == "score" and e.get("k") == "bank" and float(e.get("value") or 0) > 0:
            f = r.f(e["t"])
            s = next(((a, b) for a, b in sp if a <= f + 12 and b > f), None)
            if s is None or s[1] >= r.n - 1:
                continue
            B.add("hud.landed_score_on_screen", (s[1] - max(s[0], f)) / FPS)
            L = [t for t in lands if t <= e["t"] + 1e-6]
            if L:
                B.add("hud.touchdown_to_landed_score", r.c["t"][max(s[0], f)] - L[-1])
                # ... and when the figure of the line first says what is paid in the end (since round 4 it says what the line is worth)
                hit = None
                for x in r.ev:
                    if x["e"] == "hud_worth" and x["t"] <= e["t"] + 0.02:
                        hit = (hit if hit is not None and x["value"] < 0 else x["t"] if x["value"] == int(e["value"]) and hit is None else hit if x["value"] == int(e["value"]) else None)
                if hit is not None:
                    B.add("_worth", max(0.0, hit - L[-1]))


def pace(r, B):
    tr = [e for e in r.ev if e["e"] == "score" and e.get("k") == "trick"]
    if not tr:
        return
    secs = min(float(r.meta.get("seconds", 1e9)), float(r.c["t"][-1]))
    B.add("pace.tricks_per_10s", 10 * len(tr) / secs)
    ob = obstacles(r)
    if ob:
        B.add("pace.seconds_between_obstacles", secs / len(ob))
    own = sum(int(x["mult"]) for x in r.meta.get("lines", []))
    if own:
        B.add("_own_obstacles", secs / own)
    B.add("pace.bails_per_minute", 60 * sum(e["e"] == "bail" for e in r.ev) / secs)
    # lines of five tricks and more: from the first trick's own time to the last's
    line, t_open = [], None
    for e in r.ev:
        if e["e"] != "score":
            continue
        if e.get("k") == "trick":
            line.append(e["t"])
        elif e.get("k") in ("bank", "lost"):
            t0 = t_open if t_open is not None else (line[0] if line else 0)
            if len(line) >= 5 and line[-1] - t0 > 200 / 59.94:
                d = line[-1] - t0
                B.add("pace.tricks_per_10s_in_long_combos", 10 * len(line) / d)
                o = [t for t in ob if t0 - 1.0 <= t <= line[-1] + 1e-6]
                B.add("pace.seconds_between_obstacles_in_long_combos", d / max(len(o), 1))
            line, t_open = [], None
        elif e.get("k") == "open":
            A = [a for a in r.ev if a["e"] in ("air", "lock", "manual", "wall") and a["t"] <= e["t"]]
            t_open = A[-1]["t"] if A else e["t"]


def obstacles(r):
    """What needs a piece of the level (pace.py): a grind or slide, a wall, a vert air."""
    return sorted([e["t"] for e in r.ev if e["e"] in ("lock", "wall")] + [a["t1"] for a in airs(r) if a["vert"] and a["secs"] >= 0.2])


NOTES = {
    "ollie.rise_to_wheels_off": "flat to flat within 15 cm, no flip, no grab, under 90 degrees; hips going up by more than 1 mm a picture, back from the picture of wheels off",
    "ollie.wheels_off_to_board_level": "first picture after the nose was over 12 degrees in which it is under 8 and both feet are on",
    "ollie.gravity": "parabola through the feet's heights from wheels off to touchdown (theirs from the first upward motion, 0.04 to 0.06 s earlier)",
    "flip.wheels_off_to_catch": "the picture from which both feet are drawn on the deck (toes within 2.5 cm of where they are on it, the board right way up); theirs by eye",
    "vert.air_coping_to_touchdown": "every air off a near-vertical wall that comes back into a ramp, whatever is done in it (theirs: sixteen airs with a named trick)",
    "vert.apex_over_coping": "every air off a near-vertical wall; the feet's top over the mean of their heights at the two passings of the coping",
    "vert.apex_over_coping_from_air_time": "k T squared with our own k (the row of k)",
    "landing.flat_touchdown_to_lowest": "every landing on flat after 0.2 s of air and more, until he loads the next jump: where that comes before the lowest it is left out",
    "landing.flat_lowest_to_rolling_stance": "nine tenths of the way back to rolling height, with nothing else begun before",
    "grind.contact_to_settled_pose": "distance of eight joints from the pose held 0.55 to 0.80 s later under 2 cm + 15 % (measure_ours.gd); only grinds of 0.8 s and more have one",
    "manual.touchdown_to_settled_balance": "as for grinds",
    "grind.pull_onto_rail": "the drawn board's way across the edge in the picture of the lock and the two after it, its own fall included",
    "bail.loss_to_upright_on_board": "from the fall to rolling on his board again",
    "turning.heading_rate_in_carves": "rolling windows in which he turns by over 60 deg/s and the camera too (90th in a hundred)",
    "push.foot_off_to_foot_on": "one foot off the board (the animator's own measure under 0.9), once on the ground, on again, rolling at 0.5 m/s and more",
    "bail.loss_to_control_clean": "the same moment: where he rolls he answers",
    "camera.camera_jumps_per_minute": "12 degrees or half a metre more than it was moving, from one picture to the next (camera_test.gd); cuts after falls are none",
    "camera.doorways_per_minute": "cuts of the camera that are not after a fall",
    "picture_height.rolling_upright": "rolling windows in which his hips are at 0.95 and more of rolling height",
    "picture_height.rolling": "all rolling windows (ours does not tuck)",
    "speed.cruise": "flat, unbroken rolling of 0.4 s and more from 0.3 s after whatever was before; median 3 m/s and more",
    "speed.slow_windows": "the same, median under 3 m/s",
    "landing.body_turn_in_one_frame_on_slopes": "the three largest of all landings on slopes (theirs: the three worst that were found)",
    "grind.body_turn_in_one_picture_onto_coping_or_rail": "the two largest of all locks (theirs: the two worst that were found)",
    "push.foot_slides_share_of_travel": "middle of ankle and toes of the foot on the ground, net, along the way",
    "hud.coverage_idle": "the boxes the game keeps for the sum and the clock, and the small line of the key, as it says them itself (recordings of round 3: the boxes of then)",
    "hud.landed_score_on_screen": "from the sum's coming to its last being seen on its way to the total",
    "hud.touchdown_to_landed_score": "from the last landing (or end of a grind or manual) of a line to its sum: ours is banked when its time has run out",
    "pace.tricks_per_10s": "what the score names, a run each",
    "pace.seconds_between_obstacles": "pace.py's rule: what needs a piece of the level by its name: a lock, a wall, a vert air of 0.2 s and more; a run each",
    "speed.start_acceleration": "from 13 % to 88 % of our cruise, from standing (theirs: 2.3 to 15.6 of 17.7 m/s)",
}


def measure(recs, roll, kind):
    B = Bag()
    mins = cuts = jumps = 0.0
    for r in recs:
        if r.n < 30:
            continue
        name = r.meta.get("name", "")
        A = ollies_and_flips(r, B, roll)
        vert(r, B, A, roll)
        landings(r, B, A, roll)
        grinds(r, B)
        manuals(r, B)
        falls(r, B)
        pushes(r, B)
        rolling(r, B, roll)
        screen(r, B)
        if kind == "place":
            pace(r, B)
        m = r.n / FPS / 60
        j = camera_jumps(r)
        bails = sum(e["e"] == "respawn" for e in r.ev)
        c = max(0, int((np.diff(r.c["cuts"]) != 0).sum()) - bails)
        mins, cuts, jumps = mins + m, cuts + c, jumps + j
        if m > 0.3:
            B.add("camera.camera_jumps_per_minute", j / m)
            B.add("camera.doorways_per_minute", c / m)
        if name == "start":
            B["_start"] = [start_acc(r, None)]
    rows = {}
    for k in ("landing.body_turn_in_one_frame_on_slopes", "grind.body_turn_in_one_picture_onto_coping_or_rail"):
        src, q = ("_slope_turns", 3) if k.startswith("landing") else ("_grind_turns", 2)
        v = sorted(B.get(src, []), reverse=True)
        rows[k] = dict(stat(v[:q], "deg", NOTES[k] + "; of %d" % len(v)), enough=True) if len(v) >= q else {"n": 0, "note": "only %d" % len(v)}
    for k, v in B.items():
        if not k.startswith("_"):
            rows[k] = stat(v, note=NOTES.get(k, ""))
    x = lambda k: rows.get(k) if rows.get(k, {}).get("n") else None
    if B.get("_bail_mash"):
        for k in ("bail.loss_to_upright_on_board", "bail.loss_to_control_clean"):
            if k in rows:
                rows[k]["note"] += "; the lot: nothing pressed; with POP tapped until he rolls: mean %.2f s (%.2f to %.2f), n=%d" % (np.mean(B["_bail_mash"]), min(B["_bail_mash"]), max(B["_bail_mash"]), len(B["_bail_mash"]))
    if B.get("_worth") and rows.get("hud.touchdown_to_landed_score", {}).get("n"):
        rows["hud.touchdown_to_landed_score"]["note"] += "; the line's figure says the sum that is paid in the end %.2f s after the touchdown already (n=%d): what it is worth, not yet that it is his" % (np.mean(B["_worth"]), len(B["_worth"]))
    if B.get("_own_obstacles"):
        rows["pace.seconds_between_obstacles"]["note"] += "; by our score's own count (banks, stairs and gaps too, which theirs does not count): %.2f s" % np.mean(B["_own_obstacles"])
    if B.get("_vert_secs_trick"):
        rows["vert.air_coping_to_touchdown"]["note"] += "; only those with a flip, a grab or a half turn and more: mean %.2f, n=%d" % (np.mean(B["_vert_secs_trick"]), len(B["_vert_secs_trick"]))
    if B.get("_vert_h_trick"):
        rows["vert.apex_over_coping"]["note"] += "; only those with a flip, a grab or a half turn and more: mean %.2f m, n=%d" % (np.mean(B["_vert_h_trick"]), len(B["_vert_h_trick"]))
    if x("vert.height_coefficient"):
        k = rows["vert.height_coefficient"]["mean"]
        rows["vert.apex_over_coping_from_air_time"] = stat([k * t * t for t in B["_vert_T"]], "m", NOTES["vert.apex_over_coping_from_air_time"])
    if x("ollie.apex_height"):
        rows["ollie.apex_skater_heights"] = stat([v / HEIGHT for v in B["ollie.apex_height"]])
    if B.get("_start") and x("speed.cruise"):
        for r in recs:
            if r.meta.get("name") == "start":
                rows["speed.start_acceleration"] = stat([start_acc(r, rows["speed.cruise"]["mean"])], "m/s^2", NOTES["speed.start_acceleration"])
    if B.get("camera.vert_lowest_pitch") and not B.get("camera.vert_frames_to_45_down"):
        rows["camera.vert_frames_to_45_down"] = {"n": 0, "note": "our camera never looks 45 degrees down in a vert air (%d airs; the row of the steepest look)" % len(B["camera.vert_lowest_pitch"])}
    derived(rows, B)
    return rows, {"minutes": round(mins, 2), "camera cuts": int(cuts), "camera jumps": int(jumps)}


def start_acc(r, cruise):
    if cruise is None:
        return 0.0
    sp = np.linalg.norm(r.c["vel"], axis=1)
    a, b = np.nonzero(sp > 0.13 * cruise)[0], np.nonzero(sp > 0.88 * cruise)[0]
    if len(a) == 0 or len(b) == 0:
        return None
    return (sp[b[0]] - sp[a[0]]) / ((b[0] - a[0]) / FPS)


def derived(rows, B):
    m = lambda k: rows[k]["mean"] if rows.get(k, {}).get("n") else None
    one = lambda k, v, u="": rows.__setitem__(k, dict(stat([v], u, "from the rows above, as stats.py"), enough=True))
    g, h, v = m("ollie.gravity"), m("ollie.apex_height"), m("speed.cruise")
    if g and h:
        one("derived.fall_speed_at_flat_touchdown", np.sqrt(2 * g * h), "m/s")
        one("derived.fall_per_frame_at_flat_touchdown", np.sqrt(2 * g * h) / 59.94, "m per frame")
        one("derived.ollie_gravity_in_g", g / 9.81, "g")
    if v:
        one("derived.cruise_speed_kmh", v * 3.6, "km/h")
        for nm, key in (("camera_rate", "turning.camera_yaw_rate_in_carves"), ("heading_rate", "turning.heading_rate_in_carves")):
            if m(key):
                w = np.radians(m(key))
                one("derived.balanced_lean_earth_gravity_" + nm, np.degrees(np.arctan(v * w / 9.81)), "deg")
                if m("vert.gravity"):      # ours has one gravity for a body: what a vert air is flown under
                    one("derived.balanced_lean_game_gravity_" + nm, np.degrees(np.arctan(v * w / 9.81)), "deg")
                one("derived.turn_radius_" + nm, v / w, "m")
        if m("turning.heading_rate_in_carves") and m("turning.body_lean_change") is not None:
            need = np.degrees(np.arctan(v * np.radians(m("turning.heading_rate_in_carves")) / 9.81))
            one("carve.lean_short", need - m("turning.body_lean_change"), "deg")
    tau = m("camera.yaw_time_constant_cruise")
    if tau:
        one("derived.camera_catchup_63_frames", tau * 59.94, "frames")
        one("derived.camera_catchup_90_frames", tau * np.log(10) * 59.94, "frames")
    a, b = m("landing.flat_hip_height_just_before_touchdown"), m("landing.flat_lowest_hip_height")
    if a is not None and b is not None:
        one("derived.landing_compression_share_of_hip_height", a - b)
    if g and m("vert.gravity"):
        one("derived.vert_gravity_share_of_ollie_gravity", m("vert.gravity") / g)
    up0, base = m("camera.ollie_cam_up_at_touchdown"), m("camera.height_above_ground_cruise")
    taus = []
    for n in (10, 20, 30):
        y = m("camera.ollie_height_%d_frames_after_touchdown" % n)
        if None not in (up0, base, y) and up0 > base and y > base and (y - base) / (up0 - base) < 1:
            taus.append(-n / np.log((y - base) / (up0 - base)) / 59.94)
    if taus:
        rows["derived.camera_height_settle_time_constant"] = dict(stat(taus, "s", "from the rows above, as stats.py"), enough=True)
    elif None not in (up0, base):
        rows["derived.camera_height_settle_time_constant"] = {"n": 0, "note": "our camera is no higher at a touchdown than when rolling: there is nothing to settle"}


def film(path, r):
    """sound.py's arithmetic on a film of ours: events from the recording of the run it shows."""
    import sound as SD
    x = SD.decode(path)
    sa, sv = SD.audio_start(path)
    t, L = SD.stft_bands(x)
    t = t + sa - sv
    last = t[-1] - 1.5
    ev = {"pop": [e["t"] for e in r.ev if e["e"] == "pop_start"], "landing": [e["t"] for e in r.ev if e["e"] == "land"], "grind contact": [e["t"] for e in r.ev if e["e"] == "lock"]}
    out = {}
    for k, ts in ev.items():
        for b in ("mid 250-2k", "2-8k", "8-16k"):
            v = [SD.peak_over_bed(t, L[b], t0, 0.035, 0.09) for t0 in ts if 1.0 < t0 < last]
            out["sound.%s_over_bed_%s" % (k.replace(" ", "_"), b.replace(" ", "_"))] = stat(v, "dB", "one whole run's film, music and effects as shipped")
    roll = {b: [] for b in SD.BANDS}
    for a in airs(r):
        if a["vert"] and a["end"] == "land" and a["secs"] > 0.45 and a["t1"] < last:
            t0, t1 = a["t0"], a["t1"]
            air = (t > t0 + 0.15) & (t < t1 - 0.10)
            gnd = ((t > t0 - 0.6) & (t < t0 - 0.05)) | ((t > t1 + 0.15) & (t < t1 + 0.7))
            for b in SD.BANDS:
                roll[b].append(float(np.median(L[b][gnd]) - np.median(L[b][air])))
    for b, v in roll.items():
        out["sound.rolling_minus_airborne_" + b.replace(" ", "_")] = stat(v, "dB", "the vert airs of that film")
    d = SD.loudness(path)
    out["sound.loudness"] = stat([d["I"]], "LUFS", "range %.1f LU, peak %.1f dBFS; the film is 0.45 dB quieter than the game" % (d["LRA"], d["peak"]))
    rng = np.random.default_rng(1)
    ctl = {b: [] for b in ("mid 250-2k", "2-8k", "8-16k")}
    for _ in range(180):
        t0 = float(rng.uniform(2, last - 1))
        for b in ctl:
            ctl[b].append(SD.peak_over_bed(t, L[b], t0, 0.035, 0.09))
    c = {b: float(np.nanmean(v)) for b, v in ctl.items()}
    for k, v in out.items():
        for b in c:
            if k.endswith("over_bed_" + b.replace(" ", "_")) and v.get("n"):
                v["note"] += "; random moments of the same film give %.1f dB" % c[b]
    return out


def main():
    kind, out = sys.argv[1], sys.argv[2]
    if kind == "film":
        r = cut(load(sys.argv[4]))
        rows, info = film(sys.argv[3], r), {"film": os.path.basename(sys.argv[3]), "run": r.meta.get("tape")}
    else:
        recs = []
        for p in sys.argv[3:]:
            if p.startswith("roll="):
                continue
            recs += name_plays(split(cut(load(p))))
        roll = next((float(p[5:]) for p in sys.argv[3:] if p.startswith("roll=")), None) or rolling_height(recs)
        if roll is None:
            sys.exit("no rolling height: give roll=METRES (from the lot's OUT.json, meta)")
        rows, info = measure(recs, roll, kind)
        info["rolling hip height"] = round(roll, 4)
        if kind == "falls":
            rows = {k: v for k, v in rows.items() if k.startswith(("bail.", "hud.", "manual.meter", "grind.contact_to_name"))}
        info["recordings"] = sum(not p.startswith("roll=") for p in sys.argv[3:])
        if kind in ("place", "falls"):
            info["the same run as its file says"] = "%d of %d" % (sum(bool(r.meta.get("same")) for r in recs), len(recs))
    json.dump({"rows": rows, "meta": info}, open(out, "w"), indent=1)
    print(json.dumps(info))
    for k in sorted(rows):
        v = rows[k]
        print("%-60s %s" % (k, "n=0 %s" % v.get("note", "") if not v.get("n") else "%.3f (%.3f to %.3f) n=%d" % (v["mean"], v["min"], v["max"], v["n"])))


if __name__ == "__main__":
    main()
