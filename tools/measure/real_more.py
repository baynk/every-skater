"""More real numbers for the rows without one: research/real_more/PROTOCOL.md says what is read and how (written before the films were looked at).

  real_more.py                 prints every row
  real_more.py speeds IN.json  makes research/real_more/speeds.csv of what real_speed.py read (work/..., not in git)

Sources: research/real_more/readings.csv (read by eye from labelled sheets: film, pictures, how, error), pictures.csv (rows of his head and feet and of
the horizon, by eye, of filmers who go along), speeds.csv (real_speed.py), airs.json (real_air.py) and the tracks of research/track. What was
looked at and left out is in left_out.csv. compare_all.py puts it together with real_all.py's (`together`).
"""
import csv
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ours_all as O  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MORE = os.path.join(ROOT, "research", "real_more")
TRACK = os.path.join(ROOT, "research", "track")
NAME = {"lsh": "shoulder_l", "rsh": "shoulder_r", "lel": "elbow_l", "rel": "elbow_r", "lhi": "hip_l", "rhi": "hip_r", "lkn": "knee_l", "rkn": "knee_r", "lan": "ankle_l", "ran": "ankle_r"}
NEED = list(NAME)
ROWS_ASKED = {"speed.cruise", "speed.on_rail", "speed.rolling_next_to_rail", "speed.in_manual", "vert.apex_over_coping", "vert.apex_over_coping_from_air_time", "vert.air_coping_to_touchdown", "vert.air_coping_to_coping",
              "vert.coping_to_wheels_down", "bail.loss_to_upright_on_board", "bail.loss_to_control_clean", "grind.contact_to_settled_pose", "manual.touchdown_to_settled_balance", "manual.meter_to_settled_balance",
              "pace.seconds_between_obstacles", "pace.seconds_between_obstacles_in_long_combos", "pace.tricks_per_10s", "pace.tricks_per_10s_in_long_combos", "picture_height.rolling", "picture_height.rolling_upright",
              "picture_height.street_air_middle", "picture_height.vert_air_middle", "picture_height.grind_settled", "picture_height.manual_settled", "camera.distance_behind_cruise", "camera.distance_3d_cruise",
              "camera.height_above_ground_cruise", "camera.horizon_row", "camera.head_row", "camera.feet_row", "camera.lateral_offset", "camera.pitch_cruise", "camera.yaw_time_constant_cruise", "camera.max_lag_angle",
              "derived.cruise_speed_kmh"}


def table(name):
    p = os.path.join(MORE, name)
    return list(csv.DictReader(open(p))) if os.path.exists(p) else []


def readings():
    return table("readings.csv")


# --- on the tracks ---------------------------------------------------------------------------------------------------------------

def at_sixty(t, J):
    """The pictures of a track made sixty a second, by straight lines between its pictures."""
    u = np.arange(t[0], t[-1] + 1e-9, 1 / 60.0)
    return u, {k: np.stack([np.interp(u, t, v[:, i]) for i in range(3)], 1) for k, v in J.items()}


def settle(t, J, t0, t1):
    """ours_all.settled on a track, from t0, held until t1."""
    u, K = at_sixty(np.asarray(t, float), J)
    n = len(u)
    c = dict(K)
    c["t"] = u
    c["st"] = np.where((u >= t0 - 1e-6) & (u <= t1 + 1e-6), O.GRIND, O.RIDE).astype(float)
    c["up"] = np.tile([0.0, 1.0, 0.0], (n, 1))
    c["fwd"] = np.tile([1.0, 0.0, 0.0], (n, 1))                 # the tracks' X is the way he travels
    r = O.Rec(c, [], {})
    return O.settled(r, int(np.searchsorted(u, t0 - 1e-6)), O.GRIND)


def track(name):
    d = json.load(open(os.path.join(TRACK, name + ".json")))
    t = np.array([f["t"] for f in d["frames"]])
    J = {k: np.array([f["joints"][v] for f in d["frames"]], float) for k, v in NAME.items()}
    return d, t, J, {k: e["t"] for k, e in d["events"].items()}


# --- speeds ------------------------------------------------------------------------------------------------------------------------

SLIDES = {"boardslide", "tailslide", "noseslide", "lipslide"}
NOT_FLAT = {"wall", "bowl_wall", "wall_ride", "wallride", "carve_wall", "carve", "pump", "roll_in", "drop_in", "axle_stall", "lip_dropin", "air", "air_grab", "powerslide", "slide", "carve_heelside", "carve_toeside", "bail", "get_up", "stumble"}


def speeds_of(r):
    """The readings of one tracked piece (real_speed.py): [{row, value, err, from, to, ...}]."""
    if r["camera"] not in ("static", "pan") or "photographs" in r["view"] or "follow" in r["view"]:
        return []
    num = lambda k: np.array([np.nan if x is None else x for x in r[k]], float)
    tips = np.array(r["tips_seen"], bool)
    t, ru, part, fi, seen = num("t"), num("ruler"), num("part"), num("speed"), num("seen")
    # (his way within 30 degrees of the picture's plane, the board seen at its length, and the two readings no more than a third apart)
    ok_r = (part >= 0.87) & (seen >= 0.87) & np.isfinite(ru) & (np.array(r["corners"]) >= 12) & (np.abs(fi - ru) <= ru / 3 + 0.15)
    ok_f = (seen >= 0.87) & np.isfinite(fi) & (np.array(r["corners"]) >= 12)
    e = r["events"]
    end = e.get("off", e.get("exit_pop"))
    grind = (t >= e["lock_in"]) & (t <= end) if "lock_in" in e and end is not None else np.zeros(len(t), bool)
    man = (t >= e["manual_start"]) & (t <= e["manual_end"]) if "manual_start" in e and "manual_end" in e else np.zeros(len(t), bool)
    push = np.zeros(len(t), bool)
    for a, b in (("push_plant", "push_foot_on"), ("push_plant2", "push_foot_on2"), ("push_plant", "push_recover"), ("foot_down", "foot_back"), ("push_plant", "push_toe_off"), ("push_plant2", "push_toe_off2")):
        if a in e and b in e:
            push |= (t >= e[a] - 0.05) & (t <= e[b] + 0.05)
    out = []

    def add(row, m, v, how, err):
        i = np.nonzero(m)[0]
        if how == H and tips[m].mean() < 0.5:              # the ruler is the board's two ends: they have to be seen in half of the pictures
            return
        out.append(dict(row=row, value=float(np.median(v[m])), err=err, piece=r["name"], film=r["film"].replace("refs/clips/", ""), **{"from": int(r["ns"][i[0]]), "to": int(r["ns"][i[-1]])}, how=how, table="speeds.csv"))

    H = "the board's own length (0.80 m) as the ruler, against the ground by it (real_speed.py)"
    F = "metres of the track's fit, against the ground by it (real_speed.py)"
    if grind.sum() >= 5:
        across = bool(SLIDES & set(r["moves"]))
        m, v, how = (grind & ok_f & (fi > 0), fi, F) if across else (grind & ok_r, ru, H)
        if m.sum() >= 4 and t[m][-1] - t[m][0] >= 0.15:
            add("speed.on_rail", m, v, how, 0.15 * float(np.median(v[m])))
    if man.sum() >= 5:
        m = man & ok_r
        if m.sum() >= 4 and t[m][-1] - t[m][0] >= 0.3:
            add("speed.in_manual", m, ru, H, 0.10 * float(np.median(ru[m])))
    if not (NOT_FLAT & set(r["moves"])):
        both = np.array([a and b for a, b in r["contact"]])
        pit = num("pitch")
        roll = np.array(r["rolling"]) & both & ok_r & (num("level") >= 0.97) & ~(np.abs(pit) >= 6.0) & ~grind & ~man & ~push
        import real_speed as S
        st = [(a, b) for a, b in S.stretches(roll, t, 0.25)]
        for a, b in st:
            m = np.zeros(len(t), bool)
            m[a:b + 1] = True
            add("speed.cruise", m, ru, H, 0.10 * float(np.median(ru[m])))
            if "lock_in" in e and e["lock_in"] - 1.0 <= t[b] <= e["lock_in"]:
                add("speed.rolling_next_to_rail", m, ru, H, 0.10 * float(np.median(ru[m])))
    return out


def of_burst(p, tr):
    """Readings of one burst of photographs (ten a second by the times in them: research/track/burst_clock.json): how far his middle came across the picture
    from each to the next, the camera's turning taken from the background, the board 0.80 m. Only where he is seen from the side all along."""
    if "three quarter" in tr["view"] or "side on" not in tr["view"] or p["late_after"] or NOT_FLAT & set(tr["moves"]):
        return []
    v = np.array(p["metres"]) * 10.0
    a, b = np.arange(len(v)) / 10.0, (np.arange(len(v)) + 1) / 10.0
    e = tr["events"]
    pop = e.get("pop", e.get("extend_start", e.get("lock_in", e.get("catch", e.get("touchdown", 99.0)))))
    down = e.get("touchdown", 99.0)
    if down < pop:                                             # (a piece that begins in the air)
        pop = 0.0
    push = np.zeros(len(v), bool)
    for x, y in (("foot_off", "foot_back"), ("push_off", "foot_back")):
        if x in e:
            push |= (b > e[x] - 0.05) & (a < e.get(y, 99.0) + 0.05)
    roll = ((b <= pop + 1e-6) | (a >= down - 1e-6)) & ~push
    grind = (a >= e["lock_in"] - 1e-6) & (b <= e["off"] + 1e-6) if "lock_in" in e and "off" in e else np.zeros(len(v), bool)
    if "slide" in e and "off" in e:
        grind = (a >= e["slide"] - 0.05) & (b <= e["off"] + 0.05)
        roll &= a >= e["off"]
    out = []

    def add(row, i):
        out.append(dict(row=row, value=float(np.median(v[i])), err=0.10 * float(np.median(v[i])), film=tr["source"]["file"].replace("refs/clips/", ""), **{"from": int(p["photos"][i[0]]), "to": int(p["photos"][i[-1] + 1])},
                        how="photographs ten a second: how far his middle came across the picture, the camera's turning taken out, the board 0.80 m (burst_clock.json, pace)", table="burst_clock.json", piece=p["segment"]))

    i = np.nonzero(roll)[0]
    for st in (np.split(i, np.nonzero(np.diff(i) > 1)[0] + 1) if len(i) else []):
        if len(st) >= 3:
            add("speed.cruise", st)
            if "lock_in" in e and b[st[-1]] <= e["lock_in"] and e["lock_in"] - b[st[-1]] < 1.0:
                add("speed.rolling_next_to_rail", st[a[st] >= e["lock_in"] - 1.0] if (a[st] >= e["lock_in"] - 1.0).any() else st[-1:])
    i = np.nonzero(grind)[0]
    if len(i) >= 2:
        add("speed.on_rail", i)
    return out


def bursts():
    out = []
    for p in json.load(open(os.path.join(TRACK, "burst_clock.json")))["pace"]:
        f = os.path.join(TRACK, p["segment"] + ".json")
        if os.path.exists(f):
            d, _, _, e = track(p["segment"])
            out += of_burst(p, {"view": d["view"], "events": e, "source": d["source"], "moves": d["moves"]})
    return out


def make_speeds(path):
    res = json.load(open(path))
    rows, left = [], []
    for n in sorted(res):
        g = speeds_of(res[n])
        rows += g
        if not g:
            left.append((n, res[n]["camera"], res[n]["view"], " ".join(res[n]["moves"])))
    os.makedirs(MORE, exist_ok=True)
    with open(os.path.join(MORE, "speeds.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, ["row", "value", "err", "piece", "film", "from", "to", "how", "table"])
        w.writeheader()
        for r in rows:
            w.writerow(dict(r, value="%.3f" % r["value"], err="%.3f" % r["err"]))
    with open(os.path.join(MORE, "speeds_left_out.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["piece", "camera", "view", "moves", "why: no stretch of 0.25 s of flat rolling, grind or manual that is seen from the side by a still or panning camera"])
        for x in left:
            w.writerow(list(x) + [""])
    return rows, left


# --- the man in the picture ----------------------------------------------------------------------------------------------------------

STATES = {"up": "picture_height.rolling_upright", "tuck": "picture_height.rolling", "air": "picture_height.street_air_middle", "grind": "picture_height.grind_settled", "manual": "picture_height.manual_settled"}


def of_pictures(rows):
    """Readings of pictures.csv: one of each stretch and state: the middle of its pictures. An empty `head` is one that is out of the picture at the top
    (higher than any other); a stretch with half of them and more is not read."""
    by = {}
    for r in rows:
        by.setdefault((r["film"], r["stretch"], r["state"]), []).append(r)
    out = []

    def put_(row, v, rr, how, err):
        ns = [int(r["n"]) for r in rr]
        out.append({"row": row, "value": float(v), "err": err, "film": rr[0]["film"], "from": min(ns), "to": max(ns), "how": how, "table": "pictures.csv"})

    E = "by eye from pictures with lines at every tenth of the height, the stretch's middle; a filmer who goes along"
    for (film, st, state), rr in by.items():
        cut = sum(r["head"] == "" for r in rr)
        if 2 * cut >= len(rr):
            continue
        head = [float(r["head"]) if r["head"] != "" else -np.inf for r in rr]
        feet = [float(r["feet"]) for r in rr]
        put_(STATES[state], np.median([f - h for f, h in zip(feet, head)]), rr, "his head's row to his feet's, " + E, 0.03)
        if state != "up":
            continue
        put_("camera.head_row", np.median(head), rr, "his head's row, " + E, 0.02)
        put_("camera.feet_row", np.median(feet), rr, "his feet's row, " + E, 0.02)
        hz = [(float(r["horizon"]), h, f) for r, h, f in zip(rr, head, feet) if r.get("horizon")]
        if hz:
            put_("camera.horizon_row", np.median([x[0] for x in hz]), rr, "the far end of flat ground, " + E, 0.04)
            cm = [(f - z) / (f - h) * 1.78 for z, h, f in hz if np.isfinite(h)]
            if cm:
                put_("camera.height_above_ground_cruise", np.median(cm), rr, "where the horizon cuts him (he stands 1.78 m), " + E, 0.15)
    return out


def of_lens(rows, lens):
    """How far the camera is from him: the angle that he fills (1.78 m, standing), where the lens was measured (research/track/lens.json: pixels a radian of
    a picture 1280 x 720 whose distance from the middle is the angle) and the horizon is read."""
    by = {}
    for r in rows:
        if r["state"] == "up" and r["head"] != "" and r.get("horizon") and r["film"] in lens:
            by.setdefault((r["film"], r["stretch"]), []).append(r)
    out = []
    for (film, st), rr in by.items():
        D = []
        for r in rr:
            h, f, z = (float(r[k]) for k in ("head", "feet", "horizon"))
            c = (f - z) / (f - h) * 1.78
            a = (f - h) * 720 / lens[film]["f"]
            lo, hi = 0.3, 20.0
            for _ in range(60):                             # the angle he fills gets smaller the farther he is
                m = (lo + hi) / 2
                lo, hi = (m, hi) if np.arctan(c / m) + np.arctan((1.78 - c) / m) > a else (lo, m)
            D.append((m, np.hypot(m, 0.9 - c)))
        ns = [int(r["n"]) for r in rr]
        for row, v in zip(("camera.distance_behind_cruise", "camera.distance_3d_cruise"), np.median(D, axis=0)):
            out.append({"row": row, "value": float(v), "err": 0.15 * float(v), "film": film, "from": min(ns), "to": max(ns), "how": "the angle that he fills, standing (1.78 m), lens from lens.json; level distance from camera to man, a filmer who goes along beside or before him", "table": "pictures.csv"})
    return out


def of_airs(res, films):
    """(readings, left out) of real_air.py's airs. Read is an air whose man keeps his scale within a third, whose line from leaving to coming back is less than
    0.6 of what is read, and whose height and time agree within a third with a fall at 9.81 m/s2 (8 height / T squared of 6.54 to 13.1). Where they do
    not the film is slowed down, or the height is seen foreshortened (from the deck): which of the two cannot be told, so neither counts."""
    keep, left = [], []
    for i in sorted(res):
        r = res[i]
        film, a, b = films[i]
        base = dict(film=film, **{"from": a, "to": b})
        lo, hi = r["px_spread"]
        why = ""
        if lo < 0.7 * hi:
            why = "the man's scale changes by %.0f %% over the air" % (100 * (hi / lo - 1))
        elif abs(r["back_minus_leave_m"]) > 0.6 * r["height"]:
            why = "the line from leaving to coming back (%.2f m) is as much as what is read (%.2f m)" % (r["back_minus_leave_m"], r["height"])
        elif not 9.81 * 2 / 3 <= r["g"] <= 9.81 * 4 / 3:
            why = "%.2f m in %.2f s would be a fall at %.1f m/s2: %s" % (r["height"], r["T"], r["g"], "the height is misread" if r["g"] > 9.81 else "slowed down, or the height is seen foreshortened")
        if why:
            left.append(dict(base, row="vert.apex_over_coping", why=i + ": " + why))
            continue
        keep.append(dict(base, row="vert.apex_over_coping", value=r["height"], err=0.2 * r["height"], how="feet at the top over the lip, the man's shin and trunk as the ruler, the camera's motion from the background (real_air.py)", table="airs.json", piece=i))
        if i != "E1":                                       # (its time is in real_all.py: may_bowl_air1)
            keep.append(dict(base, row="vert.air_coping_to_coping", value=r["T"], err=0.07, how="pictures from the board's passing the lip to its passing it coming down, by eye (airs.csv)", table="airs.json", piece=i))
    return keep, left


def airs():
    p = os.path.join(MORE, "airs.json")
    films = {}
    for l in open(os.path.join(MORE, "airs.csv")):
        x = l.rstrip("\n").split("|")
        if len(x) >= 6 and x[0] != "id":
            films[x[0]] = (x[1], int(x[2]), int(x[3]))
    return of_airs(json.load(open(p)), films) if os.path.exists(p) else ([], [])


def together(a, b):
    """Two sets of rows as one: where both have a row its readings are put together."""
    out = {k: dict(v) for k, v in a.items()}
    for k, v in b.items():
        if k not in out:
            out[k] = dict(v)
            continue
        put(out, k, out[k]["values"] + v["values"], out[k]["src"] + "; " + v["src"], "; ".join(x for x in (out[k]["note"], v["note"]) if x), max(out[k]["err"], v["err"]))
    return out


# (piece, from, to): all pieces with a lock or a manual of 0.8 s and more, by their events
GRIND = [("may_boardslide", "lock_in", "off"), ("may_boardslide2", "lock_in", "off"), ("par_static_ledge", "lock_in", "exit_pop")]
MANUAL = [("ele_ledge_man", "touchdown", "manual_end"), ("kenya_manual", "touchdown", "manual_end"), ("dp_manual", "manual_start", "manual_end")]


def put(out, key, vals, src, note, err=0.0):
    v = [float(x) for x in vals]
    if v:
        out[key] = {"mean": float(np.mean(v)), "min": min(v), "max": max(v), "n": len(v), "err": err, "src": src, "note": note, "values": v}


def settles(out):
    v, w = [], []
    for s, a, b in GRIND:
        _, t, J, e = track(s)
        x = settle(t, J, e[a], e[b])
        if x is not None:
            v.append(x)
    for s, a, b in MANUAL:
        _, t, J, e = track(s)
        x = settle(t, J, e[a], e[b])
        if x is not None:
            w.append(x)
    how = "the rule that ours is read with (ours_all.settled) on the tracks, made 60 a second; 0.8 s is the most it can say; tracks are smoothed (10 Hz limbs, 6 Hz trunk)"
    put(out, "grind.contact_to_settled_pose", v, "research/track: " + ", ".join(s for s, _, _ in GRIND), how, 0.04)
    for k in ("manual.touchdown_to_settled_balance", "manual.meter_to_settled_balance"):
        put(out, k, w, "research/track: " + ", ".join(s for s, _, _ in MANUAL), how + "; dp_manual from its start (it is caught in it)", 0.04)


def real_more():
    out = {}
    settles(out)
    rows = {}
    for r in readings() + table("speeds.csv") + bursts() + airs()[0] + of_pictures(table("pictures.csv")) + of_lens(table("pictures.csv"), json.load(open(os.path.join(TRACK, "lens.json")))):
        rows.setdefault(r["row"], []).append(r)
    for k, rr in rows.items():
        v = [float(r["value"]) for r in rr]
        e = float(np.mean([float(r["err"]) for r in rr]))
        films = sorted({r["film"] for r in rr})
        put(out, k, v, "research/real_more (%s): %s" % (", ".join(sorted({r["table"] for r in rr if r.get("table")}) or ["readings.csv"]), "; ".join(films)), "; ".join(sorted({r["how"] for r in rr})) + "; error of one about %.2g" % e, e)
    if "speed.cruise" in out:
        c = out["speed.cruise"]
        put(out, "derived.cruise_speed_kmh", [3.6 * v for v in c["values"]], c["src"], "speed.cruise times 3.6", 3.6 * c["err"])
    import real_all
    a = real_all.real()
    T, k = a["vert.air_coping_to_touchdown"], a["vert.height_coefficient"]["mean"]
    put(out, "vert.apex_over_coping_from_air_time", [k * t * t for t in T["values"]], T["src"], "k T squared, k as on people (the row of k), T from vert.air_coping_to_touchdown on people: " + T["note"], 0.2)
    return out


if __name__ == "__main__":
    if sys.argv[1:2] == ["speeds"]:
        rows, left = make_speeds(sys.argv[2])
        for r in rows:
            print("%-28s %.2f  %-18s %s %d-%d" % (r["row"], r["value"], r["piece"], r["film"], r["from"], r["to"]))
        print("%d readings; nothing to read in %d pieces" % (len(rows), len(left)))
        sys.exit(0)
    for k, v in sorted(real_more().items()):
        print("%-48s %.3f (%.3f to %.3f), n=%d  err %.2g  %s" % (k, v["mean"], v["min"], v["max"], v["n"], v["err"], v["src"]))
    print("\nairs left out:")
    for x in airs()[1]:
        print("  %s  (%s %d-%d)" % (x["why"], x["film"], x["from"], x["to"]))
