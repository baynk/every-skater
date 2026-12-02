#!/usr/bin/env python3
"""The best ten seconds of every kind in a folder of runs (tapes with what happens in them beside them, as find_runs.gd writes them).

    moments.py RUNS_DIR[,DIR...] [--check check.jsonl] [--top 3] [--out moments.json] [--secs 10] [--only KIND]

A kind is a question a critic may ask ("a rail in a line", "a big air"); a window of ten seconds is rated by what is in it: the thing
itself, how much else is done, how long nothing is done, how often the picture is cut, or he is hidden (film_check.gd).
"""
import argparse
import glob
import json
import os
import re

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--check", default="")
ap.add_argument("--top", type=int, default=3)
ap.add_argument("--out", default="")
ap.add_argument("--secs", type=float, default=10.0)
ap.add_argument("--only", default="")
ap.add_argument("--level", default="")
a = ap.parse_args()

kinds_of = {}
if a.level:
    m = json.load(open(os.path.join(a.level, "meta.json")))
    for g, i in m["groups"].items():
        kinds_of[i["name"]] = (i.get("kind", ""), i.get("zone", ""))
FLIPS = ["Kickflip", "Heelflip", "Shove-It", "360 Flip", "Laser Flip", "Hardflip", "Inward Heelflip", "Treflip", "Varial"]
GRABS = ["Indy", "Melon", "Nosegrab", "Tailgrab", "Mute", "Crail", "Stalefish", "Method", "Grab"]
DARK = {"Undercroft", "West penstock", "East penstock", "Draft trench"}
INDOOR = DARK | {"Turbine hall"}
check = {}
if a.check and os.path.exists(a.check):
    for l in open(a.check):
        d = json.loads(l)
        if d["fps"] == 60:
            check[d["tape"]] = d


def has(name, words):
    return any(w in name for w in words)


def kind_of(t):
    return kinds_of.get(t["what"], ("", ""))[0]


def windows(run):
    ts = run["tricks"]
    starts = sorted({max(0.0, round(t["t0"] - 1.0, 2)) for t in ts} | {max(0.0, round(t["t0"] - 2.5, 2)) for t in ts})
    return [s for s in starts if s + a.secs <= run["secs"] + 0.5]


def within(ts, s, e):
    return [t for t in ts if t["t1"] > s + 0.3 and t["t0"] < e - 0.3]


def base(run, s, e, name):
    """What any ten seconds are worth: tricks, variety; less what is waited, hidden, cut."""
    ts = within(run["tricks"], s, e)
    v = sum(min(t["full"], 700) for t in ts) / 250.0
    v += 0.35 * len({re.sub(r"(Fakie|Switch|Nollie|Frontside|Backside) ", "", t["name"]) for t in ts})
    v += 0.5 * len({t["what"] for t in ts if t["what"]})
    last = s
    idle = 0.0
    for t in sorted(ts, key=lambda t: t["t0"]):
        idle += max(0.0, t["t0"] - last - 0.9)
        last = max(last, t["t1"])
    idle += max(0.0, e - last - 0.9)
    v -= 1.2 * idle
    for q in run["events"]:
        if s <= q[0] <= e and q[1] in ("stumble", "bail"):
            v -= 8.0
    c = check.get(name)
    if c:
        v -= 1.5 * sum(1 for x in c["cuts"] if s <= x <= e)
        v -= 0.08 * sum(n for x, n in c["hidden"] if s <= x <= e)
        v -= 0.03 * sum(n for x, n in c["out"] if s <= x <= e)
        v -= 0.02 * sum(n for x, n in c["close"] if s <= x <= e)
        v -= 0.05 * sum(1 for x, n in c["quick"] if s <= x <= e)
    lines = {t["line"] for t in ts}
    v -= 0.4 * max(0, len(lines) - 1)
    return v, ts


def airs(run, s, e):
    return [x for x in run["airs"] if s + 0.2 <= x[0] - x[1] and x[0] <= e - 0.2]


def grinds(run, s, e):
    return [x for x in run["grinds"] if s <= x[0] - x[1] and x[0] <= e]


def k_rail(run, s, e, ts):
    v = 0.0
    for t in ts:
        if t["kind"] == "grind" and kind_of(t) == "rail":
            d = t["t1"] - t["t0"]
            q = 2.0 + 2.0 * min(d, 4.0)
            if " to " in t["name"]:
                q += 2.0
            after = [u for u in ts if 0 <= u["t0"] - t["t1"] < 0.5 and has(u["name"], FLIPS)]
            q += 2.0 if after else 0.0
            v = max(v, q)
    return v


def k_bowl(run, s, e, ts):
    vs = [x for x in airs(run, s, e) if x[6] and x[1] > 0.6]
    v = sum(2.0 * x[1] + 1.5 * max(x[2], 0) for x in vs)
    v += sum(1.0 for t in ts if t["kind"] == "grind" and kind_of(t) == "coping")
    v += sum(0.8 for t in ts if "Stall" in t["name"] or "Rock" in t["name"])
    return v if len(vs) >= 2 else v * 0.3


def k_big_air(run, s, e, ts):
    xs = airs(run, s, e)
    if not xs:
        return 0.0
    b = max(xs, key=lambda x: x[1])
    v = 5.0 * max(b[1] - 0.8, 0) + 2.0 * max(b[2] - 0.8, 0)
    for t in ts:
        if abs(t["t1"] - b[0]) < 0.3:
            v += 1.5 * has(t["name"], GRABS) + (2.5 if re.search(r"(540|720|900)", t["name"]) else 1.2 if "360" in t["name"] else 0)
    v += sum(0.8 for x in xs if x[1] > 1.1)
    return v if b[1] > 1.0 else 0.0


def k_manual(run, s, e, ts):
    ms = [t for t in ts if t["kind"] == "manual"]
    d = sum(min(t["t1"] - t["t0"], 2.5) for t in ms)
    links = 0
    for i, t in enumerate(ts):
        if t["kind"] == "manual":
            links += int(i > 0 and 0 <= t["t0"] - ts[i - 1]["t1"] < 0.4 and i + 1 < len(ts) and ts[i + 1]["t0"] - t["t1"] < 0.4)
    return 1.2 * d + 2.0 * links if len(ms) >= 2 else 0.0


def k_flat(run, s, e, ts):
    fs = [t for t in ts if not t["what"] and t["kind"] == "air" and has(t["name"], FLIPS)]
    return 1.8 * len(fs) + 0.8 * len({t["name"] for t in fs}) if len(fs) >= 2 else 0.0


def k_light(run, s, e, ts):
    zs = [z for z in run["districts"] if s <= z[1] <= e]
    inn = any(z[0] in INDOOR for z in zs)
    return (3.0 + 1.0 * len(zs) + (2.0 if any(z[0] in DARK for z in zs) else 0)) if inn and len(zs) >= 2 else 0.0


def k_wall(run, s, e, ts):
    v = 0.0
    for t in ts:
        if t["kind"] == "wall":
            d = t["t1"] - t["t0"]
            q = 3.0 + 8.0 * min(d, 0.8)
            q += 3.0 if any(0 <= u["t0"] - t["t1"] < 0.9 and u["kind"] == "grind" for u in ts) else 0.0
            v = max(v, q)
    return v


def k_dark(run, s, e, ts):
    inside = 0.0
    zs = run["districts"]
    for i, z in enumerate(zs):
        z1 = zs[i + 1][1] if i + 1 < len(zs) else run["secs"]
        if z[0] in INDOOR:
            inside += max(0.0, min(e, z1) - max(s, z[1]))
    return 5.0 if inside > 8.0 else 0.0


def k_gap(run, s, e, ts):
    v = 0.0
    for t in ts:
        if t["what"].startswith("gap "):
            x = [y for y in airs(run, s, e) if abs(y[0] - t["t1"]) < 0.3]
            q = 3.0
            if x:
                q += 3.0 * max(x[0][1] - 0.7, 0) + 1.2 * max(x[0][3], 0) + 0.25 * max(x[0][7] - 4, 0)
            v = max(v, q + min(t["full"], 600) / 200.0)
    return v


def k_long(run, s, e, ts):
    v = 0.0
    for g in grinds(run, s, e):
        if g[1] > 2.0:
            v = max(v, 1.6 * min(g[1], 8.0))
    return v


def k_hubba(run, s, e, ts):
    v = 0.0
    for t in ts:
        if t["kind"] == "grind" and "Hubba" in t["what"]:
            v = max(v, 3.0 + 1.5 * min(t["t1"] - t["t0"], 3.0) + (2.0 if " to " in t["name"] else 0))
    return v


def k_stairs(run, s, e, ts):
    v = 0.0
    for t in ts:
        if re.search(r"(Eight|Seventeen|Sixteen|Fish Steps)", t["what"]) or "Handrail" in t["what"]:
            v = max(v, 3.0 + min(t["full"], 600) / 150.0)
    return v


def k_street(run, s, e, ts):
    v = 0.0
    n = 0
    for t in ts:
        if t["kind"] == "grind" and kind_of(t) in ("ledge", "pad") and "Hubba" not in t["what"]:
            n += 1
            q = 2.0 + 1.6 * min(t["t1"] - t["t0"], 3.0) + (2.0 if " to " in t["name"] else 0.0)
            q += 2.0 if [u for u in ts if 0 <= u["t0"] - t["t1"] < 0.5 and has(u["name"], FLIPS)] else 0.0
            v = max(v, q)
    return v + 0.8 * max(n - 1, 0)


def k_drop(run, s, e, ts):
    v = 0.0
    for x in airs(run, s, e):
        if x[3] > 1.2:
            q = 2.2 * min(x[3], 4.0) + 2.0 * max(x[1] - 0.7, 0)
            for t in ts:
                if abs(t["t1"] - x[0]) < 0.3:
                    q += min(t["full"], 600) / 200.0
            v = max(v, q)
    return v


def k_speed(run, s, e, ts):
    ps = [q for q in run["path"] if s <= q[0] <= e]
    if len(ps) < 20:
        return 0.0
    d = sum(((b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2 + (b[3] - a[3]) ** 2) ** 0.5 for a, b in zip(ps, ps[1:]))
    v = d / (ps[-1][0] - ps[0][0])
    return 3.0 * max(v - 6.0, 0.0) + 0.35 * len(ts) if v > 6.8 and len(ts) >= 5 else 0.0


def k_fall(run, s, e, ts):
    v = 0.0
    for q in run["events"]:
        if q[1] == "bail" and s + 2.5 <= q[0] <= s + 5.0:
            i = min(range(len(run["path"])), key=lambda k: abs(run["path"][k][0] - q[0]))
            a, b = run["path"][max(i - 3, 0)], run["path"][i]
            sp = ((b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2 + (b[3] - a[3]) ** 2) ** 0.5 / max(b[0] - a[0], 0.05)
            after = [t for t in ts if t["t0"] > q[0] + 2.0]
            v = max(v, 12.0 + 0.8 * min(sp, 9.0) + min(len(after), 3) + 1.5 * len([t for t in ts if t["t1"] < q[0]]))
    return v


def k_transfer(run, s, e, ts):
    v = 0.0
    for t in ts:
        if "Transfer" in t["what"] or "Spout" in t["what"]:
            v = max(v, 4.0 + min(t["full"], 600) / 150.0)
    return v


def k_launch(run, s, e, ts):
    v = 0.0
    for x in airs(run, s, e):
        if x[1] > 1.0 and not x[6] and (x[3] > 1.0 or x[2] > 1.0):
            v = max(v, 4.0 * (x[1] - 0.7) + 0.8 * max(x[3], 0) + 1.0 * max(x[2], 0))
    return v


KINDS = {"rail": k_rail, "bowl": k_bowl, "big_air": k_big_air, "manual": k_manual, "flat_flips": k_flat, "light": k_light, "wall": k_wall, "dark": k_dark, "gap": k_gap, "long_grind": k_long,
         "hubba": k_hubba, "stairs": k_stairs, "street_ledge": k_street, "drop": k_drop, "speed": k_speed, "fall": k_fall, "transfer": k_transfer, "launch": k_launch, "any": lambda run, s, e, ts: 3.0}

out = {}
for path in sorted(p for d in a.runs.split(",") for p in glob.glob(os.path.join(d, "*.json"))):
    run = json.load(open(path))
    if "tricks" not in run or "path" not in run:
        continue
    name = os.path.basename(path)
    for s in windows(run):
        e = s + a.secs
        b, ts = base(run, s, e, name)
        for k, f in KINDS.items():
            if a.only and k != a.only:
                continue
            x = f(run, s, e, ts)
            if x > 0:
                out.setdefault(k, []).append({"kind": k, "tape": path, "t": round(s, 2), "rating": round(b + 1.5 * x, 2), "thing": round(x, 2), "rest": round(b, 2), "tricks": [[t["t0"], t["t1"], t["name"], t["what"], t["full"]] for t in ts]})
best = {}
for k, v in out.items():
    v.sort(key=lambda q: -q["rating"])
    got = []
    for q in v:
        if any(o["tape"] == q["tape"] and abs(o["t"] - q["t"]) < a.secs * 0.6 for o in got):
            continue
        got.append(q)
        if len(got) >= a.top:
            break
    best[k] = got
for k in KINDS:
    for q in best.get(k, []):
        print("%-11s %6.1f (%.1f + rest %.1f)  %s at %.1f s" % (k, q["rating"], q["thing"], q["rest"], os.path.basename(q["tape"]), q["t"]))
        for t in q["tricks"]:
            print("        %6.2f-%6.2f %-40s %4d %s" % (t[0] - q["t"], t[1] - q["t"], t[2], t[4], t[3]))
if a.out:
    json.dump(best, open(a.out, "w"), indent=1)
