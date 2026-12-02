#!/usr/bin/env python3
"""Per-sample tables (Markdown) for research/measure_games.md, built from events.csv and the JSON results.

  tables.py > work/measure_games/tables.md
"""
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import stats as ST  # noqa: E402

EV = ST.events()
SH = {"thps34-pc-a": "A34", "thps34-pc-b": "B34", "thps34-pc-c": "C34", "thps12-pc-a": "A12", "thps12-pc-b": "B12", "skate3-x360-360p": "SK3", "thps2-ps1": "T2", "skater-xl-clip": "XL", "skater-xl-trailer": "XLT"}


def d(e, a, b):
    m = e["m"]
    return ST.tf(e["clip"], m[b]) - ST.tf(e["clip"], m[a]) if a in m and b in m else None


def f(x, n=2):
    return "-" if x is None or (isinstance(x, float) and not np.isfinite(x)) else f"{x:.{n}f}"


def fr(e, k):
    return f"{e['m'][k]:g}" if k in e["m"] else "-"


def row(*c):
    print("| " + " | ".join(str(x) for x in c) + " |")


def head(*c):
    row(*c)
    row(*["---"] * len(c))


def main():
    H = ST.jl("heights.json") or {"ollie": [], "vert": []}
    ho = {r["id"]: r for r in H["ollie"]}
    hv = {r["id"]: r for r in H["vert"]}
    B = ST.jl("bodystats.json") or {"landing": [], "pops": []}
    bl = {q["id"]: q for q in B["landing"]}
    bp = {q["id"]: q for q in B["pops"]}
    kc = ST.vert_coefficient(EV, H)
    rep = {r["id"] for r in (ST.jl("landing_repeats.json") or []) if r["from_is_repeat"]}
    print("\n#### A1. Ollies on flat\n")
    head("id", "clip", "what", "first upward motion", "wheels off", "board level", "touchdown", "rise to wheels off s", "wheels off to touchdown s", "rise to touchdown s", "apex m", "apex / 1.80 m", "gravity m/s2")
    for e in EV:
        if e["kind"] == "ollie":
            h = ho.get(e["id"])
            row(e["id"], SH[e["clip"]], e["label"], fr(e, "rise"), fr(e, "leave"), fr(e, "level"), fr(e, "td"), f(d(e, "rise", "leave"), 3), f(d(e, "leave", "td")), f(d(e, "rise", "td")), f(h and h["apex_m"]), f(h and h["apex_skater_heights"]), f(h and h["gravity"], 1))
    print("\n#### A2. Flip tricks\n")
    head("id", "clip", "what", "wheels off", "flip starts", "flip ends", "feet back on", "touchdown", "air s", "flip s", "catch, share of air", "catch to touchdown s")
    for e in EV:
        if e["kind"] == "flip":
            m = e["m"]
            cf = (m["catch"] - m["leave"]) / (m["td"] - m["leave"]) if all(k in m for k in ("catch", "leave", "td")) else None
            row(e["id"], SH[e["clip"]], e["label"], fr(e, "leave"), fr(e, "flip0"), fr(e, "flip1"), fr(e, "catch"), fr(e, "td"), f(d(e, "leave", "td")), f(d(e, "flip0", "flip1")), f(cf), f(d(e, "catch", "td")))
    print("\n#### A3. Vert airs\n")
    print(f"Height from the air time uses height = {kc[0]:.2f} x T^2 (T from coping to coping in s), fitted on the {kc[1]} airs measured directly.\n")
    head("id", "clip", "what", "board passes coping", "coming down", "wheels on ramp", "coping to coping s", "coping to wheels s", "height over coping m (direct)", "height from air time m", "gravity m/s2 (direct)", "lowest crouch")
    for e in EV:
        if e["kind"] == "vert" and e["clip"].startswith("thps"):
            T = ST.vert_time(e)
            h = hv.get(e["id"])
            row(e["id"], SH[e["clip"]], e["label"], fr(e, "leave"), fr(e, "cop"), fr(e, "td"), f(d(e, "leave", "cop")), f(d(e, "leave", "td")), f(h and h["apex_over_coping_fit_m"], 1), f(kc[0] * T * T if T else None, 1), f(h and h["gravity"], 1), fr(e, "low"))
    print("\n#### A4. Landings\n")
    print("Hip height is the picture distance hip to feet, as a share of the same distance when rolling upright. 'One-frame jump' is the largest one-frame change of the pose near touchdown, as a share of body height, how many times the usual step it is, and how many times both its neighbours (2.4 or more: the pose is replaced in one frame, not compressed; '(first one is a repeat)' means the picture before the jump repeats the one before it, so the jump covers two frames and is not counted). Vert values are affected by the steep camera.\n")
    head("id", "clip", "what", "touchdown", "lowest", "back up", "td to lowest s", "lowest to up s", "lowest hip height", "before touchdown", "one-frame jump", "x usual", "x both neighbours")
    for e in EV:
        if "td" in e["m"] and "low" in e["m"] and e["clip"].startswith("thps") and not e["clip"].startswith("thps2"):
            q, p = bl.get(e["id"]), bp.get(e["id"])
            row(e["id"], SH[e["clip"]], e["label"], fr(e, "td"), fr(e, "low"), fr(e, "up"), f(d(e, "td", "low"), 3), f(d(e, "low", "up"), 3), f(q and q["score"] > 0.5 and q["low"] > 0.15 and q["low"] or None), f(q and q["score"] > 0.5 and q["before"] or None),
                ((f"{p['frame_from']}->{p['frame_to']} {100 * p['step']:.0f} %" + (" (first one is a repeat)" if e["id"] in rep else "")) if p else "-"), (f(p["ratio"], 1) if p else "-"), (f(p["iso"], 1) if p else "-"))
    print("\n#### A5. Grinds and slides\n")
    R = {}
    for l in open(os.path.join(HERE, "railpull.csv")):
        if l.startswith("#") or l.startswith("id|") or not l.strip():
            continue
        p = l.strip().split("|")
        R[p[0]] = p
    head("id", "clip", "what", "contact between frames", "name shown", "lowest", "settled", "contact to name s", "contact to settled s", "pulled onto rail in frames", "px", "m", "boards")
    for e in EV:
        if e["kind"] == "grind" and e["clip"].startswith("thps") and not e["clip"].startswith("thps2"):
            p = R.get(e["id"])
            m = float(p[5]) / 155.0 if p else None
            row(e["id"], SH[e["clip"]], e["label"], fr(e, "snap"), fr(e, "named"), fr(e, "low"), fr(e, "settled"), f(d(e, "snap", "named"), 3), f(d(e, "snap", "settled"), 3), f"{p[2]}->{p[3]}" if p else "-", p[5] if p else "-", f(m), f(m and m / 0.8))
    print("\n#### A6. Manuals, bails, pushes\n")
    head("id", "clip", "what", "marks (frames)", "durations s")
    for e in EV:
        if e["kind"] in ("manual", "manual_exit", "manual_exit_ramp", "bail", "push") and e["clip"].startswith("thps"):
            m = e["m"]
            t = []
            for a, b in (("td", "meter"), ("meter", "named"), ("meter", "settled"), ("meter", "leave"), ("meter", "rail"), ("loss", "glitch"), ("loss", "up"), ("loss", "clean"), ("off", "on")):
                if a in m and b in m:
                    t.append(f"{a} to {b} {d(e, a, b):.2f}")
            row(e["id"], SH[e["clip"]], e["label"], " ".join(f"{k}={v:g}" for k, v in m.items()), ", ".join(t))
    M = ST.jl("metrics.json") or []
    print("\n#### A7. Rolling windows: speed and camera\n")
    head("clip", "frames", "state, place", "speed m/s (median, 10-90 %)", "camera behind m", "camera up m", "pitch deg", "horizon row", "head row", "feet row", "skater px high", "offset sideways", "camera yaw p90 deg/s", "time constant s (r)", "plane points", "used in the means")
    for q in M:
        row(SH[q["clip"]], q["frames"], f"{q['state']}, {q['place']}", f"{q['speed']['median']:.1f} ({q['speed']['p10']:.1f}-{q['speed']['p90']:.1f})", f(q["cam_d"]["median"]), f(q["cam_h"]["median"]), f(q["pitch"]["median"], 1), f(q["horizon"]["median"], 0), f(q["headrow"]["median"], 0), f(q["footrow"]["median"], 0), f(q["px_h"]["median"], 0), f"{100 * q['latx']['median']:+.1f} %", f(q["yaw_rate_p90abs"], 0), (f"{q['tau']:.2f} ({q['tau_r']:.2f})" if q.get("tau_r") is not None and np.isfinite(q["tau_r"]) else "-"), q["plane"], "yes" if q.get("plane_ok", True) else "no: plane not believable")
    Q = ST.jl("railspeed.json") or []
    print("\n#### A8. Speed on rails and in manuals\n")
    head("id", "clip", "frames", "what", "speed m/s", "first third", "last third", "camera speed", "residual m", "scale spread")
    for r in Q:
        row(r["id"], SH[r["clip"]], r["frames"], r["what"], f(r["speed"], 1), f(r["first_third"], 1), f(r["last_third"], 1), f(r["camera_speed"], 1), f(r["resid"]), f"{r['scale_spread'][0]:.2f}-{r['scale_spread'][1]:.2f}")


if __name__ == "__main__":
    main()
