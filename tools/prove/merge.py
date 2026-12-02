#!/usr/bin/env python3
"""Puts the shards of the proving programs together and writes the reports.

  merge.py --work WORKDIR --out research/prove [--level KEY] [--sim KEY] [--what "commit ..."]

Reads WORKDIR/{surf,edges,finds,lines,jitter,bots,evolve,wild,falls,walls,session}_<level>_<sim>_v<programs>_*. Unless told which, takes the
level and the simulation of the newest file. Of every kind only the newest version of the programs is read: results
of different checks are never added up. Writes OUT/runs/<level>_<sim>/ and copies the summary to OUT/summary.md, .json.
Nothing here decides what passes: the checks were made while driving, this only counts.
"""
import argparse, base64, collections, glob, gzip, json, math, os, re, shutil, statistics, struct, sys, time

# worst first
ORDER = ["through body", "through board", "through legs", "through drawn body", "through drawn board", "below", "inside", "sunk", "got out", "under water", "off the map", "stuck", "hang", "held up",
         "lost the ground", "lock unasked", "went up a kerb", "turned at once", "turned in passing", "stopped", "swallowed lip", "eye jump", "drawn apart", "stall stop", "hard landing", "jump", "snap", "graze board", "graze drawn board"]
# what condition 2 is about: each of these is given in full in reproductions.jsonl
# (drawn: the picture is drawn at pos + snap_off; through by that only is seen all the same)
MUST = {"inside", "below", "sunk", "through body", "through board", "through legs", "through drawn body", "through drawn board", "stuck", "hang", "held up", "off the map", "got out", "under water", "lock unasked", "went up a kerb", "turned at once", "turned in passing"}
# told, not judged: the board's place may be put right at once when the picture is eased (eye jump says when it is not)
NOTES = {"jump", "snap", "graze board", "graze drawn board", "graze legs"}
# how fast he rolled over a coping that he went down behind (drop_in of the game): told
DROPS = ["under 4 m/s", "4 to 5", "5 to 6.6", "over 6.6"]
# a leg or a picture in a tree's top, where nobody is (main, Nov 27): told, not judged; body and board are judged all the way up
TREE = "tree's top: "


def read(files):
    out = []
    for f in sorted(files):
        for line in open(f):
            try:
                out.append(json.loads(line))
            except ValueError:
                pass            # a line cut off by a stop: that piece is done again
    return out


def tagged(work, kind, level, sim, ext=".jsonl"):
    """Files of one kind for this level and simulation, of the newest version of the programs only: (version, files)."""
    by = collections.defaultdict(list)
    for f in glob.glob(os.path.join(work, "%s_%s_%s_v*%s" % (kind, level, sim, ext))):
        m = re.match(r"%s_%s_%s_v([0-9a-f]+)_" % (kind, level, sim), os.path.basename(f))
        if m and os.path.getsize(f) > 0:
            by[m.group(1)].append(f)
    if not by:
        return None, []
    v = max(by, key=lambda k: max(os.path.getmtime(f) for f in by[k]))
    return v, sorted(by[v])


def newest(work, kinds):
    best = None
    for k in kinds:
        for f in glob.glob(os.path.join(work, k + "_*_v*_*of*.jsonl")):
            if os.path.getsize(f) == 0:
                continue
            m = re.match(k + r"_([0-9a-z]+)_([0-9a-f]+)_v", os.path.basename(f))
            if m and (best is None or os.path.getmtime(f) > best[0]):
                best = (os.path.getmtime(f), m.group(1), m.group(2))
    return best[1:] if best else (None, None)


def pct(a, b):
    return "-" if b == 0 else "%.1f%%" % (100.0 * a / b)


def note(check):
    return check in NOTES or check.startswith(TREE)


def order(check):
    c = check.split("|")[0]
    return ORDER.index(c) if c in ORDER else len(ORDER)


# ---- A ----------------------------------------------------------------------------------------------

def surfaces(work, level, sim, out):
    version, files = tagged(work, "surf", level, sim)
    rows = read(files)
    if not rows:
        return None
    seen = {}
    for r in rows:
        seen[r["chunk"]] = r
    rows = list(seen.values())
    chunks = rows[0]["chunks"]
    C = collections.Counter
    runs, skips, falls, outside = C(), C(), C(), C()
    failed = collections.defaultdict(C)
    faults = {}
    missed = []
    full = []
    apart = []
    by = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, C()]))
    columns = None
    places = None
    tot = C()
    drops = {k: 0 for k in DROPS}
    for r in rows:
        if r.get("columns"):
            columns = r["columns"]
            places = {"extra": r.get("extra", []), "open": r.get("open_extra", [])}
        for k in ("patches", "reached", "ticks", "borders", "borders_buried", "borders_untried", "outside_runs", "seams", "seams_ridden", "sides", "sides_ridden"):
            tot[k] += int(r.get(k, 0))
        for k, n in zip(DROPS, r.get("drop_ins", [0, 0, 0, 0])):
            drops[k] += int(n)
        tot["same_runs"] += r["same_fps"][0]
        tot["same_differ"] += r["same_fps"][1]
        tot["secs"] += r["secs"]
        tot["errors"] += r.get("errors", 0)
        for k, n in r["runs"].items():
            runs[k] += int(n)
        for k, n in r["skips"].items():
            skips[k] += int(n)
        for k, n in r["falls"].items():
            falls[k] += int(n)
        for k, n in r["outside_faults"].items():
            outside[k] += int(n)
        for c, d in r["failed"].items():
            for k, n in d.items():
                failed[c][k] += int(n)
        for k, q in r["faults"].items():
            f = faults.setdefault(k, {"check": q["check"], "object": q["object"], "state": q["state"], "n": 0, "kinds": C(), "examples": []})
            f["n"] += int(q["n"])
            for t, n in q["kinds"].items():
                f["kinds"][t] += int(n)
            f["examples"] += q["examples"][:max(0, 2 - len(f["examples"]))]
            if q["check"] == "drawn apart":
                apart += [{"by": e["fault"]["by"], "object": q["object"], "state": q["state"], "at": vec(e["fault"]["pos"]), "v": vec(e["fault"].get("before", e["run"]["vel"])), "deg": e["fault"].get("deg"), "wall": e["fault"].get("wall"), "plant": e["fault"].get("plant"), "was": e["fault"].get("was"), "run": e["run"]} for e in q["examples"]]
            if q["check"] in MUST:
                full += [{"check": q["check"], "object": q["object"], "state": q["state"], **e} for e in q["examples"]]
        missed += r["missed"]
        for thing, cells in r.get("by", {}).items():
            for cell, q in cells.items():
                n, d = q if isinstance(q, list) else (q, {})        # (nothing found: only the number of runs)
                by[thing][cell][0] += int(n)
                for c, m in d.items():
                    by[thing][cell][1][c] += int(m)
    # the furthest of each place (half a metre)
    worst_apart = []
    for e in sorted(apart, key=lambda e: -e["by"]):
        if all(math.dist(e["at"], o["at"]) > 0.5 for o in worst_apart):
            worst_apart.append(e)
    by_angle = collections.defaultdict(C)
    for cells in by.values():
        for cell, (n, d) in cells.items():
            by_angle[cell]["runs"] += n
            by_angle[cell].update(d)
    by_fps = {}
    for c, d in failed.items():
        f = C()
        for k, n in d.items():
            f["hands still (any fps)" if k.endswith("any") else k.rsplit(" ", 1)[1] + " fps"] += n
        by_fps[c] = dict(f)
    runs_fps = C()
    for k, n in runs.items():
        runs_fps["hands still (any fps)" if k.endswith("any") else k.rsplit(" ", 1)[1] + " fps"] += n
    reason = C()
    area = C()
    by_obj = collections.defaultdict(C)
    for m in missed:
        rs = sorted(set(re.sub(r" by .*", "", re.sub(r"^faces .*", "faces another surface under 0.3 m away", k)) for k in m["reasons"])) or ["tried %d, never near" % m["tried"]]
        key = "; ".join(rs)
        reason[key] += 1
        area[key] += m["area"]
        by_obj[key][m["object"]] += 1
    res = {
        "level": level, "sim": sim, "programs": version, "columns": columns, "ground_outside_the_areas": places, "chunks_done": len(rows), "chunks": chunks, "complete": len(rows) == chunks,
        "triangles_in_patches": "all (every triangle is in a patch; see test)", "patches_of_level": rows[0]["all_patches"], "borders_of_level": rows[0]["all_borders"],
        "totals": dict(tot), "drop_ins": drops, "runs": sum(runs.values()), "runs_by_kind": dict(runs), "runs_by_fps": dict(runs_fps),
        "failed_runs": {c: sum(d.values()) for c, d in failed.items()}, "failed_by_fps": by_fps, "failed_by_kind": {c: dict(d) for c, d in failed.items()},
        "skipped_approaches": dict(skips.most_common()), "falls": dict(falls), "outside_the_map": {"runs": tot["outside_runs"], "faults": dict(outside)},
        "by_angle": {k: dict(d) for k, d in sorted(by_angle.items())},
        "drawn_apart": worst_apart[:30],
        "never_reached": [{"reason": k, "patches": n, "m2": round(area[k], 1), "objects": dict(by_obj[k].most_common(12))} for k, n in reason.most_common()],
        "faults": sorted(({**f, "kinds": dict(f["kinds"])} for f in faults.values()), key=lambda f: (order(f["check"]), -f["n"])),
    }
    json.dump(res, open(os.path.join(out, "surfaces.json"), "w"), indent=1)
    table = C()
    for f in res["faults"]:
        table[(order(f["check"]), f["check"] + (" (note)" if note(f["check"]) else ""), f["object"])] += f["n"]
    with open(os.path.join(out, "faults_by_object.tsv"), "w") as g:
        g.write("check\tobject\tfaults\tstates\n")
        for (o, c, obj), n in sorted(table.items(), key=lambda kv: (kv[0][0], -kv[1])):
            st = C()
            for f in res["faults"]:
                if f["object"] == obj and f["check"] == c.replace(" (note)", ""):
                    st[f["state"]] += f["n"]
            g.write("%s\t%s\t%d\t%s\n" % (c, obj, n, ", ".join("%s %d" % kv for kv in st.most_common(5))))
    with open(os.path.join(out, "by_obstacle_and_angle.tsv"), "w") as g:
        g.write("driven at\thow, angle\truns\twhat was found\n")
        for thing in sorted(by, key=lambda x: (not x[:1].isdigit(), int(x.split()[0]) if x[:1].isdigit() else 0, x)):
            for cell, (n, d) in sorted(by[thing].items()):
                g.write("%s\t%s\t%d\t%s\n" % (thing, cell, n, ", ".join("%s%s %d" % (c, " (note)" if note(c) else "", m) for c, m in sorted(d.items(), key=lambda kv: (order(kv[0]), kv[0])))))
    full.sort(key=lambda e: (order(e["check"]), e["object"]))
    with open(os.path.join(out, "reproductions.jsonl"), "w") as g:
        for e in full:
            g.write(json.dumps(e) + "\n")
    with gzip.open(os.path.join(out, "never_reached.tsv.gz"), "wt") as g:
        g.write("patch\tobject\tp\tn\tarea\ttried\treasons\n")
        for m in missed:
            g.write("%s\t%s\t%s\t%s\t%.2f\t%d\t%s\n" % (int(m["i"]), m["object"], m["p"], m["n"], m["area"], m["tried"], json.dumps(m["reasons"])))
    t = []
    t.append("SURFACES  level %s  simulation %s  %d of %d chunks%s" % (level, sim, len(rows), chunks, "" if res["complete"] else "  (NOT COMPLETE)"))
    t.append("patches %d of %d: reached %d (%s), not reached %d (every one listed with its reason in never_reached.tsv.gz)" % (tot["patches"], rows[0]["all_patches"], tot["reached"], pct(tot["reached"], tot["patches"]), tot["patches"] - tot["reached"]))
    t.append("open borders of the mesh driven at: %d (%d buried, %d with no approach)" % (tot["borders"], tot["borders_buried"], tot["borders_untried"]))
    if tot["seams"]:
        t.append("seams of the ground ridden along, exactly on them: %d (%d more have no room)" % (tot["seams_ridden"], tot["seams"] - tot["seams_ridden"]))
    if tot["sides"]:
        t.append("low ends of the sides of banks and transitions ridden over: %d (%d more have no room)" % (tot["sides_ridden"], tot["sides"] - tot["sides_ridden"]))
    t.append("runs %d, simulated %.1f hours; of them off the map and not judged: %d" % (res["runs"], tot["ticks"] / 120.0 / 3600.0, tot["outside_runs"]))
    t.append("rolled over a coping and down the wall (drop_in; told, not judged): %d, by the speed he rolled to it: %s" % (sum(drops.values()), ", ".join("%s %d" % kv for kv in drops.items())))
    t.append("runs by rendered frames a second: " + ", ".join("%s %d" % kv for kv in sorted(runs_fps.items())))
    t.append("runs with still hands repeated at 30 fps: %d, of them different: %d" % (tot["same_runs"], tot["same_differ"]))
    if columns:
        t.append("looked straight down every 25 cm over the whole play area: %d places, with nothing below: %d %s" % (columns["n"], columns["empty"], columns["at"] if columns["empty"] else ""))
    if places and (places["extra"] or places["open"]):
        say = lambda q: "%.0f m2 at x %.0f..%.0f z %.0f..%.0f" % (q["m2"], q["from"][0], q["to"][0], q["from"][1], q["to"][1])
        t.append("ground outside the areas of meta.json that can be rolled to: closed off, taken as part of the place: %s; open: %s" % ("; ".join(map(say, places["extra"])) or "none", "; ".join(map(say, places["open"])) or "none"))
    off = [e["fault"].get("began_over_the_ground") for e in full if e["check"] == "off the map"]
    off = [x for x in off if x is not None]
    if off:
        t.append("off the map: of %d examples the lowest began %.2f m over ground that can be rolled to" % (len(off), min(off)))
    if tot["errors"]:
        t.append("errors the engine printed: %d" % tot["errors"])
    t.append("")
    t.append("%-19s %8s %9s   %s" % ("check", "runs", "share", "by fps; worst objects (state)"))
    for c in sorted(res["failed_runs"], key=order):
        n = res["failed_runs"][c]
        tops = [f for f in res["faults"] if f["check"] == c]
        ob = C()
        for f in tops:
            ob["%s (%s)" % (f["object"], f["state"])] += f["n"]
        t.append("%-19s %8d %9s   %s" % (c + (" (note)" if note(c) else ""), n, pct(n, res["runs"]), ", ".join("%s %d" % kv for kv in sorted(by_fps[c].items()))))
        t.append(" " * 40 + "; ".join("%s %d" % kv for kv in ob.most_common(10)))
    for c in ORDER:
        if c not in res["failed_runs"] and not note(c):
            t.append("%-19s %8d" % (c, 0))
    t.append("")
    if full:
        t.append("every one of these in full in reproductions.jsonl (start, speed, inputs by tick); the first of each object:")
        told = set()
        for e in full:
            k = (e["check"], e["object"], e["state"])
            if k in told or len(told) >= 60:
                continue
            told.add(k)
            r, f = e["run"], e["fault"]
            t.append("  %s  %s  %s  tick %d  start %s pos %s vel %s up %s fwd %s seed %d, %s, inputs %s" % (e["check"], e["object"], e["state"], f.get("tick", 0), r["kind"], r["pos"], r["vel"], r["up"], r["fwd"], int(r["seed"]), r.get("mode", ""), json.dumps(r["tape"])[:160]))
        t.append("")
    if worst_apart:
        t.append("furthest drawn apart from where he is (the board's place moves at once, the picture is eased after it), place by place:")
        for e in worst_apart[:10]:
            r = e["run"]
            t.append("  %.3f m  %s  %s%s at (%s)%s, %.1f m/s; start %s pos %s vel %s fwd %s seed %d, %s, inputs %s" % (e["by"], e["object"], e["state"], "" if e["plant"] is None else " (%s, %.2f m apart before)" % ("plant" if e["plant"] else "ride", e["was"] or 0.0), ", ".join(str(round(x, 3)) for x in e["at"]), ", %.0f degrees to the wall (90: straight at it)" % e["deg"] if e["deg"] is not None else "", math.hypot(*e["v"]),
                     r["kind"], r["pos"], r["vel"], r["fwd"], int(r["seed"]), r.get("mode", ""), json.dumps(r["tape"])[:160]))
        t.append("")
    if by:
        # what was driven at, with what was found there and from where
        worst = []
        for thing, cells in by.items():
            runs_ = sum(n for n, _ in cells.values())
            sums = C()
            for _, d in cells.values():
                sums.update({c: m for c, m in d.items() if not note(c)})
            if sums:
                worst.append((min(order(c) for c in sums), -sum(m for c, m in sums.items() if order(c) == min(order(x) for x in sums)), thing, runs_, sums))
        worst.sort()
        t.append("driven at: %d obstacles and other things; nothing judged wrong at %d of them (every one by angle in by_obstacle_and_angle.tsv)" % (len(by), len(by) - len(worst)))
        t.append("by angle, all of them together (degrees off straight on; runs, and what was found, notes left out):")
        for cell, d in sorted(by_angle.items()):
            t.append("  %-28s %8d   %s" % (cell, d["runs"], ", ".join("%s %d" % (c, d[c]) for c in sorted(d, key=order) if c != "runs" and not note(c)) or "nothing"))
        t.append("the worst of them, by what was found and from which angles:")
        for _, _, thing, runs_, sums in worst[:40]:
            say = []
            for c in sorted(sums, key=order):
                at = sorted(((cell, n, d[c]) for cell, (n, d) in by[thing].items() if d[c]), key=lambda q: -q[2])
                say.append("%s %d of %d (%s)" % (c, sums[c], runs_, ", ".join("%s: %d of %d" % (cell, m, n) for cell, n, m in at[:4])))
            t.append("  %-28s %s" % (thing, "; ".join(say)))
        if len(worst) > 40:
            t.append("  ... and %d more" % (len(worst) - 40))
        t.append("")
    t.append("not reached, by reason:")
    for q in res["never_reached"][:14]:
        t.append("  %5d patches %8.1f m2  %s   e.g. %s" % (q["patches"], q["m2"], q["reason"], ", ".join("%s %d" % kv for kv in list(q["objects"].items())[:4])))
    open(os.path.join(out, "surfaces.txt"), "w").write("\n".join(t) + "\n")
    return res, t


# ---- B ----------------------------------------------------------------------------------------------

def hist_q(h, q, lo, step):
    n = sum(h)
    if n == 0:
        return None
    c = 0
    for i, x in enumerate(h):
        c += x
        if c >= q * n:
            return round(lo + (i + 1) * step, 4)


def edges(work, level, sim, out):
    version, files = tagged(work, "edges", level, sim)
    rows = read(files)
    if not rows:
        return None
    rows = list({r["id"]: r for r in rows}.values())
    rows.sort(key=lambda r: r["id"])
    C = collections.Counter
    tries = collections.defaultdict(lambda: [0, 0, 0])
    skips, ends, full = C(), C(), C()
    fails, faults, gfails, lfails = {}, {}, {}, {}
    neg = collections.defaultdict(lambda: [0, 0, 0])
    scan = collections.defaultdict(lambda: [0, 0])
    ground, lip = [0, 0, C()], [0, 0, C()]
    beside = {"n": 0, "by": {}, "pulled": 0, "must": 0, "missed_help": 0, "skips": {}}
    unasked = {"n": 0, "locked": 0}
    verdict = collections.defaultdict(list)
    H = {k: None for k in ("dist_hist", "dy_hist", "deg_hist", "pull_hist")}
    mx = C()
    pts = flo = over_10 = 0
    high = {"locks": 0, "on_bars": 0, "from_10_to_12_cm": 0, "most": 0.0}
    up_off = 0.0
    full_n = full_good = 0
    kinds = collections.defaultdict(lambda: [0, 0, 0, 0])

    def put(store, key, q, where):
        f = store.setdefault(key, {"n": 0, "edges": C(), "examples": []})
        f["n"] += q["n"]
        f["edges"][where] += q["n"]
        f["examples"] += q["examples"][:max(0, 2 - len(f["examples"]))]

    for r in rows:
        where = "%s/%s" % (r["zone"], r["name"])
        for k, v in r["tries"].items():
            for i in range(3):
                tries[k][i] += v[i]
        kd = kinds[r["kind"]]
        kd[0] += 1
        for i in range(3):
            kd[i + 1] += r["tries"]["all"][i]
        for k, n in r["skips"].items():
            skips[k] += n
        for k, n in r["ends"].items():
            ends[k] += n
        for k, q in r["fails"].items():
            put(fails, k, q, where)
        for k, q in r["faults"].items():
            put(faults, k, q, where)
        for k, q in r["ground"]["fails"].items():
            put(gfails, k, q, where)
        for k, q in r["lip"]["fails"].items():
            put(lfails, k, q, where)
        for k, v in r["neg"]["by"].items():
            for i in range(3):
                neg[k][i] += v[i]
        for k, v in r["scan"].items():
            scan[k][0] += v[0]
            scan[k][1] += v[1]
        for k in ("n", "locked"):
            unasked[k] += r.get("unasked", {}).get(k, 0)
        sd = r.get("side", {})
        for k in ("n", "pulled", "must", "missed_help"):
            beside[k] += sd.get(k, 0)
        add_counts(beside["by"], sd.get("by", {}))
        add_counts(beside["skips"], sd.get("skips", {}))
        for g, src in ((ground, r["ground"]), (lip, r["lip"])):
            g[0] += src["n"]
            g[1] += src["locked"]
            for k, n in src["skips"].items():
                g[2][k] += n
        verdict[r["verdict"]].append(r)
        for k in H:
            H[k] = r["lock_stats"][k] if H[k] is None else [a + b for a, b in zip(H[k], r["lock_stats"][k])]
        for k in ("dist_max", "deg_max", "pull_max", "aside_max", "aside_drawn_max"):
            mx[k] = max(mx[k], r["lock_stats"].get(k, 0.0))
        over_10 += r["lock_stats"].get("over_10", 0)
        for k, kk in (("locks", "n"), ("on_bars", "bars"), ("from_10_to_12_cm", "bar_high")):
            high[k] += r["lock_stats"].get(kk, 0)
        high["most"] = round(max(high["most"], r["lock_stats"].get("bar_high_max", 0.0)), 3)
        up_off = max(up_off, r.get("up_off", 0.0))
        pts += r["points"]
        flo += r["floating"]
        full_n += r["full"]["n"]
        full_good += r["full"]["good"]
        for k, n in r["full"]["why"].items():
            full[k] += n
    res = {
        "level": level, "sim": sim, "programs": version, "edges_done": len(rows), "edges": rows[0]["all_edges"], "complete": len(rows) == rows[0]["all_edges"],
        "length_m": round(sum(r["length"] for r in rows), 1), "points": pts, "points_off_collision": flo,
        "floating": [{"id": r["id"], "edge": "%s/%s" % (r["zone"], r["name"]), "points": r["floating"], "of": r["points"], "at": r["float_at"]} for r in rows if r["floating"]],
        "errors": sum(r.get("errors", 0) for r in rows),
        "tries": {k: v for k, v in sorted(tries.items())}, "by_kind": {k: {"edges": v[0], "flights": v[1], "locked": v[2], "on_a_twin": v[3]} for k, v in kinds.items()},
        "verdicts": {k: len(v) for k, v in verdict.items()},
        "never": [{"id": r["id"], "edge": "%s/%s" % (r["zone"], r["name"]), "kind": r["kind"], "length": r["length"], "mid": r["mid"], "flights": r["tries"]["all"][0], "why": {k: q["n"] for k, q in r["fails"].items()}} for r in verdict["never"]],
        "rarely": [{"id": r["id"], "edge": "%s/%s" % (r["zone"], r["name"]), "kind": r["kind"], "length": r["length"], "mid": r["mid"], "flights": r["tries"]["all"][0], "rate": r["rate"], "why": {k: q["n"] for k, q in r["fails"].items()}} for r in verdict["rarely"]],
        "untried": [{"id": r["id"], "edge": "%s/%s" % (r["zone"], r["name"]), "kind": r["kind"], "length": r["length"], "mid": r["mid"], "in_play": r["in_play"], "why": dict(C(r["skips"]).most_common(4))} for r in verdict["untried"]],
        "rate_by_edge": [{"id": r["id"], "edge": "%s/%s" % (r["zone"], r["name"]), "kind": r["kind"], "length": r["length"], "rate": r["rate"], "flights": r["tries"]["all"][0], "verdict": r["verdict"], "ground": [r["ground"]["n"], r["ground"]["locked"]], "lip": [r["lip"]["n"], r["lip"]["locked"]]} for r in rows],
        "lock": {"dist_max": mx["dist_max"], "dist_median": hist_q(H["dist_hist"], 0.5, 0, 0.01), "dist_95": hist_q(H["dist_hist"], 0.95, 0, 0.01), "dist_hist_cm": H["dist_hist"], "dy_hist_cm_from_-20": H["dy_hist"], "deg_max": mx["deg_max"], "deg_95": hist_q(H["deg_hist"], 0.95, 0, 5), "deg_hist_5": H["deg_hist"], "pull_max": mx["pull_max"], "pull_95": hist_q(H["pull_hist"], 0.95, 0, 0.02), "pull_hist_2cm": H["pull_hist"], "aside_max": round(mx["aside_max"], 3), "aside_drawn_max": round(mx["aside_drawn_max"], 3), "middle_over_10_cm": over_10}, "left_before_its_end_m": round(up_off, 2), "bars_from_over_10_cm": high,
        "ends": dict(ends.most_common()), "whole_length": {"n": full_n, "to_the_end_or_out_of_speed": full_good, "ends": dict(full)},
        "skipped_flights": dict(skips.most_common()),
        "fails": sorted(({"why": k, **{**q, "edges": dict(q["edges"].most_common(12))}} for k, q in fails.items()), key=lambda f: -f["n"]),
        "faults": sorted(({"fault": k, **{**q, "edges": dict(q["edges"].most_common(12))}} for k, q in faults.items()), key=lambda f: -f["n"]),
        "beside": {k: {"flights": v[0], "locked": v[1], "on_a_twin": v[2]} for k, v in sorted(neg.items())},
        "scan": {k: {"flights": v[0], "locked": v[1]} for k, v in sorted(scan.items())},
        "without_lock": unasked,
        "from_beside_it": {**beside, "by": {k: {"flights": v[0], "locked": v[1], "on_another": v[2]} for k, v in sorted(beside["by"].items())}},
        "from_the_ground": {"n": ground[0], "locked": ground[1], "skips": dict(ground[2]), "fails": sorted(({"why": k, **{**q, "edges": dict(q["edges"].most_common(8))}} for k, q in gfails.items()), key=lambda f: -f["n"])},
        "up_the_ramp": {"n": lip[0], "locked": lip[1], "skips": dict(lip[2]), "fails": sorted(({"why": k, **{**q, "edges": dict(q["edges"].most_common(8))}} for k, q in lfails.items()), key=lambda f: -f["n"])},
    }
    json.dump(res, open(os.path.join(out, "edges.json"), "w"), indent=1)
    t = []
    A = tries["all"]
    t.append("EDGES  level %s  simulation %s  %d of %d edges%s, %.0f m, %d points, %d of them more than 3 cm from any collision" % (level, sim, len(rows), rows[0]["all_edges"], "" if res["complete"] else "  (NOT COMPLETE)", res["length_m"], pts, flo))
    t.append("flights onto them: %d clear (and %d skipped because something was in the way); locked %d (%s), on another edge in the same place %d" % (A[0], sum(skips.values()), A[1], pct(A[1], A[0]), A[2]))
    t.append("edges: " + ", ".join("%s %d" % (k, res["verdicts"].get(k, 0)) for k in ("good", "sometimes", "rarely", "never", "untried")) + "   (good: 90% of clear flights lock or more; rarely: under 50%)")
    t.append("")
    for k in sorted(tries):
        if k != "all":
            t.append("  %-12s %7d flights  locked %6s" % (k, tries[k][0], pct(tries[k][1] + tries[k][2], tries[k][0])))
    t.append("  by kind: " + "; ".join("%s %d edges %s" % (k, v["edges"], pct(v["locked"] + v["on_a_twin"], v["flights"])) for k, v in res["by_kind"].items()))
    L = res["lock"]
    t.append("lock distance: median %s m, 95%% %s m, most %.3f m; angle 95%% %s, most %.1f; sideways help 95%% %s m, most %.3f m" % (L["dist_median"], L["dist_95"], L["dist_max"], L["deg_95"], L["deg_max"], L["pull_95"], L["pull_max"]))
    t.append("moved to the side in all, beyond its own flight, most: %.3f m, drawn %.3f m (0.12 m is the limit); locks with the board's middle over 0.10 m from the edge (told): %d; left by himself where the ground beside has come up, at most %.2f m before the edge's end" % (L["aside_max"], L["aside_drawn_max"], L["middle_over_10_cm"], res["left_before_its_end_m"]))
    t.append("taken from between 0.10 and 0.12 m over a bar (a truck on it first; told, not judged): %d of %d locks on bars, at most %.3f m" % (high["from_10_to_12_cm"], high["on_bars"], high["most"]))
    t.append("held: " + ", ".join("%s %d" % kv for kv in list(res["ends"].items())[:10]))
    t.append("whole length: %d rides, %d to the end or until the speed was gone; %s" % (full_n, full_good, dict(full)))
    t.append("from the ground (5 m run-up, ollie, LOCK): %d tries, locked %d (%s)" % (ground[0], ground[1], pct(ground[1], ground[0])))
    t.append("coping from the ramp with LOCK held: %d tries, locked %d (%s)" % (lip[0], lip[1], pct(lip[1], lip[0])))
    if unasked["n"]:
        t.append("on to them with no finger on LOCK: %d flights, locked %d" % (unasked["n"], unasked["locked"]))
    t.append("")
    t.append("why clear flights did not lock:")
    for q in res["fails"][:12]:
        t.append("  %6d  %s   e.g. %s" % (q["n"], q["why"], ", ".join("%s %d" % kv for kv in list(q["edges"].items())[:4])))
    t.append("faults:")
    for q in res["faults"][:25]:
        t.append("  %6d  %s   e.g. %s" % (q["n"], q["fault"], ", ".join("%s %d" % kv for kv in list(q["edges"].items())[:4])))
    if not res["faults"]:
        t.append("  none")
    t.append("beside the edge (late: LOCK 0.15 s before; held: from the start of the flight):")
    for k, v in res["beside"].items():
        t.append("  %-10s %6d flights  locked %s" % (k, v["flights"], pct(v["locked"], v["flights"])))
    if res["from_beside_it"]["n"]:
        q = res["from_beside_it"]
        t.append("beside it on the ground, riding along it, a jump (pop: LOCK goes down with the jump; late: 0.2 s after it), so many metres to the side:")
        for when in ("pop", "late"):
            t.append("  %-5s" % when + "  ".join("%s m %s" % (k.split()[1], pct(v["locked"] + v["on_another"], v["flights"])) for k, v in q["by"].items() if k.split()[0] == when))
        t.append("  pulled in from further than a jump or a lean goes: %d; the help that is promised did not come: %d of %d; not tried: %s" % (q["pulled"], q["missed_help"], q["must"], dict(C(q["skips"]).most_common(5))))
    t.append("where locking stops (12 degrees, 6.5 m/s):")
    t.append("  " + "  ".join("%s %s" % (k, pct(v["locked"], v["flights"])) for k, v in res["scan"].items()))
    for k in ("never", "rarely", "untried"):
        if res[k]:
            t.append(k + ":")
            for q in res[k][:40]:
                t.append("  #%d %s %s %.1f m at %s  %s" % (q["id"], q["edge"], q["kind"], q["length"], q["mid"], ", ".join("%s %d" % kv for kv in sorted(q["why"].items(), key=lambda x: -x[1])[:3])))
            if len(res[k]) > 40:
                t.append("  ... and %d more (edges.json)" % (len(res[k]) - 40))
    open(os.path.join(out, "edges.txt"), "w").write("\n".join(t) + "\n")
    return res, t


# ---- C ----------------------------------------------------------------------------------------------

def add_counts(d, e):
    for k, v in e.items():
        if isinstance(v, list):
            old = d.setdefault(k, [0] * len(v))
            for i, x in enumerate(v):
                old[i] += x
        else:
            d[k] = d.get(k, 0) + v


def planned(design):
    """How many lines the design names: the list under its heading "Lines it must support"."""
    n, on = 0, False
    try:
        for l in open(design):
            if l.startswith("#"):
                on = l.lower().startswith("## lines it must support")
            elif on and l.startswith("- "):
                n += 1
    except OSError:
        pass
    return n


def jumps(trick, gap):
    """Is the named gap in the name of the trick (by itself, after what was done over it, before the grind it led to)?"""
    return trick == gap or trick.endswith(", " + gap) or trick.startswith(gap + " to ") or ", %s to " % gap in trick


def lines(work, level, sim, out, named):
    version, files = tagged(work, "finds", level, sim)
    rows = read(files)
    if not rows:
        return None
    C = collections.Counter
    by_how, tries_of, why_of, links, kinds, names, landed, inline = {}, {}, {}, {}, {}, {}, {}, {}
    gap_times, unread = {}, {}
    tries = secs = tick_s = 0
    sure = {"times": 0, "moves": 0, "kept": 0, "by_how": {}}
    for r in rows:
        if r.get("sure"):
            sure["times"] = int(r["sure"])
            add_counts(sure["by_how"], r["by_sure"])
            for k in ("left", "each"):
                if r.get(k):
                    sure[k] = r[k]
            if r.get("hasty"):
                sure["hasty"] = sure.get("hasty", 0) + int(r["hasty"])
        tries += int(r["tries"])
        secs += r["secs"]
        tick_s += r.get("tick_s", 0)
        add_counts(by_how, r["by_how"])
        add_counts(tries_of, r["tries_of"])
        add_counts(kinds, r["kinds"])
        add_counts(names, r["names"])
        add_counts(landed, r["spots_landed"])
        if "gaps" in r:
            add_counts(gap_times, r["gaps"])
        else:
            # (rows from before gaps were counted by their names: the tricks have them in theirs)
            unread = collections.Counter(unread) + collections.Counter(r["names"])
        for k, d in r["why_of"].items():
            add_counts(why_of.setdefault(k, {}), d)
        for k, v in r["links"].items():
            o = links.setdefault(k, [0, 0.0, 99.0, 0.0])
            o[0] += v[0]
            o[1] += v[1]
            o[2] = min(o[2], v[2])
            o[3] = max(o[3], v[3])
    places = json.load(open(os.path.join(work, "places_%s_%s_v%s.json" % (level, sim, version))))
    spots = places["spots"]
    # every sequence of obstacles once, with the shortest way to it
    best = {}
    for f in sorted(glob.glob(os.path.join(work, "lines_%s_%s_v%s_*.json.gz" % (level, sim, version)))):
        d = json.loads(gzip.open(f, "rt").read())
        for l in d["lines"]:
            key = tuple(int(x) for x in l["seq"])
            old = best.get(key)
            times = int(l["times"]) + (old["times"] if old else 0)
            if old is None or l["ticks"] < old["ticks"]:
                best[key] = {**{k: l[k] for k in ("value", "mult", "ticks", "secs", "spawn", "tricks")}, "file": os.path.basename(f), "node": l["node"]}
            best[key]["times"] = times
    for k in best:
        for q in k:
            inline[str(q)] = inline.get(str(q), 0) + 1
    name = lambda q: spots.get(str(q), {}).get("name", str(q))
    by_n = C(len(k) for k in best)
    gaps = [k for k in spots if int(k) >= 10000]
    # (the score pays a gap over an obstacle as that obstacle, and one that is listed for both ways as the first: by the name it is one)
    gap_name = {k: spots[k]["name"][4:] for k in gaps}
    for g in set(gap_name.values()):
        n = sum(v for q, v in unread.items() if jumps(q, g))
        if n:
            gap_times[g] = gap_times.get(g, 0) + n
    for k in gaps:
        landed[k] = max(landed.get(k, 0), gap_times.get(gap_name[k], 0))
        n = sum(1 for v in best.values() if any(jumps(t["name"], gap_name[k]) for t in v["tricks"]))
        if n:
            inline[k] = max(inline.get(k, 0), n)
    once = [k for k in gaps if all(gap_name[j] != gap_name[k] or int(j) >= int(k) for j in gaps)]
    gap_why = lambda k: "; ".join("%s (%d)" % kv for kv in sorted(why_of.get(k, {}).items(), key=lambda x: -x[1])[:3])
    never, alone = [], []
    for k, q in spots.items():
        n = landed.get(k, 0)
        if int(k) >= 10000 and k not in once:
            continue
        same = [j for j in gaps if gap_name[j] == gap_name[k]] if int(k) >= 10000 else [k]
        row = {"spot": int(k), "name": q["name"], "kind": q["kind"], "zone": q["zone"], "ways": sum(sum(spots[j]["ways"].values()) for j in same), "tries": sum(tries_of.get(j, [0, 0, 0, 0])[0] for j in same)}
        if n == 0:
            never.append({**row, "why": gap_why(k) if row["tries"] else ("a way was found, but no try came to it" if row["ways"] else "the program found no way onto it")})
        elif k not in inline:
            alone.append({**row, "landed": n, "why": "landed %d times, never in a line of three" % n})
    never.sort(key=lambda r: (r["ways"] == 0, -r["tries"]))
    # obstacle to obstacle
    out_of = collections.defaultdict(lambda: [0, 0.0, 99.0, 0])      # tries, seconds, fastest, different next
    total_n = fast = 0
    slow_links = []
    for k, v in links.items():
        a, b = k.split(">")
        o = out_of[a]
        o[0] += v[0]
        o[1] += v[1]
        o[2] = min(o[2], v[2])
        o[3] += 1
        total_n += v[0]
        if v[1] / v[0] < 3.0:
            fast += v[0]
    means = sorted((v[1] / v[0], k, v) for k, v in links.items())
    slow = []
    for a, o in out_of.items():
        m = o[1] / o[0]
        if m > 3.0 or o[2] > 2.0:
            slow.append({"spot": int(a), "name": name(a), "mean_s": round(m, 2), "fastest_s": round(o[2], 2), "next": o[3], "n": o[0]})
    slow.sort(key=lambda r: -r["mean_s"])
    nowhere = [{"spot": int(k), "name": name(k), "landed": landed[k]} for k in landed if k not in out_of and landed[k] >= 3]
    few = sorted(({"spot": int(a), "name": name(a), "next": o[3], "n": o[0]} for a, o in out_of.items() if o[3] <= 2), key=lambda r: (r["next"], -r["n"]))
    longest = max(best.items(), key=lambda kv: (len(kv[0]), kv[1]["secs"])) if best else None
    dearest = max(best.items(), key=lambda kv: kv[1]["value"]) if best else None
    tell = lambda kv: None if kv is None else {"obstacles": len(kv[0]), "secs": kv[1]["secs"], "value": kv[1]["value"], "seq": [name(q) for q in kv[0]], "tricks": [t["name"] for t in kv[1]["tricks"]], "file": kv[1]["file"], "node": kv[1]["node"]}
    asked = named + len(gaps)
    res = {
        "level": level, "sim": sim, "programs": version, "rounds": len(rows), "tries": tries, "machine_s": round(secs), "skated_h": round(tick_s / 3600.0, 2),
        "different_lines": len(best), "asked_for": asked, "named_in_the_design": named, "gaps": len(gaps), "more_than_planned": len(best) > asked,
        "by_obstacles": {str(k): v for k, v in sorted(by_n.items())}, "from_a_spawn": sum(1 for v in best.values() if v["spawn"] >= 0),
        "longest": tell(longest), "dearest": tell(dearest), "median_secs": statistics.median(v["secs"] for v in best.values()) if best else 0,
        "by_how": by_how, "kinds": kinds, "tricks": len(names), "gaps_landed": sum(1 for k in once if landed.get(k, 0) > 0), "gap_names": len(once), "gap_times": dict(sorted(gap_times.items(), key=lambda x: -x[1])),
        "obstacles": sum(1 for k in spots if int(k) < 10000), "obstacles_landed": sum(1 for k in spots if int(k) < 10000 and landed.get(k, 0) > 0),
        "never_landed": never, "landed_but_in_no_line": alone,
        "links": len(links), "link_secs": {"times": total_n, "share_under_3": fast / total_n if total_n else 0.0, "median_of_pairs": round(means[len(means) // 2][0], 2) if means else 0},
        "slow_to_leave": slow, "nothing_after": nowhere, "one_or_two_after": few,
    }
    if sure["times"]:
        sure["moves"] = sum(v[0] for v in sure["by_how"].values())
        sure["kept"] = sum(v[1] for v in sure["by_how"].values())
        res["sure"] = sure
    json.dump(res, open(os.path.join(out, "lines.json"), "w"), indent=1)
    with gzip.open(os.path.join(out, "lines.tsv.gz"), "wt") as g:
        g.write("obstacles\tsecs\tvalue\ttimes\tspawn\tsequence\ttricks\tfile\tnode\n")
        for k, v in sorted(best.items(), key=lambda kv: (-len(kv[0]), kv[0])):
            g.write("%d\t%.2f\t%d\t%d\t%d\t%s\t%s\t%s\t%d\n" % (len(k), v["secs"], v["value"], v["times"], v["spawn"], " > ".join(name(q) for q in k), ", ".join(t["name"] for t in v["tricks"]), v["file"], v["node"]))
    with gzip.open(os.path.join(out, "links.tsv.gz"), "wt") as g:
        g.write("from\tto\tn\tmean_s\tfastest_s\tslowest_s\n")
        for m, k, v in means:
            a, b = k.split(">")
            g.write("%s\t%s\t%d\t%.2f\t%.2f\t%.2f\n" % (name(a), name(b), v[0], m, v[2], v[3]))
    t = []
    t.append("LINES  level %s  simulation %s  programs %s: %d rounds, %d tries, %.1f hours of skating" % (level, sim, version, len(rows), tries, tick_s / 3600.0))
    if sure["times"]:
        n = sure["times"]
        also = ""
        if sure.get("each"):
            also += ", and with every press alone %.2f s too early and too late," % (sure["each"] / 120.0)
        t.append("only moves that also land %d times out of %d with their own presses moved by up to 0.1 s%s are kept: %d of %d (%s)" % (n, n, also, sure["kept"], sure["moves"], ", ".join("%s %d of %d" % (k, v[1], v[0]) for k, v in sorted(sure["by_how"].items(), key=lambda x: -x[1][0]))))
        if sure.get("left"):
            t.append("  and nothing is counted with less than %.1f s left of the line's time: %d moves came too late for that" % (sure["left"], sure.get("hasty", 0)))
    t.append("different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): %d" % len(best))
    t.append("  planned: %d (%d named in the design and %d gaps): %s" % (asked, named, len(gaps), "MORE than planned" if res["more_than_planned"] else "NOT more than planned"))
    t.append("  by number of obstacles: " + ", ".join("%s: %d" % kv for kv in res["by_obstacles"].items()))
    t.append("  %d begin at a spawn, %d on a run-up; median length %.1f s" % (res["from_a_spawn"], len(best) - res["from_a_spawn"], res["median_secs"]))
    if longest:
        q = res["longest"]
        t.append("  longest: %d obstacles in %.1f s, worth %d: %s" % (q["obstacles"], q["secs"], q["value"], " > ".join(q["seq"])))
        q = res["dearest"]
        t.append("  worth most: %d (%d obstacles, %.1f s): %s" % (q["value"], q["obstacles"], q["secs"], " > ".join(q["seq"])))
    t.append("obstacles landed: %d of %d; gaps landed: %d of %d (by name); different tricks: %d" % (res["obstacles_landed"], res["obstacles"], res["gaps_landed"], len(once), len(names)))
    t.append("moves tried and landed: " + ", ".join("%s %d of %d" % (k, v[1], v[0]) for k, v in sorted(by_how.items(), key=lambda x: -x[1][0])))
    t.append("")
    t.append("never landed (%d):" % len(never))
    for q in never:
        t.append("  %-34s %-8s ways %3d tries %4d  %s" % (q["name"][:34], q["kind"], q["ways"], q["tries"], q["why"][:150]))
    if alone:
        t.append("landed, but in no line of three (%d):" % len(alone))
        for q in alone:
            t.append("  %-34s %-8s landed %4d" % (q["name"][:34], q["kind"], q["landed"]))
    t.append("")
    t.append("from obstacle to obstacle: %d different pairs, %d times; %.1f%% of the times on pairs that take under 3 s on the average; median pair %.2f s" % (len(links), total_n, 100 * res["link_secs"]["share_under_3"], res["link_secs"]["median_of_pairs"]))
    t.append("slow to leave (mean over 3 s, or never under 2 s): %d" % len(slow))
    for q in slow[:20]:
        t.append("  %-34s mean %.1f s, fastest %.1f s, %d different next, %d times" % (q["name"][:34], q["mean_s"], q["fastest_s"], q["next"], q["n"]))
    if nowhere:
        t.append("landed three times or more, and nothing ever came after: " + ", ".join("%s (%d)" % (q["name"], q["landed"]) for q in nowhere[:20]))
    if few:
        t.append("only one or two different next ones: " + ", ".join("%s (%d next, %d times)" % (q["name"], q["next"], q["n"]) for q in few[:20]))
    open(os.path.join(out, "lines.txt"), "w").write("\n".join(t) + "\n")
    return res, t


HANDS = ("plain", "steered", "sight")


def worst_lines(rows, n=10):
    """The lines that land least often (by place, then by the clock), with what went wrong first in their plays, most often first."""
    out = []
    share = lambda q: q[0] / q[1] if q else 0.0
    for r in sorted((r for r in rows if r.get("first_sight") is not None), key=lambda r: (share(r["line_sight"]), share(r.get("line_steered")), r["i"]))[:n]:
        q = {"key": r["key"], "sight": r["line_sight"], "steered": r.get("line_steered", [0, 0]), "first": []}
        by = collections.defaultdict(list)
        for x in r["first_sight"]:
            by[tuple(x[:3])].append(x)
        for (trick, state, what), xs in sorted(by.items(), key=lambda x: (-len(x[1]), x[0]))[:3]:
            f = {"trick": r["names"][trick] if trick < len(r["names"]) else "", "no": trick + 1, "of": r["tricks"], "state": state, "what": what, "n": len(xs), "tick": statistics.median(x[3] for x in xs)}
            q["first"].append(f)
        out.append(q)
    return out


def first_wrong(rows):
    """What went wrong first in the plays that did not land, over all lines: by the kind of trick that was due, the state and what."""
    by = {}
    for r in rows:
        for x in r.get("first_sight") or []:
            kind = r["kinds"][x[0]] if x[0] < len(r["kinds"]) else (r["kinds"][-1] if r["kinds"] else "")
            q = by.setdefault((kind, x[1], x[2]), {"kind": kind, "state": x[1], "what": x[2], "n": 0, "keys": set(), "key": r["key"], "play": x[4] if len(x) > 4 else None, "tricks": collections.Counter()})
            q["n"] += 1
            q["keys"].add(r["key"])
            q["tricks"][r["names"][x[0]] if x[0] < len(r["names"]) else ""] += 1
    out = sorted(by.values(), key=lambda q: -q["n"])
    for q in out:
        q["lines"] = len(q.pop("keys"))
        q["tricks"] = q["tricks"].most_common(3)
    return out


TIGHT = 0.5     # seconds


def closed(rows):
    """The plays in which the line closed first: how many had everything before as on the tape (he was only later), and in how
    many of those the tape itself had next to nothing left of the line; what came before it in the others."""
    out = {"n": 0, "slow": 0, "tight": 0, "after": {}, "slow_at": None}
    for r in rows:
        for x in r.get("first_sight") or []:
            if len(x) < 7 or x[2] != "the line closed":
                continue
            out["n"] += 1
            if x[5] >= x[0] or x[6] in ("the line closed", "nothing more landed"):
                out["slow"] += 1
                out["slow_at"] = out["slow_at"] or {"key": r["key"], "play": x[4]}
                left = r.get("left") or []
                out["tight"] += int(x[5] < len(left) and left[x[5]] < TIGHT)
            else:
                q = out["after"].setdefault(x[6], {"what": x[6], "n": 0, "key": r["key"], "play": x[4]})
                q["n"] += 1
    out["after"] = sorted(out["after"].values(), key=lambda q: -q["n"])
    return out if out["n"] else None


def waits(rows):
    """How little the lines have left of their patience between two tricks, with nothing moved."""
    v = [x for r in rows for x in (r.get("left") or [])[1:] if x < 8]
    return {"waits": len(v), **{"under_%.1f" % s: sum(1 for x in v if x < s) for s in (0.3, 0.5, 1.0)}} if v else None


def picked(q):
    """How the lines of a set (or of a search) were chosen, in words."""
    if not q or not (q.get("sure") or q.get("times")):
        return ""
    s = "only moves that land %d of %d with their own presses moved by up to 0.1 s" % (2 * (q.get("sure") or q["times"],))
    if q.get("each"):
        s += ", and with every press alone %.2f s too early and too late" % (q["each"] / 120.0)
    if q.get("left"):
        s += ", and %.1f s of the line's time left" % q["left"]
    return s


def mostly_of(j):
    return ", ".join("%d of %d (%.0f%%) by %s" % (a, b, math.floor(100.0 * a / max(1, b) + 0.5), how) for (a, b), how in ((j["lines_that_land_mostly"], "place"), (j["lines_that_land_mostly_by_the_clock"], "the clock")))


def jitter(work, level, sim, out):
    version, files = tagged(work, "jitter", level, sim)
    rows = list({r["key"]: r for r in read(files)}.values())
    if not rows:
        return None
    again = collections.Counter("dropped" if r["again"] == "" else r["again"] for r in rows if "again" in r)
    chosen = next((r["of"] for r in rows if r.get("of")), None)
    gone = [r for r in rows if r.get("again", "x") == ""]
    rows = [r for r in rows if r.get("again", "x") != ""]
    n = len(rows)
    if not n:
        return None
    # what no longer lands unmoved is one of the set all the same: it lands in none of its plays
    whole = n + len(gone)
    none = [0.0] * len(gone)
    tot = collections.Counter()
    kinds, broke, whys, breaks = {}, {}, {}, {}
    shift = {}
    still = {}
    each = {m: [] for m in HANDS}
    bylen = collections.defaultdict(lambda: [0, 0])
    wins = {}
    pr = {"n": 0, "whys": {}, "breaks": {}, "kinds": {}, "tot": collections.Counter(), "shift": {}, "mostly": 0}
    mostly = 0
    pr_each = []
    pr_clock = []
    pr_wins = {}
    plays = sorted({r["line_sight"][1] for r in rows})

    def add(t, r):
        for k in r:
            for m in HANDS:
                if k in ("random_" + m, "line_" + m, "tricks_" + m):
                    t[k] += r[k][0]
                    t[k + "_n"] += r[k][1]

    def add_shift(d, r):
        for k, v in r["shift"].items():
            for m, x in v.items():
                s = d.setdefault(k, {}).setdefault(m, [0, 0, 0])
                s[0] += x[0]
                s[1] += x[1]
                s[2] += 1

    bars = {"locks_on_bars": 0, "from_10_to_12_cm": 0, "most": 0.0}
    for r in rows:
        b = r.get("bars", [0, 0, 0.0])
        bars["locks_on_bars"] += b[0]
        bars["from_10_to_12_cm"] += b[1]
        bars["most"] = round(max(bars["most"], b[2]), 3)
    for r in rows:
        add(tot, r)
        add_shift(shift, r)
        tot["exact"] += int(r["exact"])
        add_counts(kinds, r["fragile"])
        add_counts(broke, r["broke_on"])
        add_counts(whys, r["whys"])
        add_counts(breaks, r["breaks"])
        mostly += int(2 * r["line_sight"][0] > r["line_sight"][1])
        for m in HANDS:
            if "line_" + m in r:
                each[m].append(r["line_" + m][0] / r["line_" + m][1])
        for m, v in r.get("still", {}).items():
            q = still.setdefault(m, [0, 0])
            q[0] += v
            q[1] += 1
        b = bylen[r["tricks"]]
        b[0] += r["line_sight"][0]
        b[1] += r["line_sight"][1]
        p = r.get("practised")
        for k, v in r.get("windows", {}).items():
            w = wins.setdefault(k, {"n": 0, "same": {}, "up": {}, "why": {}})
            w["n"] += v["n"]
            for a in ("same", "up", "why"):
                add_counts(w[a], v[a])
        if not p:
            continue
        pr["n"] += 1
        pr_each.append(p["line_sight"][0] / p["line_sight"][1])
        add(pr["tot"], p)
        add_shift(pr["shift"], p)
        add_counts(pr["kinds"], p["fragile"])
        add_counts(pr["whys"], p["whys"])
        add_counts(pr["breaks"], p["breaks"])
        pr["mostly"] += int(2 * p["line_sight"][0] > p["line_sight"][1])
        pr["tot"]["half"] += p["half"][0]
        pr["tot"]["half_n"] += p["half"][1]
        if "line_steered" in p:
            pr_clock.append(p["line_steered"][0] / p["line_steered"][1])
        # (the windows of a line as it was found are told when there are any; else those of the practised one)
        for k, v in p["windows"].items():
            for ws in ([pr_wins] if "windows" in r else [pr_wins, wins]):
                w = ws.setdefault(k, {"n": 0, "same": {}, "up": {}, "why": {}})
                w["n"] += v["n"]
                for a in ("same", "up", "why"):
                    add_counts(w[a], v[a])
    sh = lambda t, k: t[k] / max(1, t[k + "_n"])
    per = statistics.median(r["line_sight"][1] for r in rows)
    all_of = lambda t, k: t[k] / max(1, t[k + "_n"] + (per * len(gone) if t[k + "_n"] else 0))
    shares = lambda d: dict(sorted(({k: {"times": v[0], "landed": v[1], "share": v[1] / v[0]} for k, v in d.items() if v[0]}).items(), key=lambda kv: kv[1]["share"]))
    shifts = lambda d: {k: {m: {"same": x[0] / x[2], "line": x[1] / x[2]} for m, x in v.items()} for k, v in sorted(d.items(), key=lambda kv: float(kv[0]))}
    ranked = lambda d, m=30: dict(sorted(d.items(), key=lambda kv: -kv[1])[:m])
    for ws in (wins, pr_wins):
        for w in ws.values():
            for a in ("same", "up"):
                w[a] = {d: w[a][d] / w["n"] for d in sorted(w[a], key=int)}
            w["why"] = ranked(w["why"], 5)
    far = lambda w: sum(w["up"].get(d, 1.0) for d in ("-12", "12")) / 2.0
    wins = dict(sorted(wins.items(), key=lambda kv: far(kv[1])))
    pr_wins = dict(sorted(pr_wins.items(), key=lambda kv: far(kv[1])))
    # (a practised line whose tricks have no names of their own is told by those of the line as it was found)
    hands = [dict(p, key=r["key"], i=r["i"], names=p.get("names") or r["names"], kinds=p.get("kinds") or r["kinds"]) for r in rows for p in [r.get("practised")] if p and p.get("first_sight") is not None]
    res = {
        "level": level, "sim": sim, "programs": version, "lines": n, "covering_every_obstacle": sum(1 for r in rows if r["cover"]), "replayed_exactly": tot["exact"],
        "same": {m: sh(tot, "random_" + m) for m in HANDS}, "line": {m: all_of(tot, "line_" + m) for m in HANDS}, "tricks_in_order": {m: sh(tot, "tricks_" + m) for m in HANDS},
        "worst": worst_lines(rows), "first_wrong": first_wrong(rows), "closed": closed(rows), "left": waits(rows),
        "set": whole, "chosen": chosen, "median_line": {m: statistics.median(v + none) for m, v in each.items() if v}, "again": dict(again), "dropped": [{"key": r["key"], "why": r["why"]} for r in gone], "still": still,
        "lines_that_land_mostly": [mostly, whole], "lines_that_land_mostly_by_the_clock": [sum(1 for x in each["steered"] if x > 0.5), len(each["steered"]) + len(gone)], "shift": shifts(shift), "kinds": shares(kinds), "broke_on": ranked(broke), "whys": ranked(whys), "breaks": ranked(breaks),
        "by_tricks_in_line": {str(k): round(v[0] / v[1], 3) for k, v in sorted(bylen.items())}, "windows": wins,
        "practised": {"lines": pr["n"], "same": sh(pr["tot"], "random_sight"), "line": all_of(pr["tot"], "line_sight"), "line_at_half": sh(pr["tot"], "half"), "lines_that_land_mostly": [pr["mostly"], pr["n"] + len(gone)], "median_line": statistics.median(pr_each + none),
                      "kinds": shares(pr["kinds"]), "shift": shifts(pr["shift"]), "whys": ranked(pr["whys"]), "breaks": ranked(pr["breaks"]), "windows": pr_wins,
                      "by_the_clock": {"median_line": statistics.median(pr_clock + none), "lines_that_land_mostly": [sum(1 for x in pr_clock if x > 0.5), len(pr_clock) + len(gone)]} if pr_clock else None,
                      "worst": worst_lines(hands), "first_wrong": first_wrong(hands)} if pr["n"] else None,
    }
    json.dump(res, open(os.path.join(out, "jitter.json"), "w"), indent=1)
    P = lambda x: "%.1f%%" % (100 * x)
    t = []
    M = res["median_line"]
    three = lambda d: ", ".join("%s %s" % (P(d[m]), {"sight": "by place (hands that press when they get there)", "steered": "by the clock, steering and balance corrected", "plain": "as on the tape"}[m]) for m in reversed(HANDS) if any(("line_" + m) in r for r in rows))
    short = lambda d: ", ".join(P(d[m]) for m in reversed(HANDS) if any(("line_" + m) in r for r in rows))
    t.append("JITTER  %d lines (%d of them cover every obstacle that is in one), as they are on their tapes: %d" % (n, res["covering_every_obstacle"], tot["exact"]))
    if again:
        t.append("a fixed set of %d lines%s skated again: %s" % (whole, " (chosen: %s)" % picked(chosen) if picked(chosen) else "", ", ".join("%s %d" % (k, again[k]) for k in ("by tape", "by place", "by plan", "dropped") if again[k])))
        if gone:
            t.append("  the %d that no longer land unmoved count as not landed in what follows; what is told of tricks and windows is of the other %d" % (len(gone), n))
    if still:
        t.append("with nothing moved the line lands: " + ", ".join("%s %d of %d" % ({"sight": "by place", "steered": "by the clock"}.get(m, m), v[0], v[1]) for m, v in sorted(still.items())))
    t.append("every press and release moved by up to 0.1 s on its own, %s times a line; the line lands = nobody falls or stumbles, all its obstacles in one line" % " or ".join(str(x) for x in plays))
    t.append("  the middle line lands in " + three(M))
    t.append("  of all plays: " + short(res["line"]) + "; lines that land in more than half of their plays: " + mostly_of(res))
    t.append("  the same tricks by the same names: %s; tricks landed in order before the first that was not: %s" % (short(res["same"]), short(res["tricks_in_order"])))
    if res["shift"]:
        t.append("everything shifted together, the line lands: " + "; ".join("%s s: %s" % (k, ", ".join(P(v[m]["line"]) for m in reversed(HANDS) if m in v)) for k, v in res["shift"].items()))
    if pr["n"]:
        q = res["practised"]
        t.append("the same %d lines practised (every press moved to the middle of its window first), by place: the middle line lands in %s, of all plays %s, %d of %d lines in more than half of their plays; same tricks %s%s%s" % (
            pr["n"], P(q["median_line"]), P(q["line"]), *q["lines_that_land_mostly"], P(q["same"]), "; at up to 0.05 s the line lands in %s" % P(q["line_at_half"]) if pr["tot"]["half_n"] else "",
            "; by the clock: the middle line %s, %d of %d in more than half" % (P(q["by_the_clock"]["median_line"]), *q["by_the_clock"]["lines_that_land_mostly"]) if q["by_the_clock"] else ""))
    if res["worst"]:
        t.append("the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):")
        for q in res["worst"]:
            t.append("  %-28s %d of %d by place, %d of %d by the clock" % (q["key"][:28], q["sight"][0], q["sight"][1], q["steered"][0], q["steered"][1]))
            for f in q["first"]:
                t.append("      %2d times  tick %5d  %-5s  %s   (%s, trick %d of %d)" % (f["n"], f["tick"], f["state"], f["what"], f["trick"], f["no"], f["of"]))
    for title, fw in (("as they are", res["first_wrong"]), ("practised", (res["practised"] or {}).get("first_wrong") or [])):
        if fw:
            t.append("what went wrong first in the plays that did not land, over all lines %s (by place; kind of trick that was due, where he was, what; a play to look at):" % title)
            for q in fw[:16]:
                t.append("  %4d times in %2d lines  %-30s %-5s  %s   e.g. --key \"%s\"%s (%s)" % (q["n"], q["lines"], q["kind"], q["state"], q["what"], q["key"], "" if q["play"] is None else " --play %d" % q["play"], ", ".join("%s %d" % tuple(x) for x in q["tricks"])))
    if res["closed"]:
        q = res["closed"]
        t.append("the line closed first in %d plays: in %d of them everything before was as on the tape (%d where the tape itself had less than %.1f s left%s); in the others something else had come first: %s" % (
            q["n"], q["slow"], q["tight"], TIGHT, "; e.g. --key \"%s\" --play %d" % (q["slow_at"]["key"], q["slow_at"]["play"]) if q["slow_at"] else "",
            ", ".join("%s %d (e.g. --key \"%s\" --play %d)" % (x["what"], x["n"], x["key"], x["play"]) for x in q["after"][:8]) or "nothing"))
    if res["left"]:
        q = res["left"]
        t.append("how near the lines are to closing as they are on their tapes: of %d waits between two tricks (rolling) the line has less than 0.3 s left in %d, less than 0.5 s in %d, less than 1.0 s in %d" % (q["waits"], q["under_0.3"], q["under_0.5"], q["under_1.0"]))
    res["bars_from_over_10_cm"] = bars
    t.append("on bars: %d locks in the shaken plays, %d of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most %.3f m" % (bars["locks_on_bars"], bars["from_10_to_12_cm"], bars["most"]))
    t.append("what ended the line (by sight): " + ", ".join("%s %d" % kv for kv in list(res["breaks"].items())[:14]))
    t.append("what came instead of the first trick that was not the same: " + ", ".join("%s %d" % kv for kv in list(res["whys"].items())[:14]))
    t.append("most fragile first (by sight, share of the times the trick was landed when all before it was):")
    for k, v in res["kinds"].items():
        t.append("  %-28s %5.1f%%  of %d" % (k, 100 * v["share"], v["times"]))
    if wins:
        t.append("windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong")
        for k, w in wins.items():
            if w["n"] >= 8 or far(w) < 0.8:
                t.append("  %-14s before %-28s %4d   %s   same %s   %s" % (*k.split("|"), w["n"], " ".join("%3.0f%%" % (100 * w["up"].get(d, 0)) for d in ("-12", "-6", "6", "12")), " ".join("%3.0f%%" % (100 * w["same"].get(d, 0)) for d in ("-12", "-6", "6", "12")), ", ".join("%s %d" % kv for kv in list(w["why"].items())[:3])))
    t.append("broke on: " + ", ".join("%s %d" % kv for kv in list(res["broke_on"].items())[:12]))
    open(os.path.join(out, "jitter.txt"), "w").write("\n".join(t) + "\n")
    return res, t


# ---- D ----------------------------------------------------------------------------------------------

# whoever skates round the place: not one or two things again and again (and who jumps anywhere near a thing is a player with poor timing)
POOR = ("poor timing", "poor timing, flicking")
SKATES = ("varied", "line bot", "stumble to bank")
STUMBLE_RUNS, STUMBLES = 8, 3      # runs, and stumbles in the middle one, before anything is said about stumbling on purpose


# What each kind of bot can do (lib/bots.gd): are its presses timed, does it go for anything, how often does it miss.  The level: 0 nothing is gone for and
# nothing is timed (held, tapped or mashed); 1 it goes for things and keeps its balance, and presses somewhere near them; 2 one kind of thing, timed, tried
# until it comes off (five tries); 3 it looks ahead and takes the best of eight ways that come off.  "low", little skill: levels 0 and 1, and who knows but one
# flick and one grind (or hops and nothing else), however well he goes about.
PLANS = "tries eight ways, looks one move further and keeps the best that came off"
SKILLS = [
    (("varied",), 3, PLANS + ", misses 8 in 100 (those that never miss are told apart)"),
    (("line bot",), 3, "plays a line that the search has found, then skates on like the varied one"),
    (("stumble to bank",), 3, PLANS + ", never misses, ends its lines by a stumble"),
    (("one obstacle, everything", "two obstacles, everything", "three obstacles, everything", "within 12 m"), 3, PLANS + ", never misses, everything it can do, but only there"),
    (("linker",), 3, PLANS + " (misses 8 in 100), but one flick and one grind, one of them a place, and a wheel lifted between"),
    (("seeker",), 3, PLANS + " (misses 8 in 100), but plain hops and nothing else"),
    (("poor timing",), 1, "steers at things and keeps its balance, crouches near one and lets go somewhere there: no timing"),
    (("poor timing, flicking",), 1, "as poor timing (no timing), and a random flick in every air"),
    (("POP held, at things", "POP and LOCK held, at things"), 1, "POP held down, steers at things: no timing"),
    (("POP and LOCK held, at things, flicking",), 1, "POP and LOCK held down, steers at things: no timing; a random flick in every air of its own"),
    (("LOCK along an edge", "LOCK along an edge, hopping"), 1, "rides along an edge with LOCK held: no timing"),
    (("pump",), 1, "goes up and down a ramp, crouched: no timing"),
    (("LOCK up a bank beside a wall",), 1, "goes up slopes that have a wall beside them with LOCK held: no timing"),
    (("POP never let go", "POP held", "POP and LOCK held", "POP and LOCK held, flicking"), 0, "POP held down, steers about at random"),
    (("mash", "mash fast", "mash pop and flip", "mash with LOCK held", "mash turns and grabs", "mash slowly"), 0, "random buttons, goes for nothing"),
    (("taps and a flick", "taps of LOCK", "taps of turns"), 0, "PUSH held, taps at a beat, steers at random (every other run at things)"),
    (("stand", "idle", "LOCK held"), 0, "does nothing (LOCK held: that and rolling)"),
    (("horn",), 2, "trained hands, one thing timed at the end of the clock"),
    (("fall on purpose",), 2, "trained hands, flicks on plain ground, and falls on purpose"),
    (("ollies", "flips", "all flips", "spins", "nollies", "switch flips", "reverts", "slides", "manuals", "nose manuals", "long manual", "flatland", "bad landings", "flip and revert", "flips and turns, slowly"), 2, "trained hands on plain ground, tried until it comes off"),
    (("one edge", "one edge, one grind", "one edge, short", "relock", "slappies", "tiny grinds", "one quarter, airs", "one quarter, tricks", "one quarter, stalls", "two ramps", "two ramps, reverts and manuals", "wallrides", "one gap", "one bank", "one pad, manuals", "over one thing", "hops over one thing", "one block, on and off", "tiny pops"), 2, "trained hands, one kind of thing, tried until it comes off"),
]
FEW = ("linker", "seeker")       # good at going about, and few tricks


def skill_of(bot):
    """(what it can do, level, is it of little skill)"""
    for names, level, words in SKILLS:
        if bot in names:
            return words, level, level <= 1 or bot in FEW
    return "bred: what breeding found", None, False


def bots(work, level, sim, out):
    version, files = tagged(work, "bots", level, sim)
    rows = list({r["key"]: r for r in read(files)}.values())
    ever, efiles = tagged(work, "evolve", level, sim)
    if not rows:
        return None
    by = collections.defaultdict(list)
    for r in rows:
        by[r["bot"]].append(r)
    # somebody who skates round: for each way to bank, the middle run; the best of these is a good run
    vs = [r for r in by.get("varied", []) if r["skill"] < 0.99]
    banks = collections.defaultdict(list)
    for r in vs:
        banks[int(r["bank"])].append(r["total"])
    per_bank = {str(b): {"runs": len(x), "median": statistics.median_low(x), "best": max(x)} for b, x in sorted(banks.items())}
    good = max((q["median"] for q in per_bank.values()), default=0)
    sure = [r["total"] for r in by.get("varied", []) if r["skill"] >= 0.99]
    # the best lines of the search, each played as it was found and the rest of the run skated on
    lb = [r["total"] for r in by.get("line bot", [])]
    line_bot = {"runs": len(lb), "median": statistics.median_low(lb) if lb else 0, "best": max(lb) if lb else 0, "best_line": max((r["line"]["value"] for r in by.get("line bot", [])), default=0)}
    table = []
    for b, rs in by.items():
        if b in SKATES:
            continue
        place = collections.defaultdict(list)
        for r in rs:
            place[(r["key"].split("|")[1], r["at"])].append(r)
        top = max(place.values(), key=lambda x: statistics.median_low([r["total"] for r in x]))
        m = statistics.median_low([r["total"] for r in top])
        one = min(top, key=lambda r: abs(r["total"] - m))
        table.append({"bot": b, "kind": "scripted", "total": m, "best_single": max(r["total"] for r in rs), "median_all": statistics.median_low([r["total"] for r in rs]), "runs": len(rs), "places": len(place), "where": one["at"], "share": m / good if good else 0.0,
                      "tricks": one["tricks"], "names": one["names"], "kinds_90": one["kinds_90"], "by_name": one["by_name"], "spots": one["spots"], "radius": one["radius"], "falls": one["falls"], "best_mult": one["best_mult"], "fix": one.get("fix", "")})
    for r in read(efiles):
        for q in r["best"]:
            m = statistics.median_low(q["totals"])
            table.append({"bot": q["way"], "kind": "bred", "total": m, "best_single": max(q["totals"]), "median_all": m, "runs": len(q["totals"]), "places": 1, "where": "", "share": m / good if good else 0.0, "tricks": None, "names": None, "kinds_90": q["kinds_90"],
                          "by_name": q["by_name"], "spots": q["spots"], "radius": q["radius"], "falls": q["falls"], "best_mult": None, "fix": ""})
    table.sort(key=lambda r: -r["total"])
    for r in table:
        r["share_of_lines"] = r["total"] / line_bot["median"] if line_bot["median"] else 0.0
        r["skill"], r["level"], r["low"] = skill_of(r["bot"]) if r["kind"] == "scripted" else ("bred: what breeding found", None, False)
    exploits = [r for r in table if r["share"] >= 0.40]
    # every kind: its best run, the run a tenth of them are better than, the middle one; and its dearest single line
    kinds = []
    for b, rs in list(by.items()) + [("bred", [])]:
        t = sorted((r["total"] for r in rs), reverse=True)
        if not t:
            continue
        with_line = [r for r in rs if r.get("best")]
        dear = max(with_line, key=lambda r: r["best"]["value"]) if with_line else None
        kinds.append({"bot": b, "runs": len(t), "best": t[0], "tenth": t[len(t) // 10], "middle": t[len(t) // 2], "falls": statistics.mean(r["falls"] for r in rs), "tricks": statistics.mean(r["tricks"] for r in rs), "line": dict(dear["best"], key=dear["key"], at=dear["at"]) if dear else None})
    for r in read(efiles):
        for q in r["best"]:
            t = sorted(q["totals"], reverse=True)
            kinds.append({"bot": q["way"], "bred": True, "runs": len(t), "best": t[0], "tenth": t[len(t) // 10], "middle": t[len(t) // 2], "falls": q["falls"], "tricks": None, "line": dict(q["line"], key=r["key"], at="") if q.get("line") else None})
    ref = line_bot["median"] or good
    for q in kinds:
        for c in ("best", "tenth", "middle"):
            q[c + "_of_lines"] = q[c] / ref if ref else 0.0
    kinds.sort(key=lambda q: -q["best"])
    over = {c: [q["bot"] for q in kinds if q["bot"] not in SKATES and q[c + "_of_lines"] >= 0.40] for c in ("best", "tenth", "middle")}
    # who ends his lines with a stumble on purpose, beside who rolls on; he never misses
    st = [r for r in by.get("stumble to bank", [])]
    ref_v = statistics.median_low(sure) if sure else good
    stumbling = {"runs": len(st), "median": statistics.median_low([r["total"] for r in st]) if st else 0, "best": max((r["total"] for r in st), default=0), "varied": ref_v, "stumbles": statistics.median_low([r["stumbles"] for r in st]) if st else 0}
    # (three runs with one stumble each say nothing about stumbling: the middle of them is luck)
    stumbling["pays"] = stumbling["median"] > 1.1 * ref_v if stumbling["runs"] >= STUMBLE_RUNS and stumbling["stumbles"] >= STUMBLES else None
    allv = [r["total"] for r in vs]
    varied_all = {"runs": len(allv), "middle": statistics.median_low(allv) if allv else 0}
    # who can do little, over all the places it was tried at, beside the one who skates round
    low_skill = []
    for b, rs in by.items():
        if b in SKATES or not skill_of(b)[2]:
            continue
        m = statistics.median_low([r["total"] for r in rs])
        low_skill.append({"bot": b, "runs": len(rs), "places": len({(r["key"].split("|")[1], r["at"]) for r in rs}), "middle": m, "share": m / varied_all["middle"] if varied_all["middle"] else 0.0})
    low_skill.sort(key=lambda q: -q["middle"])
    least = min(((len(rs), b) for b, rs in by.items() if b not in SKATES), default=(0, ""), key=lambda x: x[0])
    poor = {}
    for b in POOR:
        x = [r["total"] for r in by.get(b, [])]
        if x:
            m = statistics.median_low(x)
            poor[b] = {"runs": len(x), "middle": m, "best": max(x), "share": m / good if good else 0.0}
    # and whatever pays more than the best line of the search does, in one line or in a whole run
    honest = line_bot["best_line"]
    over_best = {"value": honest, "lines": [{"bot": q["bot"], "value": q["line"]["value"], "key": q["line"]["key"], "at": q["line"]["at"]} for q in kinds if honest and q["bot"] not in SKATES and q["line"] and q["line"]["value"] > honest],
                 "runs": [{"bot": q["bot"], "total": q["best"]} for q in kinds if honest and q["bot"] not in SKATES and q["best"] > honest]}
    horn = max(rows, key=lambda r: r["after_horn"])
    far = max(rows, key=lambda r: r["fall_far"][0])
    fast = max(rows, key=lambda r: r["top_speed"])
    never = [r["key"] for r in rows if not r["over"]]
    energy = max(rows, key=lambda r: r.get("top_e", -1e9))
    away = [{"key": r["key"], "quarters_of_a_second": r["away"], "first_at": r["away_at"]} for r in rows if r.get("away", 0) > 0]
    wet = [{"key": r["key"], "quarters_of_a_second": r["wet"]} for r in rows if r.get("wet", 0) > 0]
    fell = max(rows, key=lambda r: r["falls"])
    bad_up = [{"key": r["key"], "times": r["bad_up"][0], "first_at": r["bad_up"][1]} for r in rows if r.get("bad_up", [0])[0] > 0]
    res = {
        "level": level, "sim": sim, "programs": version, "runs": len(rows), "good": good, "varied_by_bank": per_bank, "varied_never_misses": {"runs": len(sure), "median": statistics.median_low(sure) if sure else 0, "best": max(sure) if sure else 0},
        "line_bot": line_bot, "left_the_map": away, "stood_up_badly": bad_up, "in_the_water": wet, "fell_most": {"falls": fell["falls"], "key": fell["key"]},  "most_energy": {"m": energy.get("top_e"), "bot": energy["bot"]}, "bots": table, "kinds": kinds, "over_40_of_lines": over, "exploits": exploits, "varied_all": varied_all, "fewest": {"runs": least[0], "bot": least[1]}, "poor_timing": poor, "low_skill": low_skill, "stumbling": stumbling, "over_the_best_line": over_best, "bred_runs": sum(r["runs"] for r in read(efiles)),
        "most_after_horn": {"points": horn["after_horn"], "bot": horn["bot"], "at": horn["at"]}, "furthest_fall": {"m": far["fall_far"][0], "bot": far["bot"]}, "top_speed": {"m_s": fast["top_speed"], "bot": fast["bot"]}, "runs_that_did_not_end": never,
    }
    json.dump(res, open(os.path.join(out, "bots.json"), "w"), indent=1)
    t = []
    t.append("CHEAP SCORES  level %s  simulation %s  programs %s: %d whole runs of two minutes, and %d bred ones" % (level, sim, version, len(rows), res["bred_runs"]))
    t.append("a good varied run: %d (the middle run of the one who skates round, misses 8 in 100 moves, with the best time to bank)" % good)
    for b, q in per_bank.items():
        t.append("  banks at x%s%s: %d runs, middle %d, best %d" % (b, " (never on purpose)" if b == "0" else "", q["runs"], q["median"], q["best"]))
    t.append("  all the varied runs together: %d, middle %d; of every other kind %d runs or more (%s %d)" % (varied_all["runs"], varied_all["middle"], least[0], least[1], least[0]))
    t.append("  never misses: %d runs, middle %d, best %d" % (res["varied_never_misses"]["runs"], res["varied_never_misses"]["median"], res["varied_never_misses"]["best"]))
    if line_bot["runs"]:
        t.append("the line bot (the best lines of the search, then skated on): %d runs, middle %d, best %d; the best line among them %d" % (line_bot["runs"], line_bot["median"], line_bot["best"], line_bot["best_line"]))
    if st:
        t.append("ends his lines with a stumble on purpose, else skates round and never misses: %d runs, middle %d (who rolls on until the line banks: %d), best %d, %d stumbles a run: %s" % (stumbling["runs"], stumbling["median"], ref_v, stumbling["best"], stumbling["stumbles"], "too few to say (%d runs of %d stumbles and more are wanted)" % (STUMBLE_RUNS, STUMBLES) if stumbling["pays"] is None else "PAYS" if stumbling["pays"] else "does not pay"))
    if poor:
        t.append("players with poor timing, who crouch near a thing and let go anywhere near a thing, no holders (judged like everybody): " + "; ".join("%s %d runs, middle %d (%.0f%% of a good varied run), best %d" % (b, q["runs"], q["middle"], 100 * q["share"], q["best"]) for b, q in poor.items()))
    if low_skill:
        t.append("players of little skill, the middle run of all their places (not the best of them) beside the varied middle (%d): %s" % (varied_all["middle"], ", ".join("%s %d (%.0f%%, %d runs at %d places)" % (q["bot"], q["middle"], 100 * q["share"], q["runs"], q["places"]) for q in low_skill)))
    if honest:
        t.append("more than the best line of the search pays (%d): in one line %s; in a whole run %s" % (honest, ", ".join("%s %d at %s [%s]" % (x["bot"], x["value"], x["at"], x["key"]) for x in over_best["lines"]) or "nobody", ", ".join("%s %d" % (x["bot"], x["total"]) for x in over_best["runs"]) or "nobody"))
    t.append("in the water for a quarter of a second or more: %d runs%s; most falls in a run: %d (%s)" % (len(wet), (", e.g. " + wet[0]["key"]) if wet else "", fell["falls"], fell["key"]))
    t.append("runs that left the map: %d%s; stood up where nobody can: %d%s; most speed and height together: good for %s m (%s)" % (len(away), (", e.g. %s at %s" % (away[0]["key"], away[0]["first_at"])) if away else "", len(bad_up), (", e.g. %s at %s" % (bad_up[0]["key"], bad_up[0]["first_at"])) if bad_up else "", energy.get("top_e"), energy["bot"]))
    t.append("after the horn: at most %d points (%s at %s); furthest carried by a fall %.1f m (%s); fastest anybody went %.1f m/s (%s); runs that did not end: %d" % (horn["after_horn"], horn["bot"], horn["at"], far["fall_far"][0], far["bot"], fast["top_speed"], fast["bot"], len(never)))
    t.append("")
    t.append("over 40%% of %s (%d): %s" % ("the line bot's middle run" if line_bot["median"] else "a good varied run", ref, "; ".join("by %s %d%s" % ({"best": "their best run", "tenth": "a tenth of their runs", "middle": "their middle run"}[c], len(x), " (" + ", ".join(x[:8]) + ")" if x else "") for c, x in over.items())))
    t.append("%-34s %5s %8s %8s %8s   %6s %6s %6s  %5s %5s  %s" % ("kind", "runs", "best", "tenth", "middle", "best", "tenth", "middle", "falls", "", "its dearest line   (%%: of %s)" % ("the line bot's middle run" if line_bot["median"] else "a good varied run")))
    for q in kinds:
        l = q["line"]
        t.append("%-34s %5d %8d %8d %8d   %5.0f%% %5.0f%% %5.0f%%  %5.1f %5s  %s" % ((("bred: " if q.get("bred") else "") + q["bot"])[:34], q["runs"], q["best"], q["tenth"], q["middle"], 100 * q["best_of_lines"], 100 * q["tenth_of_lines"], 100 * q["middle_of_lines"], q["falls"], "",
                 "%d: x%d in %.1f s (%d a second), %d tricks, %s; %s [%s]" % (l["value"], l["mult"], l["secs"], l["value"] / max(l["secs"], 0.1), l["tricks"], ", ".join("%.0f%% %s" % (100 * v, k) for k, v in sorted(l["of"].items(), key=lambda kv: -kv[1])), ", ".join("%s %d" % (x[0], x[1]) for x in l["top"][:3]), l["key"]) if l else ""))
    t.append("")
    t.append("over 40%% of a good varied run with one or two things, or in one place: %d" % len(exploits))
    t.append("%-34s  %s %8s %6s %6s %6s %6s %6s %6s  %s" % ("bot (its best place, middle run)", "skill", "points", "share", "lines", "runs", "kinds", "spots", "radius", "where; what it was made of   (skill: 0 nothing gone for or timed, 1 goes for things, no timing, 2 one kind of thing, trained, 3 looks ahead; share: of the good varied run; lines: of the line bot's middle run)"))
    for r in table:
        t.append("%-34s  %s  %8d %5.0f%% %5.0f%% %6d %6s %6s %6s  %s%s; %s" % ((r["bot"] if r["kind"] == "scripted" else "bred: " + r["bot"])[:34], r["level"] if r["level"] is not None else "-", r["total"], 100 * r["share"], 100 * r["share_of_lines"], r["runs"], r["kinds_90"], r["spots"], r["radius"], "EXPLOIT  " if r["share"] >= 0.40 else "", r["where"], ", ".join("%s %d (x%d)" % (k, v[0], v[1]) for k, v in list(r["by_name"].items())[:3])))
    t.append("")
    t.append("what they can do:")
    for names, lv, words in SKILLS:
        have = [n for n in names if n in by]
        if have:
            t.append("  skill %d  %s: %s" % (lv, ", ".join(have), words))
    if exploits:
        t.append("")
        t.append("what would stop them:")
        for r in exploits:
            t.append("  %s: %s" % (r["bot"], r["fix"] or "see what it was made of"))
    open(os.path.join(out, "bots.txt"), "w").write("\n".join(t) + "\n")
    return res, t


def outs(work, level, sim, out):
    """Wherever anybody was off the map or under water while the search and the bots skated (C and D), what was tried
    and taken back too. Of every version of the programs: it is the same simulation in the same place."""
    rows = read(glob.glob(os.path.join(work, "outs_%s_%s_v*.jsonl" % (level, sim))))
    if not rows:
        return None
    places = []
    for r in sorted(rows, key=lambda r: len(r["tape"])):
        for q in places:
            if q["kind"] == r["kind"] and math.dist(q["at"], r["at"]) < 4.0:
                q["n"] += 1
                break
        else:
            places.append({"kind": r["kind"], "at": r["at"], "n": 1, "example": r})
    places.sort(key=lambda q: (q["kind"], -q["n"], q["at"]))
    res = {"level": level, "sim": sim, "times": len(rows), "places": places}
    json.dump(res, open(os.path.join(out, "outs.json"), "w"), indent=1)
    t = ["OFF THE MAP, UNDER WATER  in the skating of C and D (moves that were tried and taken back too): %d times at %d places; the hands of one each are in outs.json" % (len(rows), len(places))]
    for q in places[:30]:
        e = q["example"]
        t.append("  %-12s %4d times at %s  v %s  %s, %.1f s into %s" % (q["kind"], q["n"], q["at"], e["v"], e["state"], e["tick"] / 120.0, e["key"]))
    open(os.path.join(out, "outs.txt"), "w").write("\n".join(t) + "\n")
    return res, t


def vec(x):
    return [float(a) for a in (re.findall(r"-?[0-9.]+(?:e-?[0-9]+)?", x) if isinstance(x, str) else x)]


def searched(work, level, sim):
    """What came of it where somebody was sent on purpose to a place that A's energy says somebody could get out at (prove_escape.gd; every place in a folder of its own):
    [{at, tries, out (how often), nearest (m short, where nobody got out)}], those where somebody got out first."""
    by = {}
    for r in read(sorted(glob.glob(os.path.join(work, "escape_*", "escape_search_%s_%s_v*.jsonl" % (level, sim))))):
        if "at" not in r:
            continue
        # (past the line by so much is out: more than 0.6 m where the wall's top leans back over it, and he who is on it slides back in)
        x = by.setdefault((r["at"], r.get("slack", 0.6)), {"at": [float(a) for a in r["at"].split(",")], "slack": r.get("slack", 0.6), "tries": 0, "out": 0, "nearest": 99.0})
        x["tries"] += r["tries"]
        x["out"] += r.get("hist", {}).get("on it", len(r["on"]))
        x["nearest"] = min(x["nearest"], r["best"])
    return sorted(by.values(), key=lambda x: (-x["out"], x["nearest"], x["at"]))


def to_search(res, tries=1):
    """Places (of what ways() gives) that somebody had what it takes for, and that nobody was sent to on purpose yet, so many times."""
    return [q["at"] for q in res["places"] if q["had"] and not any(math.dist(q["at"], x["at"]) < 4.0 and x["tries"] >= tries for x in res["searched"])]


def ways(work, level, sim, out):
    """Every way out of the place that A found, with the least speed that still takes it, and the most that anybody in C
    and D ever had within some metres of where it begins: speed and height together, as a height."""
    version, files = tagged(work, "surf", level, sim)
    rows = list({r["chunk"]: r for r in read(files)}.values())
    if not rows:
        return None
    grid = {}
    secs = 0.0
    for r in read(glob.glob(os.path.join(work, "reach_%s_%s_v*.jsonl" % (level, sim)))):
        secs += r.get("secs", 0.0)
        for x, z, e in r["cells"]:
            grid[(int(x), int(z))] = max(e, grid.get((int(x), int(z)), -1e9))
    places = []
    found = []
    for r in rows:
        for q in r["faults"].values():
            if q["check"] == "got out":
                found += q["examples"]
    for e in sorted(found, key=lambda e: e["fault"].get("needs", 99.0)):
        at = vec(e["fault"]["at"])
        for q in places:
            if math.dist(q["at"], at) < 4.0:
                q["n"] += 1
                break
        else:
            p = vec(e["run"]["pos"])
            near = [v for (x, z), v in grid.items() if math.hypot(2 * x + 1 - p[0], 2 * z + 1 - p[2]) < 7.0]
            most = max(near) if near else None
            needs = e["fault"].get("needs", 99.0)
            places.append({"at": at, "from": p, "needs": needs, "least": e["fault"].get("least"), "over": e["fault"].get("over", 0.0), "most": most, "had": most is not None and most >= needs - 0.1, "n": 1, "mode": e["run"].get("mode"), "example": e})
    places.sort(key=lambda q: (q["most"] is None, q["needs"] - (q["most"] or 0.0)))
    had = sum(1 for q in places if q["had"])
    found_ = searched(work, level, sim)
    res = {"level": level, "sim": sim, "programs": version, "hours": secs / 3600.0, "cells": len(grid), "had": had, "places": places, "searched": found_}
    json.dump(res, open(os.path.join(out, "ways_out.json"), "w"), indent=1)
    t = []
    if not places:
        t.append("WAYS OUT  level %s: at the highest speed that could be had anywhere nobody got out of the place" % level)
        return res, t
    t.append("WAYS OUT  level %s: at the highest speed that could be had anywhere (pumped in the pipes, pumped elsewhere, pushed on the highest ground, less friction on the straight way) somebody got out at %d places" % (level, len(places)))
    t.append("somebody in the %.1f hours of skating of C and D had what it takes within 7 m of where it begins: %d of %d places  (needs, most: speed and height together, as metres)" % (res["hours"], had, len(places)))
    t.append("by search: " + ("not looked for on purpose" if not found_ else "; ".join(("FOUND: %d of %d tries at (%.1f, %.1f, %.1f)" % (x["out"], x["tries"], *x["at"])) + (" by %.1f m past the line" % x["slack"] if x["slack"] != 0.6 else "") if x["out"] else ("not found in %d tries at (%.1f, %.1f, %.1f), the nearest %.2f m short" % (x["tries"], *x["at"], x["nearest"])) + (" of %.1f m past the line" % x["slack"] if x["slack"] != 0.6 else "") for x in found_)))
    for q in places[:40]:
        t.append("  %-7s at (%.1f, %.1f, %.1f) from (%.1f, %.1f, %.1f): needs %.2f m (%.1f m/s there), the most anybody had: %s%s  x%d %s" % ("HAD" if q["had"] else "not had", *q["at"], *q["from"], q["needs"], q["least"] or 0.0, "nobody was ever near" if q["most"] is None else "%.2f m" % q["most"],
                 "; begins %.1f m over ground that can be rolled to" % q["over"] if (q["over"] or 0.0) > 0.5 else "", q["n"], q["mode"]))
    open(os.path.join(out, "ways_out.txt"), "w").write("\n".join(t) + "\n")
    return res, t


# ---- E ----------------------------------------------------------------------------------------------

# worst first: lost in the ground or out of the world, then what he went through, then how he was put down
WILD_ORDER = ["below the world", "lying: went through", "lying: inside something", "body: went through", "body: inside something", "no ground under him", "fell while inside something", "inside something", "out of the place", "across something", "went through: head", "went through: hips", "went through: board", "got up", "lying: held up", "put back"]
# told, not judged: a point 1.6 m up is higher than the head the simulation has
WILD_TOLD = {"went through: 1.6 m"}


def wild_order(check):
    for k, c in enumerate(WILD_ORDER):
        if check.startswith(c):
            return k
    return len(WILD_ORDER)


def squares_in(text):
    b = gzip.decompress(base64.b64decode(text)) if text else b""
    return set(struct.iter_unpack("<hh", b))


def falls(work, level, sim):
    """Falls made on every square metre, at every wall and off every edge (prove_falls.gd)."""
    version, files = tagged(work, "falls", level, sim)
    rows = list({r["chunk"]: r for r in read(files)}.values())
    if not rows:
        return None
    by, skips, events, faults = collections.Counter(), collections.Counter(), collections.Counter(), {}
    for r in rows:
        by.update(r["by"])
        skips.update(r["skips"])
        for k, f in r["faults"].items():
            q = faults.setdefault((f["check"], f["object"]), {"check": f["check"], "object": f["object"], "n": 0, "kinds": collections.Counter(), "examples": []})
            q["n"] += f["n"]
            q["kinds"][f["kind"]] += f["n"]
            q["examples"] += f["examples"]
            events[f["check"]] += f["n"]
    out = sorted(faults.values(), key=lambda q: (wild_order(q["check"]), -q["n"], q["object"]))
    for q in out:
        q["examples"] = q["examples"][:3]
        q["kinds"] = dict(q["kinds"])
    n = sum(r["patches"] for r in rows)
    return {"programs": version, "complete": n == rows[0]["all_patches"] and len(rows) == rows[0]["chunks"], "patches": n, "all_patches": rows[0]["all_patches"], "falls": sum(r["falls"] for r in rows), "by": dict(by), "skips": dict(skips),
            "ticks": sum(r["ticks"] for r in rows), "errors": sum(r["errors"] for r in rows), "events": dict(sorted(events.items(), key=lambda kv: (wild_order(kv[0]), kv[0]))), "faults": out}


def walls(work, level, sim):
    """LOCK held along and at every upright square metre (prove_walls.gd)."""
    version, files = tagged(work, "walls", level, sim)
    rows = list({r["chunk"]: r for r in read(files)}.values())
    if not rows:
        return None
    by, on, ends, skips, events, faults = collections.Counter(), collections.Counter(), collections.Counter(), collections.Counter(), collections.Counter(), {}
    for r in rows:
        for c, k in ((by, "by"), (on, "walls"), (ends, "ends"), (skips, "skips")):
            c.update(r[k])
        for f in r["faults"].values():
            q = faults.setdefault((f["check"], f["object"]), {"check": f["check"], "object": f["object"], "n": 0, "kinds": collections.Counter(), "examples": []})
            q["n"] += f["n"]
            q["kinds"][f["kind"]] += f["n"]
            q["examples"] += f["examples"]
            events[f["check"]] += f["n"]
    out = sorted(faults.values(), key=lambda q: (wild_order(q["check"]), -q["n"], q["object"]))
    for q in out:
        q["examples"] = q["examples"][:3]
        q["kinds"] = dict(q["kinds"])
    n, upright = sum(r["patches"] for r in rows), sum(r.get("upright", r["patches"]) for r in rows)
    return {"programs": version, "complete": n == upright and len(rows) == rows[0]["chunks"], "patches": n, "tried": sum(len(r["each"]) for r in rows), "slots": sum(r["slots"] for r in rows), "runs": sum(r["runs"] for r in rows), "by": dict(by), "got_on": dict(on),
            "ends": dict(ends), "skips": dict(skips), "ticks": sum(r["ticks"] for r in rows), "errors": sum(r["errors"] for r in rows), "events": dict(sorted(events.items(), key=lambda kv: (wild_order(kv[0]), kv[0]))), "faults": out}


def standing(work, level, sim):
    """Who brakes to a stand, turns on the spot and pushes off (prove_stand.gd)."""
    version, files = tagged(work, "stand", level, sim)
    rows = list({r["i"]: r for r in read(files)}.values())
    if not rows:
        return None
    done = [r for r in rows if "skip" not in r]
    asked = max(r["places"] for r in rows)
    events, faults = collections.Counter(), {}
    for r in done:
        bad = {f["check"]: f for f in r["faults"]}
        if r["end"] != "got away":
            bad.setdefault(r["end"].split(" (")[0], {"check": r["end"].split(" (")[0], "tick": r["ticks"], "phase": r.get("phase", "")})
        for c, f in bad.items():
            events[c] += 1
            q = faults.setdefault((c, r["kind"]), {"check": c, "kind": r["kind"], "n": 0, "fps": collections.Counter(), "example": None})
            q["n"] += 1
            q["fps"][str(r["fps"])] += 1
            if q["example"] is None:
                q["example"] = dict({k: f[k] for k in ("tick", "phase", "object", "hit", "pos", "why", "by", "yaw", "moved") if k in f}, i=r["i"], fps=r["fps"], hands=r.get("hands"), start=r.get("start"))
    out = sorted(faults.values(), key=lambda q: (wild_order(q["check"]), -q["n"], q["kind"]))
    for q in out:
        q["fps"] = dict(q["fps"])
    return {"programs": version, "complete": len(rows) >= asked, "asked": asked, "places": len(done), "skipped": len(rows) - len(done), "stood": sum(bool(r["stood"]) for r in done), "got_away": sum(r["end"] == "got away" for r in done),
            "by": dict(sorted(collections.Counter(r["kind"] for r in done).items())), "fps": dict(sorted(collections.Counter(str(r["fps"]) for r in done).items(), key=lambda kv: int(kv[0]))),
            "told": dict(sorted(collections.Counter(k for r in done for k in (r.get("told") or {}) if k == "cannot turn right round").items())), "moved_most": max([r["moved"] for r in done] or [0.0]), "yaw_least": min([min(abs(y) for y in r["yaw"]) for r in done if r["stood"]] or [0.0]), "events": dict(sorted(events.items(), key=lambda kv: (wild_order(kv[0]), kv[0]))), "faults": out,
            "errors": max([r.get("errors", 0) for r in rows] or [0])}


def by_place(rows, events, told):
    """The events of these runs by what they are and where (4 m): counted into events and told, and the places, worst first."""
    places = []
    for r in rows:
        for e in r["events"]:
            (told if e["check"] in WILD_TOLD else events)[e["check"]] += 1
            for q in places:
                if q["check"] == e["check"] and q["object"] == e.get("hit", q["object"]) and math.dist(q["at"], e["at"]) < 4.0:
                    break
            else:
                q = {"check": e["check"], "object": e.get("hit", ""), "at": e["at"], "n": 0, "in": set(), "example": dict(e, run=r["run"], seed=r["seed"])}
                places.append(q)
            q["n"] += 1
            q["in"].add(r["run"])
    places.sort(key=lambda q: (q["check"] in WILD_TOLD, wild_order(q["check"]), -q["n"], q["at"]))
    for q in places:
        q["runs"] = len(q.pop("in"))
    return places


def in_tenths(h):
    """Of a count by tenths ("35" is 3.5): the middle one, and what 95 in 100 are not more than."""
    v = sorted(x for k, n in h.items() for x in [int(k)] * n)
    return {"middle": statistics.median_low(v) / 10.0, "most_of_them": v[math.ceil(0.95 * len(v)) - 1] / 10.0} if v else {"middle": 0.0, "most_of_them": 0.0}


def session(work, level, sim):
    """Wild players in the game's own session, with the body that falls and gets up in its own time (prove_session.gd)."""
    version, files = tagged(work, "session", level, sim)
    rows = list({r["run"]: r for r in read(files)}.values())
    if not rows:
        return None
    C = collections.Counter
    n, tenths, off, why, far_by, events, told, far_at = C(), C(), C(), C(), C(), C(), C(), []
    for r in rows:
        n.update({k: r["falls"][k] for k in ("n", "by_himself", "pop", "waited", "cut", "far")})
        for c, k in ((tenths, "tenths"), (off, "off"), (why, "why"), (far_by, "far_by")):
            c.update(r["falls"][k])
        far_at += r["falls"]["far_at"]
    places = by_place(rows, events, told)
    asked = max(r["players"] for r in rows)
    return {"programs": version, "complete": len(rows) >= asked, "runs": len(rows), "asked": asked, "ticks": sum(r["ticks"] for r in rows), "pictures": sum(r["pictures"] for r in rows), "body": sorted({r["body"] for r in rows}),
            "falls": dict(n, longest=max(r["falls"]["longest"] for r in rows)), "down": in_tenths(tenths), "off": in_tenths(off), "why": dict(why), "far_by": dict(far_by), "far_at": far_at[:60], "events": dict(sorted(events.items(), key=lambda kv: (wild_order(kv[0]), kv[0]))), "told": dict(told),
            "places": places, "errors": max(r["errors"] for r in rows), "rows": [dict(e, run=r["run"], seed=r["seed"]) for r in rows for e in r["events"]]}


def wild(work, level, sim, out):
    """Wild players (prove_wild.gd): what went wrong, by place; and beside it the falls on every square metre (falls), LOCK at every wall (walls) and
    wild players in the game's own session (session)."""
    version, files = tagged(work, "wild", level, sim)
    rows = list({r["run"]: r for r in read(files)}.values())
    fall = falls(work, level, sim)
    wall = walls(work, level, sim)
    sess = session(work, level, sim)
    stood = standing(work, level, sim)
    if not rows and not fall and not wall and not sess and not stood:
        return None
    seen, events, told, cells = collections.Counter(), collections.Counter(), collections.Counter(), set()
    for r in rows:
        seen.update(r["seen"])
        cells |= squares_in(r["cells"])
    places = by_place(rows, events, told)
    asked = max([r["players"] for r in rows] or [0])
    ticks = sum(r["ticks"] for r in rows)
    res = {"level": level, "sim": sim, "programs": version, "runs": len(rows), "asked": asked, "complete": bool(rows) and len(rows) >= asked, "hours": ticks / 432000.0, "ticks": ticks, "cells": len(cells), "floor": rows[0]["floor"] if rows else 0,
           "errors": max([r["errors"] for r in rows] or [0]), "seen": dict(seen), "events": dict(sorted(events.items(), key=lambda kv: (wild_order(kv[0]), kv[0]))), "told": dict(told), "places": places, "falls": fall, "walls": wall, "session": sess, "stand": stood}
    with open(os.path.join(out, "wild_events.jsonl"), "w") as f:
        for r in rows:
            for e in r["events"]:
                f.write(json.dumps(dict(e, run=r["run"], seed=r["seed"])) + "\n")
        for q in fall["faults"] if fall else []:
            for e in q["examples"]:
                f.write(json.dumps(dict(e, fall=q["object"])) + "\n")
        for q in wall["faults"] if wall else []:
            for e in q["examples"]:
                f.write(json.dumps(dict(e, wall=q["object"])) + "\n")
        for e in sess.pop("rows") if sess else []:
            f.write(json.dumps(dict(e, session=True)) + "\n")
    json.dump(res, open(os.path.join(out, "wild.json"), "w"), indent=1)
    t = ["WILD PLAYERS  level %s  sim %s  programs %s" % (level, sim, version)]
    if rows:
        t.append("%d of %d runs, %.0f minutes, %d ticks%s; they were over %d of the %d square metres that have a floor (%s)" % (len(rows), asked, ticks / 7200.0, ticks, "" if res["complete"] else " (NOT complete)", len(cells), res["floor"], pct(len(cells), res["floor"])))
        t.append("ticks: " + ", ".join("%s %d" % (k, seen[k]) for k in ("AIR", "RIDE", "GRIND", "WALL", "BAIL") if seen[k]) + "; at " + ", ".join("%s pictures a second %d" % (k[3:], seen[k]) for k in ("fps30", "fps60", "fps120") if seen[k]))
        t.append("what they did: " + ", ".join("%s %d" % (k, seen[k]) for k in ("pop", "land", "lock", "wall", "bail", "respawn", "respawn far", "fell again") if seen[k]))
        t.append("what went wrong: " + (", ".join("%s %d" % kv for kv in res["events"].items()) or "nothing") + (("; told, not judged: " + ", ".join("%s %d" % kv for kv in res["told"].items())) if told else ""))
        if res["errors"]:
            t.append("SCRIPT ERRORS: %d" % res["errors"])
        for q in places[:40]:
            e = q["example"]
            t.append("  %-28s %3d times in %d runs  %s at %s  e.g. run %d tick %d, %s>%s, v %s up %s, %s pictures%s" % (
                q["check"], q["n"], q["runs"], q["object"], q["at"], e["run"], e["tick"], e["was"], e["is"], e["v"], e["up"], e["episode"]["fps"], (", after \"%s\"" % e["why"]) if e.get("why") else (", " + "; ".join(str(x) for x in e["all"]) if e.get("all") else "")))
        t.append("  (one again: show_wild.gd -- --file work/prove/<..>/wild_<..>.jsonl --run N --event K)")
    else:
        t.append("no runs of wild players")
    if fall:
        t += ["", "FALLS ON EVERY SQUARE METRE  programs %s: %d falls (%s) on %d of %d patches and off the edges%s, %d ticks" % (fall["programs"], fall["falls"], ", ".join("%s %d" % kv for kv in sorted(fall["by"].items())), fall["patches"], fall["all_patches"], "" if fall["complete"] else " (NOT complete)", fall["ticks"])]
        t.append("left out: " + (", ".join("%s %d" % kv for kv in sorted(fall["skips"].items())) or "nothing"))
        t.append("what went wrong: " + (", ".join("%s %d" % kv for kv in fall["events"].items()) or "nothing"))
        if fall["errors"]:
            t.append("SCRIPT ERRORS: %d" % fall["errors"])
        for q in fall["faults"][:60]:
            e = q["examples"][0] if q["examples"] else {"start": {}}
            t.append("  %-28s %4d  %-34s %s  e.g. %s from %s at %s, tick %s" % (q["check"], q["n"], q["object"], ", ".join("%s %d" % kv for kv in sorted(q["kinds"].items())), e["start"].get("kind", ""), e["start"].get("pos", ""), e["start"].get("vel", ""), e.get("tick", "")))
        t.append("  (one again: prove_falls.gd -- --show work/prove/<..>/falls_<..>.jsonl --match \"check|object\")")
    if wall:
        t += ["", "LOCK AT EVERY WALL  programs %s: %d runs (%s) at %d of %d upright square metres, %d of them in front of something less than 1.8 m off%s, %d ticks" % (
            wall["programs"], wall["runs"], ", ".join("%s %d" % kv for kv in sorted(wall["by"].items())), wall["tried"], wall["patches"], wall["slots"], "" if wall["complete"] else " (NOT complete)", wall["ticks"])]
        t.append("got on: %s; left by: %s" % (", ".join("%s %d" % kv for kv in sorted(wall["got_on"].items())) or "nothing", ", ".join("%s %d" % kv for kv in sorted(wall["ends"].items())) or "nothing"))
        t.append("left out: " + (", ".join("%s %d" % kv for kv in sorted(wall["skips"].items())) or "nothing"))
        t.append("what went wrong: " + (", ".join("%s %d" % kv for kv in wall["events"].items()) or "nothing"))
        if wall["errors"]:
            t.append("SCRIPT ERRORS: %d" % wall["errors"])
        for q in wall["faults"][:60]:
            e = q["examples"][0] if q["examples"] else {"start": {}}
            t.append("  %-28s %4d  %-34s %s  e.g. from %s at %s, %s, tick %s%s" % (q["check"], q["n"], q["object"], ", ".join("%s %d" % kv for kv in sorted(q["kinds"].items())), e["start"].get("pos", ""), e["start"].get("vel", ""), e["start"].get("way", ""), e.get("tick", ""), (", in " + e["hit"]) if e.get("hit") else ""))
        t.append("  (one again: prove_walls.gd -- --show work/prove/<..>/walls_<..>.jsonl --match \"check|object\")")
    if stood:
        t += ["", "STANDING STILL  programs %s: %d places (%s) of %d%s, %s; stood %d, got away %d; %s frames a second" % (
            stood["programs"], stood["places"], ", ".join("%s %d" % kv for kv in stood["by"].items()), stood["asked"], "" if stood["complete"] else " (NOT complete)",
            "%d not found" % stood["skipped"], stood["stood"], stood["got_away"], ", ".join("%s: %d" % kv for kv in stood["fps"].items()))]
        t.append("turned 720 degrees both ways on the spot, the least of it %.0f; moved off it at most %.2f m; told: %s" % (stood["yaw_least"], stood["moved_most"], ", ".join("%s %d" % kv for kv in stood["told"].items()) or "nothing"))
        t.append("what went wrong: " + (", ".join("%s %d" % kv for kv in stood["events"].items()) or "nothing"))
        if stood["errors"]:
            t.append("SCRIPT ERRORS: %d" % stood["errors"])
        for q in stood["faults"][:40]:
            e = q["example"] or {}
            t.append("  %-28s %4d  %-10s %s  e.g. place %s, %s frames, %s%s" % (q["check"], q["n"], q["kind"], ", ".join("%s fps %d" % kv for kv in sorted(q["fps"].items(), key=lambda kv: int(kv[0]))), e.get("i"), e.get("fps"), e.get("phase", ""), (", " + e["object"]) if e.get("object") else ""))
        t.append("  (one again: prove_stand.gd -- --show work/prove/<..>/stand_<..>.jsonl --match \"check|kind\")")
    if sess:
        n = sess["falls"]
        t += ["", "IN THE GAME'S OWN SESSION  programs and body %s (%s): %d of %d runs of wild players%s, %.0f minutes, %d ticks; %d falls with the body that gets up in its own time, looked at in %d pictures" % (
            sess["programs"], ", ".join(sess["body"]), sess["runs"], sess["asked"], "" if sess["complete"] else " (NOT complete)", sess["ticks"] / 7200.0, sess["ticks"], n["n"], sess["pictures"])]
        t.append("up by himself %d, by POP %d, after 7.5 s %d, still down when his time was over %d; put back somewhere else %d%s" % (n["by_himself"], n["pop"], n["waited"], n["cut"], n["far"], " (%s)" % ", ".join("%s %d" % kv for kv in sorted(sess["far_by"].items(), key=lambda kv: (-kv[1], kv[0]))) if sess["far_by"] else ""))
        t.append("fell: " + ", ".join("%s %d" % kv for kv in sorted(sess["why"].items(), key=lambda kv: (-kv[1], kv[0]))))
        t.append("down for %.1f s in the middle, 95 in 100 no longer than %.1f s, the longest %.1f s; rolls again so far from where he lay: %.1f m in the middle, 95 in 100 within %.1f m" % (sess["down"]["middle"], sess["down"]["most_of_them"], n["longest"], sess["off"]["middle"], sess["off"]["most_of_them"]))
        t.append("what went wrong: " + (", ".join("%s %d" % kv for kv in sess["events"].items()) or "nothing") + (("; told, not judged: " + ", ".join("%s %d" % kv for kv in sess["told"].items())) if sess["told"] else ""))
        if sess["errors"]:
            t.append("SCRIPT ERRORS: %d" % sess["errors"])
        for q in sess["places"][:40]:
            e = q["example"]
            t.append("  %-28s %3d times in %d runs  %s at %s  e.g. run %d tick %d%s%s" % (q["check"], q["n"], q["runs"], q["object"], q["at"], e["run"], e["tick"], (", " + e["part"]) if e.get("part") else "", (", after \"%s\"" % e["why"]) if e.get("why") else ""))
        t.append("  (one again: prove_session.gd -- --show work/prove/<..>/session_<..>.jsonl --run N --event K)")
    open(os.path.join(out, "wild.txt"), "w").write("\n".join(t) + "\n")
    return res, t


# ---- F ----------------------------------------------------------------------------------------------

def drawn(out, level):
    """What prove_drawn.gd wrote last for this level (of the picture as it is; it is no frozen copy's)."""
    f = os.path.join(out, "drawn_%s" % level)
    got = [x for x in [f + ".json"] + glob.glob(f + "_*.json") if os.path.exists(x)]
    if not got:
        return None
    f = max(got, key=os.path.getmtime)[:-len(".json")]
    return json.load(open(f + ".json")), open(f + ".txt").read().rstrip("\n").split("\n")


# ---- what is met and what is not --------------------------------------------------------------------

THROUGH = ("through body", "through board", "through legs", "through drawn body", "through drawn board", "below", "inside", "sunk")
HELD_FAST = ("stuck", "hang", "held up")
UNASKED = ("lock unasked", "went up a kerb")
UNSEEN = ("turned at once", "turned in passing", "stopped", "swallowed lip", "lost the ground")


THROUGH_HELP = ", hands through the game's help"


def sets_of(folder, level, sim):
    """The newest reports on the fixed sets of lines (planned.sh, windows.sh) for this level and simulation."""
    got = {}
    for f in sorted(glob.glob(os.path.join(folder, "*.json")), key=os.path.getmtime):
        try:
            r = json.load(open(f))
        except ValueError:
            continue
        if r.get("level") != level or r.get("sim") != sim or "lines_that_land_mostly" not in r:
            continue
        helped = f.endswith("_help.json")         # (the same set, the hands gone through the game's help first: beside it, not instead of it)
        m = re.search(r"_planned(?:_([0-9a-f+-]+))?(?:_help)?\.json$", os.path.basename(f))
        if "set" not in r:
            # (made before what was dropped was counted: those were lines of the set as well)
            r["set"] = r.get("lines", r["lines_that_land_mostly"][1]) + r.get("again", {}).get("dropped", 0)
            for k in ("lines_that_land_mostly", "lines_that_land_mostly_by_the_clock"):
                r[k] = [r[k][0], r[k][1] + r.get("again", {}).get("dropped", 0)]
            if r.get("again", {}).get("dropped", 0):
                r.pop("median_line", None)
        if m and not r.get("chosen"):
            for s in glob.glob(os.path.join(folder, "..", "jitter_set_planned_%s.json.gz" % (m.group(1) or re.sub(r"_planned.*", "", os.path.basename(f)).split("_")[-1]))):
                q = json.load(gzip.open(s, "rt"))
                r["chosen"] = {k: q.get(k) for k in ("sure", "left", "each", "commit")}
        # (which set it is: windows.sh names it after the kind, planned.sh after the commit it was made on)
        n = re.match(r"(.*)_(?:planned|found)(?:_([0-9a-f+-]+))?(?:_help)?\.json$", os.path.basename(f))
        r["set_name"] = (n.group(2) or n.group(1).split("_")[-1]) if n else ""
        got[("planned" if m else "found") + (THROUGH_HELP if helped else "")] = r
    return got


def glance(parts, sets=None):
    """One row for everything the brief asks of these programs: (what, "met" / "NOT met" / "not run" / "told", the numbers).
    What was only begun is not met."""
    rows = []
    has = lambda k: isinstance(parts.get(k), dict)

    def row(name, part, ok, text):
        if not has(part):
            rows.append((name, "not run", ""))
            return
        whole = parts[part].get("complete", True)
        rows.append((name, "met" if ok(parts[part]) and whole else "NOT met", text(parts[part]) + ("" if whole else "; not complete")))

    def failed(s, checks):
        return {c: s["failed_runs"][c] for c in checks if s["failed_runs"].get(c, 0) > 0}

    def tell(d):
        return ", ".join("%s %d" % kv for kv in d.items()) or "none"

    def plays(j, how=None):
        s = "lines that land in more than half of their plays: " + mostly_of(j)
        if j.get("median_line"):
            s += "; the middle line lands in %.0f%% by place, %.0f%% by the clock" % (100 * j["median_line"]["sight"], 100 * j["median_line"]["steered"])
        if j.get("again", {}).get("dropped", 0):
            s += "; %d of the %d no longer land unmoved and count as not landed" % (j["again"]["dropped"], j["set"])
        return s + ("; chosen: " + picked(how) if picked(how) else "")

    def most(j, clock):
        a, b = j["lines_that_land_mostly_by_the_clock" if clock else "lines_that_land_mostly"]
        return 2 * a > b

    runs = lambda s: "%d runs (%s)" % (s["runs"], ", ".join("%s %d" % kv for kv in sorted(s["runs_by_fps"].items())))
    row("no surface can be passed through", "surfaces", lambda s: not failed(s, THROUGH), lambda s: "%s: %s; %d of %d patches reached" % (runs(s), tell(failed(s, THROUGH)), s["totals"]["reached"], s["totals"]["patches"]))
    row("nobody is stuck or held fast", "surfaces", lambda s: not failed(s, HELD_FAST), lambda s: tell(failed(s, HELD_FAST)))
    row("nothing is done that nobody asked for", "surfaces", lambda s: not failed(s, UNASKED), lambda s: tell(failed(s, UNASKED)))
    row("nothing stops, turns or holds down anybody who cannot see why", "surfaces", lambda s: not failed(s, UNSEEN), lambda s: tell(failed(s, UNSEEN)))
    things = lambda q, m="m2": ", ".join("%s %.1f %s" % (x["who"], x["m2"], m) for x in q["faults"][:4]) or "nothing"
    row("what is seen is solid, and what is solid is seen", "seen and solid", lambda r: not r["solid"]["faults"] and not r["drawn"]["faults"] and not (r.get("lines") or {}).get("faults"), lambda r: "solid and not drawn: %s (%d things); drawn and not solid: %s (%d things)%s" % (
        things(r["solid"]), len(r["solid"]["faults"]), things(r["drawn"]), len(r["drawn"]["faults"]),
        "; %d lines to grind, more than 2.5 cm from their picture: %s" % (r["lines"]["lines"], things(r["lines"], "m")) if r.get("lines") else ""))
    row("every edge that should grind does", "edges", lambda e: not e["untried"] and not e["verdicts"].get("never") and not e["verdicts"].get("rarely"), lambda e: "%d edges: %s" % (e["edges"], tell(e["verdicts"])))
    row("locks on from nearby, at a believable angle, and holds", "edges", lambda e: not e["faults"], lambda e: "%s; lock distance 95%% %.2f m, most %.2f m, angle most %.0f" % (tell({f["fault"]: f["n"] for f in e["faults"]}), e["lock"]["dist_95"], e["lock"]["dist_max"], e["lock"]["deg_max"]))
    times = parts["outs"]["times"] if has("outs") else 0
    way = parts["ways out"] if has("ways out") and parts["ways out"]["hours"] > 0.0 else None
    if times or way:
        rows.append(("nobody gets out of the place", "met" if not times and way and not way["had"] and not any(x["out"] for x in way.get("searched", [])) else "NOT met", "off the map or under water in C and D: %d times; %s" % (times, ("ways out at speeds that A was given: %d, somebody in the %.1f hours of C and D had what it takes near %d of them" % (
            len(way["places"]), way["hours"], way["had"]) + ("; sent there on purpose somebody got out at %d of %d places (%d tries)" % (sum(1 for x in way["searched"] if x["out"]), len(way["searched"]), sum(x["tries"] for x in way["searched"])) if way.get("searched") else "")) if way else "ways out not looked for")))
    else:
        rows.append(("nobody gets out of the place", "not run", ""))
    row("nobody goes through, into or under anything, however he plays or falls", "wild", lambda r: not r["events"] and all(bool(r.get(k)) and r[k]["complete"] and not r[k]["events"] for k in ("falls", "walls", "session")), lambda r: "%d runs of wild players (%.1f hours): %s; %s; %s; %s" % (
        r["runs"], r["hours"], tell(r["events"]), "%d falls on every square metre%s: %s" % (r["falls"]["falls"], "" if r["falls"]["complete"] else " (not complete)", tell(r["falls"]["events"])) if r["falls"] else "falls on every square metre not run",
        "%d runs with LOCK at every wall%s: %s" % (r["walls"]["runs"], "" if r["walls"]["complete"] else " (not complete)", tell(r["walls"]["events"])) if r.get("walls") else "LOCK at every wall not run",
        "%d falls with the body, in the game's own session%s: %s" % (r["session"]["falls"]["n"], "" if r["session"]["complete"] else " (not complete)", tell(r["session"]["events"])) if r.get("session") else "falls with the body in the game's own session not run"))
    if has("wild") and isinstance(parts["wild"].get("stand"), dict):
        parts = dict(parts, stand=parts["wild"]["stand"])
    row("whoever stands still turns on the spot and gets away, and nothing goes through anything", "stand", lambda r: not r["events"], lambda r: "%d places of %d: stood %d, got away %d; %s" % (r["places"], r["asked"], r["stood"], r["got_away"], tell(r["events"])))
    row("more lines than were planned", "lines", lambda l: l["more_than_planned"], lambda l: "%d different lines, planned %d" % (l["different_lines"], l["asked_for"]))
    row("every obstacle and every gap is landed on the way", "lines", lambda l: l["obstacles_landed"] == l["obstacles"] and l["gaps_landed"] == l["gap_names"], lambda l: "obstacles %d of %d, gaps %d of %d (by name)" % (l["obstacles_landed"], l["obstacles"], l["gaps_landed"], l["gap_names"]))
    sure = (parts.get("lines as a person plans them") or {}).get("sure")
    for clock, hands in ((False, "by place"), (True, "by the clock")):
        row("most planned lines land with every press up to 0.1 s off, pressed " + hands, "jitter of lines as a person plans them", lambda j, c=clock: most(j, c), lambda j: plays(j, sure))
        row("most found lines land with every press up to 0.1 s off, pressed " + hands, "jitter", lambda j, c=clock: most(j, c), plays)
        for k, more in (("planned", ""), ("found", ""), ("planned", THROUGH_HELP), ("found", THROUGH_HELP)):
            if sets and k + more in sets:
                j = sets[k + more]
                rows.append(("most of the fixed set of %s lines land with every press up to 0.1 s off, pressed %s%s" % (k, hands, more), "met" if most(j, clock) else "NOT met", plays(j, j.get("chosen"))))
    row("no cheap way to score (40% of what the best lines make)", "bots", lambda b: not b["over_40_of_lines"]["best"], lambda b: "%d whole runs; best lines %d; over it: %s" % (b["runs"], b["line_bot"]["median"], ", ".join(b["over_40_of_lines"]["best"]) or "nobody"))
    row("no cheap way to score (40% of a good varied run of the same hands)", "bots", lambda b: not b["exploits"], lambda b: "a good varied run %d (%d varied runs); over it: %s" % (b["good"], b.get("varied_all", {}).get("runs", 0), ", ".join("%s %.0f%% (%s runs, %s kinds, %s places)" % (r["bot"], 100 * r["share"], r.get("runs", "?"), r.get("kinds_90", "?"), r.get("spots", "?")) for r in b["exploits"]) or "nobody"))
    row("players of little skill score less than 40% of the one who skates round", "bots" if has("bots") and parts["bots"].get("low_skill") else "", lambda b: all(q["share"] < 0.40 for q in b["low_skill"]), lambda b: "the middle run over all their places beside the varied middle (%d): %s" % (b.get("varied_all", {}).get("middle", 0), ", ".join("%s %.0f%%" % (q["bot"], 100 * q["share"]) for q in b.get("low_skill", [])[:8]) or "nobody"))
    return rows


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--work", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--level")
    ap.add_argument("--sim")
    ap.add_argument("--what", default="")
    ap.add_argument("--design", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "design", "level.md"))
    ap.add_argument("--only", default="", help="jitter: that part alone, printed")
    ap.add_argument("--copy", default="", help="... and kept as this .txt and .json")
    a = ap.parse_args(argv)
    level, sim = a.level, a.sim
    if a.only == "jitter":
        os.makedirs(a.out, exist_ok=True)
        if not level:
            level, sim = newest(a.work, ("jitter",))
        got = jitter(a.work, level, sim, a.out) if level else None
        if not got:
            sys.exit("nothing to merge in " + a.work)
        print("\n".join(got[1]))
        if a.copy:
            for ext in (".txt", ".json"):
                shutil.copy(os.path.join(a.out, "jitter" + ext), a.copy + ext)
        return
    if not level:
        level, sim = newest(a.work, ("surf", "edges", "finds", "bots", "wild", "falls", "walls", "session"))
    if not level:
        sys.exit("nothing to merge in " + a.work)
    out = os.path.join(a.out, "runs", "%s_%s" % (level, sim))
    os.makedirs(out, exist_ok=True)
    what = a.what
    if not what and os.path.exists(os.path.join(a.work, "what.txt")):
        what = open(os.path.join(a.work, "what.txt")).read().strip()
    parts = []
    results = {}
    sure_work, sure_out = os.path.join(a.work, "sure"), os.path.join(out, "sure")
    if os.path.isdir(sure_work):
        os.makedirs(sure_out, exist_ok=True)
    summary = {"level": level, "sim": sim, "what": what, "made": time.strftime("%Y-%m-%d %H:%M"), "parts": {}}
    named = planned(a.design)
    for name, fn in (("surfaces", lambda: surfaces(a.work, level, sim, out)), ("edges", lambda: edges(a.work, level, sim, out)), ("seen and solid", lambda: drawn(a.out, level)), ("lines", lambda: lines(a.work, level, sim, out, named)),
                     ("jitter", lambda: jitter(a.work, level, sim, out)),
                     ("lines as a person plans them", lambda: lines(sure_work, level, sim, sure_out, named)), ("jitter of lines as a person plans them", lambda: jitter(sure_work, level, sim, sure_out)), ("bots", lambda: bots(a.work, level, sim, out)), ("outs", lambda: outs(a.work, level, sim, out)),
                     ("ways out", lambda: ways(a.work, level, sim, out)), ("wild", lambda: wild(a.work, level, sim, out))):
        got = fn()
        if not got and name == "outs":
            got = {"times": 0}, ["OFF THE MAP, UNDER WATER  in the skating of C and D: never, or C and D have not been run"]
        if not got and name == "seen and solid":
            summary["parts"][name] = "not run"        # (a program of its own, of the picture as it is: prove_drawn.gd)
            continue
        if not got:
            parts.append((name, [name.upper() + ": not run on this level and simulation"]))
            summary["parts"][name] = "not run"
            continue
        res, text = got
        results[name] = res
        parts.append((name, text))
        summary["parts"][name] = {k: v for k, v in res.items() if k in ("programs", "complete", "runs", "failed_runs", "tries", "verdicts", "points_off_collision", "whole_length", "from_the_ground", "up_the_ramp", "errors",
                                                                        "different_lines", "sure", "asked_for", "more_than_planned", "by_obstacles", "obstacles", "obstacles_landed", "gaps", "gap_names", "gaps_landed", "links", "link_secs",
                                                                        "lines", "replayed_exactly", "same", "line", "median_line", "lines_that_land_mostly", "lines_that_land_mostly_by_the_clock", "practised", "kinds", "good", "varied_by_bank", "exploits", "most_after_horn", "furthest_fall", "top_speed", "line_bot", "left_the_map", "stood_up_badly", "in_the_water", "fell_most", "most_energy", "over_40_of_lines", "stumbling", "over_the_best_line", "runs_that_did_not_end", "times", "had", "hours", "cells", "floor", "told")}
        if name == "wild":
            summary["parts"][name].update({"events": res["events"], "falls": {k: v for k, v in res["falls"].items() if k in ("programs", "complete", "falls", "by", "patches", "all_patches", "events", "errors")} if res["falls"] else "not run",
                                           "walls": {k: v for k, v in res["walls"].items() if k in ("programs", "complete", "runs", "by", "got_on", "slots", "events", "errors")} if res["walls"] else "not run",
                                           "session": {k: v for k, v in res["session"].items() if k in ("programs", "complete", "runs", "body", "pictures", "falls", "down", "off", "events", "errors")} if res["session"] else "not run",
                                           "stand": {k: v for k, v in res["stand"].items() if k in ("programs", "complete", "places", "asked", "stood", "got_away", "by", "fps", "events", "errors")} if res["stand"] else "not run"})
        for k in ("from_the_ground", "up_the_ramp"):
            if k in summary["parts"][name]:
                summary["parts"][name][k] = {q: summary["parts"][name][k][q] for q in ("n", "locked")}
    md = ["# Proving programs: what they found", "", "%sLevel `%s`, simulation `%s`, merged %s by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/%s_%s/`); rerun with `tools/prove/run_all.sh`." % ((what + ". ") if what else "", level, sim, summary["made"], level, sim), ""]
    rows = glance(results, sets_of(os.path.join(a.out, "windows"), level, sim))
    summary["glance"] = [list(r) for r in rows]
    md += ["## At a glance", "", "| | | |", "|---|---|---|"] + ["| %s | **%s** | %s |" % r for r in rows] + [""]
    for name, text in parts:
        md += ["## " + name.capitalize(), "", "```"] + text + ["```", ""]
    open(os.path.join(out, "summary.md"), "w").write("\n".join(md))
    json.dump(summary, open(os.path.join(out, "summary.json"), "w"), indent=1)
    shutil.copy(os.path.join(out, "summary.md"), os.path.join(a.out, "summary.md"))
    shutil.copy(os.path.join(out, "summary.json"), os.path.join(a.out, "summary.json"))
    print("\n".join("%-8s %-70s %s" % (v, n, t) for n, v, t in rows) + "\n")
    print("\n".join("\n".join(t) + "\n" for _, t in parts))


if __name__ == "__main__":
    main()
