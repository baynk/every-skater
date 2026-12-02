#!/usr/bin/env python3
"""What somebody who cuts a film wants to know of runs: film_table.py TAPE.json [TAPE.json ...] [--list]

Waits (nothing is done: from the end of one trick to the beginning of the next), big airs, long grinds, gaps, drops, walls, manuals, flips on plain
ground, districts, how it begins and how it ends. --list: the tricks too."""
import argparse, json, os, re

ap = argparse.ArgumentParser()
ap.add_argument("tapes", nargs="+")
ap.add_argument("--list", action="store_true")
a = ap.parse_args()


def reached(r, g, after):
    """When the goal was reached first after that time, or None (good_for of lib/search.gd, from what is told in the file)."""
    if "zone" in g:
        ts = [z[1] for z in r["districts"] if z[0] == g["zone"] and z[1] >= after - 30]
        return ts[0] if ts else None
    if "pos" in g:
        ts = [q[0] for q in r["path"] if ((q[1] - g["pos"][0]) ** 2 + (q[3] - g["pos"][2]) ** 2) ** 0.5 < g.get("r", 3.0) and abs(q[2] - g["pos"][1]) < 2.2 and q[0] >= after]
        return ts[0] if ts else None
    for t in r["tricks"]:
        if t["what"] != g["spot"] or t["t1"] < after or "kind" in g and t["kind"] != g["kind"] or "full" in g and t["full"] < g["full"]:
            continue
        if "spin" in g:
            m = re.search(r"\b(180|360|540|720|900|1080)\b(?! Flip)", t["name"])
            if not m or int(m.group(1)) < g["spin"]:
                continue
        if "secs" in g:
            d = t["t1"] - t["t0"]
            if t["kind"] == "air":
                d = max([x[1] for x in r["airs"] if abs(x[0] - t["t1"]) < 0.06] or [0])
            elif t["kind"] == "grind":
                d = max([x[1] for x in r["grinds"] if abs(x[0] - t["t1"]) < 0.3] or [0])
            if d < g["secs"]:
                continue
        return t["t1"]
    return None


for p in a.tapes:
    r = json.load(open(p))
    T = r["tricks"]
    big = [t for t in T if t["full"] >= 15]
    waits = []
    last = 0.0
    for t in big:
        if t["t0"] - last > 1.5:
            waits.append((round(last, 1), round(t["t0"], 1), round(t["t0"] - last, 1)))
        last = max(last, t["t1"])
    end = float(r["seconds"])
    if end - last > 1.5:
        waits.append((round(last, 1), end, round(end - last, 1)))
    airs = [x for x in r["airs"] if x[1] >= 1.2]
    highs = [x for x in r["airs"] if x[2] >= 2.0]
    drops = [x for x in r["airs"] if x[3] >= 2.0]
    grinds = [g for g in r["grinds"] if g[1] >= 2.0]
    flats = [t for t in big if t["kind"] == "air" and not t["what"]]
    mans = [t for t in big if t["kind"] == "manual"]
    walls = [t for t in big if t["kind"] == "wall"]
    gaps = [t for t in big if t["what"].startswith("gap ")]
    z = []
    for q in r["districts"]:
        if q[0] not in z:
            z.append(q[0])
    print("%s: %d points, %d lines (best %d x%d), value %.1f; %d tricks, %d on plain ground, %d manuals (longest %.1f), %d walls, %d gaps; obstacles %s; %d poor landings; %d districts" % (
        os.path.basename(p), r["total"], len(r["lines"]), max([l["value"] for l in r["lines"]] or [0]), max([l["mult"] for l in r["lines"]] or [0]), r.get("value", 0), len(big), len(flats), len(mans), max([t["t1"] - t["t0"] for t in mans] or [0]), len(walls), len(gaps), r.get("obstacles", ""), r.get("poor", 0), len(z)))
    print("   waits over 1.5 s: %d, over 2 s: %d, longest %.1f: %s" % (len(waits), len([w for w in waits if w[2] > 2.0]), max([w[2] for w in waits] or [0]), waits))
    print("   airs of 1.2 s and more: %s" % ["%.1f: %.2f s %.1f m" % (x[0] - x[1], x[1], x[2]) for x in airs])
    print("   drops of 2 m and more: %s" % ["%.1f: %.1f m" % (x[0] - x[1], x[3]) for x in drops])
    print("   grinds of 2 s and more: %s" % ["%.1f: %.1f s %.0f m %s" % (g[0] - g[1], g[1], g[2], g[3]) for g in grinds])
    print("   gaps: %s; walls: %s" % (["%.1f %s" % (t["t0"], t["what"]) for t in gaps], ["%.1f %s %.2f s" % (t["t0"], t["what"], t["t1"] - t["t0"]) for t in walls]))
    if r.get("route", {}).get("goals"):
        last_g = 0.0
        told = []
        for g in r["route"]["goals"]:
            x = reached(r, g, last_g)
            told.append("%s %s" % (g.get("spot", g.get("zone", g.get("pos"))), "MISSED" if x is None else "%.0f" % x))
            last_g = x if x is not None else last_g
        print("   goals (in this order): %s" % "; ".join(told))
    print("   first at %.1f: %s; last %.2f-%.2f: %s %s" % (big[0]["t0"], big[0]["name"], big[-1]["t0"], big[-1]["t1"], big[-1]["name"], big[-1]["what"]))
    P = [q for q in r["path"] if q[0] <= end]
    v = [(((b[1] - c[1]) ** 2 + (b[2] - c[2]) ** 2 + (b[3] - c[3]) ** 2) ** 0.5 / max(b[0] - c[0], 1e-6), c[0]) for c, b in zip(P, P[5:])]
    stands, at = [], None
    for x, t in v:
        if x < 2.0 and at is None:
            at = t
        elif x >= 2.0 and at is not None:
            if t - at >= 0.6:
                stands.append((round(at, 1), round(t - at, 1)))
            at = None
    names = {}
    for t in big:
        n = re.sub(r"\b(Switch|Fakie|Nollie|Frontside|Backside) ", "", t["name"])
        names[n] = names.get(n, 0) + 1
    often = sorted(names.items(), key=lambda q: -q[1])[:4]
    print("   speed: middle %.1f, fastest %.1f m/s; under 2 m/s for 0.6 s and more: %d times, %.1f s: %s; most often: %s; %d different tricks of %d; switch %d" % (
        sorted(x for x, _ in v)[len(v) // 2], max(x for x, _ in v), len(stands), sum(q[1] for q in stands), stands[:8], ", ".join("%d x %s" % (n, k) for k, n in often), len(names), len(big), len([t for t in big if t["name"].startswith("Switch")])))
    if a.list:
        for t in big:
            print("     %6.2f-%6.2f %-46s %4d %s" % (t["t0"], t["t1"], t["name"], t["full"], t["what"]))
