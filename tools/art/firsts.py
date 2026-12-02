"""What a run makes the first time it sees it (from gd/firsts.gd).   firsts.py FILE.json [FILE2.json] [--late MS] [--all] [--most MS]
Pipelines made while loading, on the title and in the run; every picture of the run in which one was made, with its time; and how many of the late pictures have one in
them or just before (the rest has another cause). Counts do not depend on the load of the machine, times do.
Every late picture with where its time went: the scripts (and the simulation in them), the drawing, the wait for the card or the screen. --most MS: ends with 1 if one of the
run took longer than that; a fall's start and the page of results are counted apart (others' work), by what the scripts took."""
import json
import sys

a = sys.argv[1:]
late = float(a[a.index("--late") + 1]) if "--late" in a else 18.0
most = float(a[a.index("--most") + 1]) if "--most" in a else 0.0
bad = 0
K = ("canvas", "mesh", "surface", "draw", "special")
for f in [x for x in a if x.endswith(".json")]:
    d = json.load(open(f))
    c = {n: i for i, n in enumerate(d["columns"])}
    R = d["rows"]
    run = [i for i, r in enumerate(R) if r[c["mode"]] == "run"]
    s = run[0] if run else len(R)
    e = run[-1] if run else len(R) - 1
    tot = lambda i: {k: int(R[i][c[k]]) for k in K}
    print("%s: %d pictures, the run begins at %d and ends at %d" % (f, len(R), s, e))
    print("  made before the run", tot(max(s - 1, 0)), " in all", tot(e), " textures %.0f -> %.0f MB" % (R[s][c["tex_mb"]], R[e][c["tex_mb"]]))
    if "--load" in a:
        last = None
        for i in range(0, s + 1):
            q = R[i]
            d = {k: int(q[c[k]] - (R[i - 1][c[k]] if i else 0)) for k in K}
            if q[c["ms"]] > 100 or d["draw"] or q[c["mode"]] != last:
                print("  load %4d %7.2f s %6.0f ms  scripts %5.0f drawing %5.0f  %s  warmed %.3f %s" % (i, (q[0] - R[0][0]) / 1e6, q[c["ms"]], q[c["scripts_ms"]], q[c["draw_ms"]], " ".join("%s+%d" % (k, v) for k, v in d.items() if v), q[c["warmed"]] if "warmed" in c else -1, q[c["mode"]]))
            last = q[c["mode"]]
    made = []
    for i in range(s, e + 1):
        n = {k: int(R[i][c[k]] - R[i - 1][c[k]]) for k in K}
        tex = R[i][c["tex_mb"]] - R[i - 1][c["tex_mb"]]
        if any(n.values()) or abs(tex) > 0.2:
            made.append(i)
            if "--all" in a or len(made) <= 60:
                q = R[i]
                print("  %5d %7.2f s  %6.1f ms (then %5.1f)  %s tex %+.1f  %s state %s at %s" % (i - s, (q[0] - R[s][0]) / 1e6, q[c["ms"]], R[min(i + 1, e)][c["ms"]], " ".join("%s+%d" % (k, v) for k, v in n.items() if v), tex, q[c["mode"]], q[c["state"]], q[c["x"]:c["z"] + 1]))
    m = set(made)
    L = [i for i in range(s, e + 1) if R[i][c["ms"]] > late]
    hit = [i for i in L if any(j in m for j in (i - 2, i - 1, i, i + 1))]
    print("  pictures in which something was made: %d; later than %.0f ms: %d, of those with something made within two pictures: %d" % (len(made), late, len(L), len(hit)))
    for i in L[:80]:
        q = R[i]
        print("  late %5d game %6.2f wall %6.2f s  %5.1f ms: scripts %5.1f (simulation %4.1f, %d ticks) drawing %5.1f wait %5.1f  state %s at %s%s" % (i - s, (i - s) / 60.0, (q[0] - R[s][0]) / 1e6, q[c["ms"]], q[c["scripts_ms"]], q[c["sim_ms"]], q[c["ticks"]], q[c["draw_ms"]], q[c["wait_ms"]], q[c["state"]], q[c["x"]:c["z"] + 1], "  made" if i in hit else ""))
    if most:
        over = [i for i in L if R[i][c["ms"]] > most]
        ours = [i for i in over if R[i][c["ms"]] - R[i][c["scripts_ms"]] > most]
        bad += len(ours)
        print("  over %.0f ms: %d pictures, %d of them without what the scripts took" % (most, len(over), len(ours)))
if bad:
    sys.exit(1)
