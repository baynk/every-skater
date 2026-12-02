"""The parts of a push in seconds and metres: tracked skaters (research/track) and our rider, measured by one and the same rule.

    .venv/bin/python -I tools/anim/push_parts.py                      the people
    .venv/bin/python -I tools/anim/push_parts.py --ours DUMP.json     ours (written by game/tests/push_audit.gd -- --json) beside them
    ... [--json OUT.json] [--each]
    ... --gd          the table for game/tests/cases/t44_push.gd: [least, most, mean, standard deviation, pushes]

A push is told in parts:
  off board -> ground   the foot leaves the board, swings down
  on the ground         from the touch to the toes leaving it; how far it goes back against the board meanwhile
  follow-through        on behind him after the toes have left: how far behind the board's middle and behind the tail's end, how high
  swing back            from the furthest point behind to the foot on the board again
  turning               the toes look where he goes while he pushes and lie across the board when he rides: when the foot has turned
                        half of that way, and where it is then
Board space: x along travel, y up from the top of the deck, z to the toe side. People and rider are 1.78 m tall.
Tracked feet are good to 2 to 4 cm in the picture and 5 to 10 cm in depth; events marked by eye are used for the touch and the toe-off.
"""
import argparse
import json
import math
import os

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
if not os.path.isdir(os.path.join(ROOT, "research")):
    ROOT = os.path.abspath(os.path.join(ROOT, "..", ".."))
TRACK = os.path.join(ROOT, "research", "track")

# segment: [(foot leaves the board, touches the ground, toes leave the ground, foot on the board again)], seconds; None: not to be seen
PEOPLE = {
    "kenya_push": [(None, 0.55, 0.717, None)],
    "dp_push": [(0.24, 0.34, 0.56, "again"), ("again", 1.0, 1.28, 1.64)],
    "iso_push": [(None, 0.0, 0.36, 0.80)],
    "pa2_push": [(0.30, 0.388, 0.612, None)],
    "par_push2": [(None, 0.12, 0.36, "again"), ("again", 0.92, 1.16, None)],
    "ele_rail_push": [(None, 0.117, 0.317, 0.734)],
    "h8_push3": [(None, 0.334, 0.567, 0.968)],
    "rus_360shove": [(1.17, 1.44, 1.63, 2.20)],
    "rus_5050": [(1.56, 1.77, 1.96, None)],
}
WHO = {"kenya_push": "Nairobi", "dp_push": "daphat", "iso_push": "Villunen", "pa2_push": "Paris 2", "par_push2": "Paris 1", "ele_rail_push": "Element (study)",
       "h8_push3": "Hi8 (study)", "rus_360shove": "Russell", "rus_5050": "Russell"}
# where the depth of the foot is a guess (side views): its turn about the upright axis is not used
NO_YAW = {"dp_push", "iso_push", "rus_360shove", "kenya_push"}
# where the arms are not in the picture, too small, or a guess (research/track/INDEX.md): not used for them
NO_ARMS = {"par_push2": "rl", "h8_push3": "rl", "pa2_push": "l"}
GROUND = 0.045        # toe or heel not higher than this over the ground counts as on it
FLAT = 0.10           # a foot whose heel and toe are less apart than this, seen from above, hangs: it has no direction


def lerp_at(T, V, t):
    t = min(max(t, T[0]), T[-1])
    i = int(np.searchsorted(T, t))
    if i == 0:
        return V[0]
    k = (t - T[i - 1]) / max(T[i] - T[i - 1], 1e-9)
    return V[i - 1] * (1 - k) + V[i] * k


class Track:
    def __init__(self, d):
        self.name, self.fps = d["name"], d["fps"]
        F = d["frames"]
        self.T = np.array([f["t"] for f in F], float)
        J = lambda k: np.array([f["joints"][k] for f in F], float)
        self.ank, self.heel, self.toe = J("ankle_r"), J("heel_r"), J("toe_r")
        self.st = J("ankle_l")
        self.pel = (J("hip_l") + J("hip_r")) / 2 if "hip_l" in F[0]["joints"] else None
        self.len, self.deck = d["board"]["length"], d["board"]["deck_height_rolling"]
        a = lambda k: np.array([f["angles"].get(k) if f["angles"].get(k) is not None else np.nan for f in F], float)
        self.knee_s, self.knee_p = a("knee_l"), a("knee_r")
        self.trunk, self.along, self.hip = a("trunk_lean"), a("trunk_along"), a("hip_height")
        self.on = np.array([bool(f["foot_contact"]["back"]) for f in F])
        self.arm = {s: [J(k + "_" + s) for k in ("shoulder", "elbow", "wrist")] for s in "rl"} if "shoulder_r" in F[0]["joints"] else {}
        yl = np.degrees(np.arctan2(J("toe_l")[:, 2] - J("heel_l")[:, 2], J("toe_l")[:, 0] - J("heel_l")[:, 0]))
        self.st_yaw = yl
        v = self.toe - self.heel
        self.yaw = np.degrees(np.arctan2(v[:, 2], v[:, 0]))
        self.yaw_ok = np.hypot(v[:, 0], v[:, 2]) > FLAT
        self.pitch = np.degrees(np.arctan2(v[:, 1], np.hypot(v[:, 0], v[:, 2])))      # - = toes down
        self.low = np.minimum(self.heel[:, 1], self.toe[:, 1]) + self.deck            # the lower end of the shoe over the ground

    def at(self, V, t):
        return lerp_at(self.T, V, t)


def parts(tr, off, plant, toe_off, on, yaw=True):
    T = tr.T
    r = {"who": WHO.get(tr.name, tr.name), "seg": tr.name}
    ball = tr.toe
    r["off_s"] = plant - off if isinstance(off, float) else None
    r["ground_s"] = toe_off - plant
    r["ground_m"] = float(tr.at(ball, plant)[0] - tr.at(ball, toe_off)[0])
    r["speed"] = r["ground_m"] / r["ground_s"]
    st = tr.at(tr.st, plant)
    r["plant_x"], r["plant_z"] = float(tr.at(tr.ank, plant)[0]), float(tr.at(tr.ank, plant)[2])
    r["plant_to_stand"] = r["plant_x"] - float(st[0])
    r["off_x"] = float(tr.at(tr.ank, toe_off)[0])
    r["off_to_stand"] = r["off_x"] - float(tr.at(tr.st, toe_off)[0])
    end = on if isinstance(on, float) else None
    last = end if end is not None else T[-1]
    if on == "again":
        last = AGAIN[tr.name]
    sel = (T >= toe_off - 1e-6) & (T <= last + 1e-6)
    ix = np.where(sel)[0]
    b = ix[int(np.argmin(tr.ank[ix, 0]))]
    hi = ix[int(np.argmax(tr.heel[ix, 1]))]
    r["back_x"], r["back_s"] = float(tr.ank[b, 0]), float(T[b] - toe_off)
    r["back_tail"] = -r["back_x"] - tr.len / 2
    r["high_heel"], r["high_low"], r["high_s"] = float(tr.heel[hi, 1] + tr.deck), float(max(tr.low[ix])), float(T[hi] - toe_off)
    r["high_x"] = float(tr.ank[hi, 0])
    # behind the tail's end: how long after the toe-off is the ankle still behind it
    out = [i for i in ix if tr.ank[i, 0] < -tr.len / 2]
    r["behind_s"] = float(T[out[-1]] - toe_off) if out else 0.0
    r["air_s"] = end - toe_off if end is not None else None
    r["swing_s"] = end - T[b] if end is not None else None
    r["cycle_s"] = AGAIN_PLANT[tr.name] - plant if on == "again" else None
    if on == "again":
        r["air_s"] = None
        r["again_s"] = AGAIN_PLANT[tr.name] - toe_off
    if end is not None:
        r["land_x"], r["land_z"] = float(tr.at(tr.ank, end)[0]), float(tr.at(tr.ank, end)[2])
        r["land_to_stand"] = r["land_x"] - float(tr.at(tr.st, end)[0])
        # how steeply it comes down: its speed along the board and downward over the last tenth of a second
        p0, p1 = tr.at(tr.ank, end - 0.10), tr.at(tr.ank, end)
        r["land_fwd"], r["land_down"] = float((p1[0] - p0[0]) / 0.10), float((p0[1] - p1[1]) / 0.10)
    if yaw and r["seg"] not in NO_YAW:
        y = np.where(tr.yaw_ok, tr.yaw, np.nan)
        r["yaw_plant"], r["yaw_off"] = float(tr.at(tr.yaw, plant + 0.3 * r["ground_s"])), float(tr.at(tr.yaw, toe_off - 0.02))
        if end is not None:
            fin = float(np.nanmedian([tr.yaw[i] for i in range(len(T)) if end - 1e-6 <= T[i] <= end + 0.10]))
            r["yaw_land"] = fin
            start = float(tr.at(tr.yaw, plant + 0.6 * r["ground_s"]))
            half = (start + fin) / 2
            # the last moment at which it is still on the near side of half
            cand = [i for i in ix if tr.yaw_ok[i] and (tr.yaw[i] < half) == (start < half)]
            if cand:
                h = cand[-1]
                r["turn_before_s"] = float(end - T[h])
                r["turn_after_s"] = float(T[h] - toe_off)
                r["turn_share"] = (T[h] - toe_off) / max(end - toe_off, 1e-6)
                r["turn_x"], r["turn_up"] = float(tr.ank[h, 0]), float(tr.ank[h, 1])
    g = np.where((T >= plant - 1e-6) & (T <= toe_off + 1e-6))[0]
    r["pitch_back"] = float(np.min(tr.pitch[ix])) if len(ix) else None
    r["knee_s_plant"], r["knee_s_min"], r["knee_s_off"] = float(tr.at(tr.knee_s, plant)), float(np.nanmin(tr.knee_s[np.where((T >= plant - 0.05) & (T <= toe_off + 0.12))[0]])), float(tr.at(tr.knee_s, toe_off))
    r["knee_p_plant"], r["knee_p_off"] = float(tr.at(tr.knee_p, plant)), float(np.nanmax(tr.knee_p[np.where((T >= plant) & (T <= toe_off + 0.06))[0]]))
    r["knee_p_min"] = float(np.nanmin(tr.knee_p[ix]))
    r["trunk_plant"], r["trunk_off"] = float(tr.at(tr.trunk, plant)), float(tr.at(tr.trunk, toe_off))
    r["hip_plant"], r["hip_off"], r["hip_min"] = float(tr.at(tr.hip, plant)), float(tr.at(tr.hip, toe_off)), float(np.nanmin(tr.hip[np.where((T >= plant) & (T <= toe_off + 0.12))[0]]))
    if tr.pel is not None:
        r["pel_plant"], r["pel_off"] = (float(tr.at(tr.pel, t)[0] - tr.at(tr.st, t)[0]) for t in (plant, toe_off))
    r["st_yaw_push"] = float(np.median(tr.st_yaw[g]))
    arms(tr, r, plant, toe_off)
    if end is not None:
        r["knee_s_land"], r["hip_land"], r["trunk_land"] = float(tr.at(tr.knee_s, end)), float(tr.at(tr.hip, end)), float(tr.at(tr.trunk, end))
        r["st_yaw_land"] = float(tr.at(tr.st_yaw, end))
    return r


AGAIN = {"dp_push": 1.0, "par_push2": 0.92}


def arms(tr, r, plant, toe_off):
    """Both arms at the toe-off (r: the pushing side, l: the other): the wrist ahead of and under its shoulder (m), the elbow; and the
    furthest ahead of its shoulder that either wrist is from the touch until a quarter of a second after the toe-off."""
    most = []
    for s in "rl":
        if s in NO_ARMS.get(tr.name, "") or s not in tr.arm:
            continue
        sh, el, wr = tr.arm[s]
        a, b, c = tr.at(sh, toe_off), tr.at(el, toe_off), tr.at(wr, toe_off)
        n = "p" if s == "r" else "o"
        r["reach_" + n], r["drop_" + n] = float(c[0] - a[0]), float(a[1] - c[1])
        u, v = (a - b) / np.linalg.norm(a - b), (c - b) / np.linalg.norm(c - b)
        r["elbow_" + n] = float(np.degrees(np.arccos(np.clip(np.dot(u, v), -1, 1))))
        ix = np.where((tr.T >= plant - 1e-6) & (tr.T <= toe_off + 0.25 + 1e-6))[0]
        most.append(float(np.max((wr - sh)[ix, 0])))
    if most:
        r["reach_most"] = max(most)


AGAIN_PLANT = {"dp_push": 1.0, "par_push2": 0.92}

ROWS = [
    ("off_s", "off the board to the ground (s)", 2), ("ground_s", "on the ground (s)", 2), ("ground_m", "... goes back against the board (m)", 2), ("speed", "... so the board's speed (m/s)", 1),
    ("plant_x", "touches the ground, ahead of the board's middle (m)", 2), ("plant_to_stand", "... ahead of the standing foot's ankle (m)", 2), ("plant_z", "... to the side (m)", 2),
    ("off_x", "toes leave the ground, ankle from the middle (m)", 2), ("off_to_stand", "... from the standing ankle (m)", 2),
    ("back_x", "furthest behind the middle, ankle (m)", 2), ("back_tail", "... behind the tail's end (m)", 2), ("back_s", "... so long after the toe-off (s)", 2), ("behind_s", "behind the tail's end for (s after toe-off)", 2),
    ("high_heel", "highest, the heel over the ground (m)", 2), ("high_low", "... the lower end of the shoe (m)", 2), ("high_s", "... so long after the toe-off (s)", 2), ("high_x", "... at (m from the middle)", 2), ("pitch_back", "toes hang down behind, at most (deg)", 0),
    ("air_s", "toes off the ground to foot on the board (s)", 2), ("swing_s", "furthest behind to foot on the board (s)", 2), ("again_s", "toe-off to the next touch, without the board (s)", 2), ("cycle_s", "touch to next touch, without the board (s)", 2),
    ("yaw_plant", "foot's direction on the ground (0 travel, 90 across)", 0), ("yaw_off", "... at the toe-off", 0), ("yaw_land", "... on the board", 0),
    ("turn_before_s", "half turned so long before it is on the board (s)", 2), ("turn_after_s", "... so long after the toe-off (s)", 2), ("turn_share", "... share of the way through the air", 2), ("turn_x", "... where (m from the middle)", 2), ("turn_up", "... ankle over the deck (m)", 2),
    ("land_x", "lands at (m from the middle)", 2), ("land_to_stand", "... from the standing ankle (m)", 2), ("land_fwd", "... coming forward at (m/s)", 1), ("land_down", "... coming down at (m/s)", 1),
    ("knee_s_plant", "standing knee at the touch", 0), ("knee_s_min", "... least", 0), ("knee_s_off", "... at the toe-off", 0), ("knee_s_land", "... when the foot is back", 0),
    ("knee_p_plant", "pushing knee at the touch", 0), ("knee_p_off", "... most at the toe-off", 0), ("knee_p_min", "... least in the swing back", 0),
    ("trunk_plant", "trunk off upright at the touch", 0), ("trunk_off", "... at the toe-off", 0), ("trunk_land", "... when the foot is back", 0),
    ("hip_plant", "hips (of standing) at the touch", 2), ("hip_min", "... least", 2), ("hip_off", "... at the toe-off", 2), ("hip_land", "... when the foot is back", 2),
    ("pel_plant", "hips ahead of the standing ankle at the touch (m)", 2), ("pel_off", "... at the toe-off (m)", 2),
    ("st_yaw_push", "standing foot's direction in the push", 0), ("st_yaw_land", "... when the other is back", 0),
    ("reach_p", "pushing side's hand ahead of its shoulder at the toe-off (m)", 2), ("drop_p", "... under its shoulder (m)", 2), ("elbow_p", "... elbow", 0),
    ("reach_o", "the other hand ahead of its shoulder at the toe-off (m)", 2), ("drop_o", "... under its shoulder (m)", 2), ("elbow_o", "... elbow", 0),
    ("reach_most", "furthest ahead of its shoulder that a hand is (m)", 2),
]


def people():
    out = []
    for name, L in PEOPLE.items():
        tr = Track(json.load(open(os.path.join(TRACK, name + ".json"))))
        for p in L:
            out.append(parts(tr, *p))
    return out


def stat(L, k):
    v = [r[k] for r in L if r.get(k) is not None and not (isinstance(r[k], float) and math.isnan(r[k]))]
    if not v:
        return None
    return {"n": len(v), "mean": float(np.mean(v)), "median": float(np.median(v)), "min": float(min(v)), "max": float(max(v)), "sd": float(np.std(v, ddof=1)) if len(v) > 1 else 0.0}


# what depends on how fast he goes: a straight line through the pushes, and how far they lie from it (standard deviation)
BY_SPEED = ["ground_m", "off_x", "back_x"]


def line(P, k):
    v, y = np.array([r["speed"] for r in P]), np.array([r[k] for r in P])
    A = np.vstack([np.ones_like(v), v]).T
    c = np.linalg.lstsq(A, y, rcond=None)[0]
    return float(c[0]), float(c[1]), float((y - A @ c).std(ddof=2))


def gd(P):
    print("const PEOPLE := {")
    for k, label, dg in ROWS:
        s = stat(P, k)
        if s is None or k == "speed":
            continue
        d = max(dg, 2) if dg else 0
        print('\t"%s": [%.*f, %.*f, %.*f, %.*f, %d],%s# %s' % (k, d, s["min"], d, s["max"], d, s["mean"], d, s["sd"], s["n"], " " * 4, label.lstrip(". ")))
    print("}")
    print("# by the board's speed v (m/s): a + b v, and how far people lie from that line (one standard deviation)")
    print("const LINE := {")
    for k in BY_SPEED:
        a, b, sd = line(P, k)
        print('\t"%s": [%.3f, %.3f, %.3f],' % (k, a, b, sd))
    print("}")


def find_pushes(tr):
    """Our own drawn frames: the events come from the positions (they are exact)."""
    T, n, out, i = tr.T, len(tr.T), [], 1
    while i < n:
        if tr.on[i - 1] and not tr.on[i]:
            off = T[i]
            k = i
            while k < n and not tr.on[k] and tr.low[k] > GROUND:
                k += 1
            if k >= n or tr.on[k]:
                i = max(k, i + 1)
                continue
            plant = T[k]
            g = k
            while g + 1 < n and not tr.on[g + 1] and tr.low[g + 1] <= GROUND:
                g += 1
            toe_off = T[min(g + 1, n - 1)]
            e = g + 1
            while e < n and not tr.on[e]:
                e += 1
            if e >= n:
                break
            out.append((float(off), float(plant), float(toe_off), float(T[e])))
            i = e
        i += 1
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ours", nargs="*", default=[])
    ap.add_argument("--json")
    ap.add_argument("--each", action="store_true")
    ap.add_argument("--gd", action="store_true")
    a = ap.parse_args()
    P = people()
    if a.gd:
        gd(P)
        return
    if a.each:
        for r in P:
            print(r["seg"], "(" + r["who"] + ")")
            for k, label, dg in ROWS:
                if r.get(k) is not None:
                    print("   %-56s %7.*f" % (label, dg, r[k]))
    cols = []
    for path in a.ours:
        D = json.load(open(path))
        for run in D["runs"]:
            tr = Track(run)
            L = [parts(tr, *p) for p in find_pushes(tr)]
            if run.get("which") is not None:
                L = [L[i] for i in run["which"] if i < len(L)]
            cols.append((run["name"], L))
    print("people: %d pushes of %d skaters" % (len(P), len({r["who"] for r in P})))
    head = "%-56s %4s %7s %7s %7s" % ("", "n", "mean", "least", "most") + "".join("  %12s" % c[0][:12] for c in cols)
    print(head)
    res = {"people": {}, "pushes": P, "ours": {}}
    for k, label, dg in ROWS:
        s = stat(P, k)
        res["people"][k] = s
        line = "%-56s " % label
        line += "%4d %7.*f %7.*f %7.*f" % (s["n"], dg, s["mean"], dg, s["min"], dg, s["max"]) if s else "%4s %7s %7s %7s" % ("-", "", "", "")
        for nm, L in cols:
            q = stat(L, k)
            res["ours"].setdefault(nm, {})[k] = q
            line += "  %12s" % ("%.*f" % (dg, q["mean"]) if q else "-")
        print(line)
    if cols:
        print("%-56s %4s %7s %7s %7s" % ("pushes measured", "", "", "", "") + "".join("  %12d" % len(L) for _, L in cols))
    if a.json:
        json.dump(res, open(a.json, "w"), indent=1)


main()
