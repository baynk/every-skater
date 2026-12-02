#!/usr/bin/env python3
"""The first page of the proof of condition 2, as a stranger reads it: one table out of the rows of A and B (surf_*, edges_*.jsonl), and nothing that is not in them.
  tools/prove/first_page.py --work FOLDER_OF_ROWS --out FOLDER [--command "..."] [--why FILE] [--level KEY --sim KEY]
Writes FOLDER/first_page.md and .json. --why: lines "zone/name: words", what is known of an edge that grinds less than it should. Only the newest level, simulation and programs."""
import argparse
import collections
import json
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crown_report  # noqa: E402
import crowns  # noqa: E402
import fails  # noqa: E402
import identity  # noqa: E402
import merge  # noqa: E402

WORDS = ("An automated test has read every surface and edge from the level itself, driven the skater at each from several angles and speeds, at 30 and 120 frames a second, and shown that none can be passed "
         "through and every edge that should grind does. (PROMPT.md, condition 2)")
THROUGH = ["through body", "through board", "through legs", "inside", "sunk", "below"]           # the skater as he is simulated
DRAWN = ["through drawn body", "through drawn board"]                                           # ... and as he is drawn, when the picture is eased


def num(n):
    return "{:,}".format(n)


def short(x):
    return ("%.1f" % x).rstrip("0").rstrip(".")


def rows_of(work, kind, key, level, sim):
    version, files = merge.tagged(work, kind, level, sim)
    got = {}
    for r in merge.read(files):
        got[r[key]] = r
    return version, [got[k] for k in sorted(got)]


def by_rate(runs):
    """{"30": n, "120": n, "any": n} of {"air mash 30": n, ...}"""
    n = collections.Counter()
    for k, v in runs.items():
        n[k.rsplit(" ", 1)[1]] += v
    return n


def secs(x):
    return "%d s" % x if x < 120 else ("%d min" % round(x / 60.0) if x < 5400 else "%.1f h" % (x / 3600.0))


def why_not(r, words):
    """Why an edge grinds less than it should: what is known of it, else what happened most."""
    name = "%s/%s" % (r["zone"], r["name"])
    if name in words:
        return words[name]
    if not r["tries"].get("all", [0])[0]:
        s = sorted(r.get("skips", {}).items(), key=lambda x: -x[1])[:2]
        return "nobody could be sent at it: " + ", ".join("%s %d" % q for q in s)
    f = sorted(((k, v["n"] if isinstance(v, dict) else v) for k, v in r["fails"].items()), key=lambda x: -x[1])[:3]
    return ", ".join("%s %d" % (re.sub(r"^fell: (.*)", lambda m: m.group(1)[0].lower() + m.group(1)[1:] + ", and fell", k), n) for k, n in f) or "no reason is in the rows"


SHAKEN = "Shift them by up to a tenth of a second, as hands would, and check that most lines still land. (PROMPT.md, condition 5)"


def sets_table(folder, level, sim):
    """The fixed sets of lines with presses up to 0.1 s off (planned.sh, windows.sh: research/prove/windows), and beside each the same with hands that go through the game's help."""
    sets = merge.sets_of(folder, level, sim) if folder and os.path.isdir(folder) else {}
    if not sets:
        return []
    t = ["# Condition 5: the lines with hands that are off", "", "> " + SHAKEN, "", "| the fixed set of lines | pressed by | lines that land in more than half of their plays, pressed where he gets to the place | of all plays | ... pressed by the clock | of all plays |", "|---|---|---|---|---|---|"]
    same = True
    for k in ("planned", "found"):
        alone = sets.get(k)
        for more, who in (("", "hands alone"), (merge.THROUGH_HELP, "through the game's help")):
            r = sets.get(k + more)
            if not r:
                continue
            if more and alone and r.get("set_name") != alone.get("set_name"):
                same = False
                who += ", ANOTHER SET, not to be compared"
            cells = []
            for key, h in (("lines_that_land_mostly", "sight"), ("lines_that_land_mostly_by_the_clock", "steered")):
                a, b = r[key]
                cells += ["**%d of %d** (%s)" % (a, b, "most" if 2 * a > b else "NOT most"), "%.0f %%" % (100.0 * r.get("line", {}).get(h, 0.0))]
            t.append("| %s%s | %s | %s |" % (k, " (set %s)" % r["set_name"] if r.get("set_name") else "", who, " | ".join(cells)))
    return t + ["", "Every press and release by itself up to 0.1 s early or late (20 plays a line); " + ("the two rows of a set are the same lines, the same shifts and the same rule." if same else
                "rows of sets with different names are different lines and are not to be compared.") + " The windows of single presses: research/prove/windows.", ""]


def same_by_identity(work, level, sim, before):
    t = ["## Which of these numbers are the same by identity, and which need this run", "",
         "- Read from the level, nothing is driven: the same as long as the level's key `%s` (md5 of col.bin, edges.json, meta.json) is: triangles, things, places, rims, seams, low ends of sides; edges, metres, places on them; how thick the wood of the trees is. What is seen against what is solid (F) needs the same picture as well." % level,
         "- Driven on the simulation: the same by identity as long as the simulation's key `%s` and the level's are (the programs are deterministic: the same seed is the same run, on this engine and this Mac): places got to, every run of A, every flight of B, the walls, standing, the wild players, each play of a fixed line, each run of a bot by its number. On another key they need the run: this page is of this key only." % sim,
         "- Stopped by the clock, so another number each time however the keys are: how many lines C finds and tries, how many runs D plays and breeds. What they are judged by is told with that number.",
         "- The body's, not the simulation's: the falls on every square metre and the game's own session (they need the session's files of the same commit, tools/prove/sim_files.py)."]
    if before:
        t += ["- " + x + "." for x in identity.text(identity.compare(before, work), "`%s`" % os.path.basename(os.path.dirname(os.path.abspath(before)) if os.path.basename(os.path.abspath(before)) == "out" else os.path.abspath(before)))]
    return t + [""]


def page(work, level, sim, command, words, what, trees="", unreached=None, sets=(), laid_open=(), before="", decided=None):
    sv, S = rows_of(work, "surf", "chunk", level, sim)
    ev, E = rows_of(work, "edges", "id", level, sim)
    d = {"level": level, "sim": sim, "what": what, "made": time.strftime("%Y-%m-%d %H:%M"), "surfaces_programs": sv, "edges_programs": ev}
    out, notes = [], []

    decided = dict(decided or {})

    def put(head, a, b):
        # (the numbers stay; who decided what is said after them)
        w = decided.pop(head, "")
        out.append("| %s | %s%s | %s |" % (head, a, " **DECIDED:** " + w if w else "", b))

    # --- what there is
    if S:
        s0 = S[0]
        log = ""
        for f in sorted(os.listdir(work)):
            if f.startswith("log_surfaces") and "triangles" in open(os.path.join(work, f), errors="replace").read():
                log = open(os.path.join(work, f), errors="replace").read()
        m = re.search(r"level %s sim %s: (\d+) triangles, (\d+) objects" % (level, sim), log)
        tri, obj = s0.get("all_triangles", int(m.group(1)) if m else None), s0.get("all_objects", int(m.group(2)) if m else None)
        done = sum(r["patches"] for r in S)
        reached = sum(r["reached"] for r in S)
        runs = collections.Counter()
        failed = collections.Counter()
        missed = collections.Counter()
        for r in S:
            runs.update(r["runs"])
            for c, k in r["failed"].items():
                failed[c] += sum(k.values())
            for q in r["missed"]:
                missed[" and ".join(sorted(set(re.sub(r" by .*", "", k) for k in q["reasons"])) or ["tried %d times, never near" % q["tried"]])] += 1
        n_runs = sum(runs.values())
        rate = by_rate(runs)
        same = [sum(r["same_fps"][i] for r in S) for i in (0, 1)]
        ang = s0.get("angles")
        spd = s0.get("speeds")
        d["surfaces"] = {"triangles": tri, "objects": obj, "places": s0["all_patches"], "places_driven_at": done, "reached": reached, "runs": n_runs, "runs_by_fps": dict(rate), "secs": sum(r["secs"] for r in S), "ticks": sum(r["ticks"] for r in S)}
        what_s = "%s, cut into %s places of about 1 m2 (and %s rims, %s seams of the ground, %s low ends of sides)" % (("%s triangles of %s things" % (num(tri), num(obj))) if tri else "every triangle", num(s0["all_patches"]), num(s0["all_borders"]), num(s0["all_seams"]), num(s0["all_sides"]))
        if done < s0["all_patches"]:
            notes.append("NOT ALL of the surfaces: %d of %d places." % (done, s0["all_patches"]))
        driven_s = "%s of %s places (%.0f %%); got to %s of them; the others, each listed with its reason: %s" % (num(done), num(s0["all_patches"]), 100.0 * done / s0["all_patches"], num(reached), ", ".join("%s %d" % q for q in missed.most_common(4)) or "none")
        ways_s = "each place: %s by %s, through the air (every third of them in the middle of an ollie) and rolled at it; rolled over it 4 ways at %s; with hands that mash at 30 and at 120" % (
            "%d angles (%s degrees)" % (len(ang), ", ".join(short(x) for x in ang)) if ang else "5 angles", "%d speeds (%s m/s)" % (len(spd), ", ".join(short(x) for x in spd)) if spd else "3 speeds", "each speed") + "; on average %.1f runs at each place" % (n_runs / max(reached, 1))
        # (what only a start by the program can have is not "passed through": tools/prove/unreached.py says which and why)
        apart = [g for g in (unreached or {}).get("groups", []) if g["unreached"] and g["check"] in THROUGH]
        # (they stay in what is passed through: it is said beside the number which of them nobody could have, and not instead of it: main, Nov 29)
        excused = 0
        for c in {g["check"] for g in apart}:
            # (runs, not hits: a run that hit something else of the same kind that somebody could have had is not excused)
            runs_of = lambda q: {tuple(x) for x in q.get("runs", [])}
            stay = set().union(*[runs_of(g) for g in (unreached or {}).get("groups", []) if g["check"] == c and not g["unreached"]] or [set()])
            mine = [g for g in apart if g["check"] == c]
            if all("runs" in g for g in mine):
                excused += len(set().union(*[runs_of(g) for g in mine]) - stay)
            else:
                excused += sum(g["n"] for g in mine)
        through = sum(failed[c] for c in THROUGH)
        drawn = sum(failed[c] for c in DRAWN)
        tops = sum(n for c, n in failed.items() if c.startswith(merge.TREE))
        d["surfaces"].update({"passed_through": through, "passed_through_as_drawn": drawn, "passed_through_only_by_the_program": excused, "in_trees_tops": tops, "kinds": {c: failed[c] for c in THROUGH + DRAWN}})
        through_s = "**%d** of %s runs (%s)%s; **%d** of %s runs as drawn%s; in trees' tops %d, told and not judged" % (
            through, num(n_runs), ", ".join("%s %d" % (c, failed[c]) for c in THROUGH if failed[c]) or "body, board, legs, all that is simulated",
            "; %d of them only where the program puts him: nobody in C and D had the height for it (the row below)" % excused if excused else "",
            drawn, num(n_runs), " (%s)" % ", ".join("%s %d" % (c, failed[c]) for c in DRAWN if failed[c]) if drawn else "", tops)
    else:
        what_s = driven_s = ways_s = through_s = "not run"
        apart = []
        rate, same, n_runs, failed, S_list = collections.Counter(), [0, 0], 0, {}, []
        notes.append("NOT ALL: surfaces were not driven at.")
    if E:
        e0 = E[0]
        pts, length = sum(r["points"] for r in E), sum(r["length"] for r in E)
        all_e = e0.get("all_edges", len(E))
        tries = [sum(r["tries"].get("all", [0, 0, 0])[i] for r in E) for i in (0, 1)]
        fps = {k: [sum(r["tries"].get("fps " + k, [0, 0, 0])[i] for r in E) for i in (0, 1)] for k in ("30", "120")}
        ang, spd = e0.get("angles"), e0.get("speeds")
        worse = [r for r in E if r["verdict"] in ("sometimes", "rarely")]
        never = [r for r in E if r["verdict"] in ("never", "untried")]
        whole = [sum(r["full"][k] for r in E) for k in ("good", "n")]
        high = [sum(r.get("lock_stats", {}).get(k, 0) for r in E) for k in ("bar_high", "bars")]
        most = max([r.get("lock_stats", {}).get("bar_high_max", 0.0) for r in E] + [0.0])
        over = collections.Counter()
        for r in E:
            for k in ("lock height over 0.10 m", "lock height over 0.12 m"):
                over[k] += r["faults"].get(k, {"n": 0})["n"]
        gone = collections.Counter()
        for r in E:
            for k, v in r["faults"].items():
                if k.split("|")[0] in THROUGH:
                    gone[k] += v["n"]
        d["edges"] = {"edges": all_e, "driven_at": len(E), "points": pts, "metres": round(length, 1), "flights": tries[0], "locked": tries[1], "fps": fps, "verdicts": dict(collections.Counter(r["verdict"] for r in E)), "never": ["%s/%s" % (r["zone"], r["name"]) for r in never], "passed_through": sum(gone.values()), "bars_from_10_to_12_cm": high[0], "locks_on_bars": high[1], "over_ledges_from_over_10_cm": over["lock height over 0.10 m"], "over_bars_from_over_12_cm": over["lock height over 0.12 m"], "whole_length": whole, "secs": sum(r["secs"] for r in E)}
        if len(E) < all_e:
            notes.append("NOT ALL of the edges: %d of %d." % (len(E), all_e))
        what_e = "%d edges (rails, ledges, kerbs, copings), %s m, every 1.5 m of them a place: %s" % (all_e, num(int(length)), num(pts))
        driven_e = "%d of %d (%.0f %%)" % (len(E), all_e, 100.0 * len(E) / all_e)
        ways_e = "each place, both ways and from both sides: %s by %s, falling at three speeds or in an ollie" % (
            "%d angles (%s degrees)" % (len(ang), ", ".join(short(x) for x in ang)) if ang else "5 angles", "%d speeds (%s m/s)" % (len(spd), ", ".join(short(x) for x in spd)) if spd else "3 speeds") + "; on average %.0f flights at each edge, and %d of %d ground the whole length both ways" % (tries[0] / max(len(E), 1), whole[0], whole[1])
        through_e = "**%d** in %s flights%s" % (sum(gone.values()), num(tries[0]), (" (" + ", ".join("%s %d" % q for q in gone.most_common(3)) + ")") if gone else "")
        ground_e = "**%d**%s; %d of %d lock in at least nine of ten flights%s" % (len(never), (": " + "; ".join("%s/%s (%s)" % (r["zone"], r["name"], why_not(r, words)) for r in never)) if never else "", len(E) - len(worse) - len(never), len(E), ("; less often: " + "; ".join("%s/%s %.0f %% of %d (%s)" % (r["zone"], r["name"], 100.0 * r["rate"], r["tries"]["all"][0], why_not(r, words)) for r in worse)) if worse else "")
        high_e = "**%d** of %s locks on bars from between 0.10 and 0.12 m (at most %.3f m), with a truck on the bar first; over bars higher than 0.12 m %d; over ledges, kerbs and copings %d" % (high[0], num(high[1]), most, over["lock height over 0.12 m"], over["lock height over 0.10 m"])
    else:
        high_e = "not run"
        what_e = driven_e = ways_e = through_e = ground_e = "not run"
        tries, fps = [0, 0], {"30": [0, 0], "120": [0, 0]}
        notes.append("NOT ALL: edges were not driven at.")
    # --- the table
    out += ["# Condition 2: every surface and every edge", "", "> " + WORDS, ""]
    for n in notes:
        out.append("**%s**" % n)
    if notes:
        out.append("")
    out += ["| | surfaces | edges |", "|---|---|---|"]
    put("Read from the level", what_s, what_e)
    put("Driven at", driven_s, driven_e)
    put("From how many angles and speeds", ways_s, ways_e)
    put("Runs at 30 frames a second", "%s (hands that mash)" % num(rate["30"]), "%s flights, %s locked (%.1f %%)" % (num(fps["30"][0]), num(fps["30"][1]), 100.0 * fps["30"][1] / max(fps["30"][0], 1)))
    put("Runs at 120 frames a second", "%s (hands that mash)" % num(rate["120"]), "%s flights, %s locked (%.1f %%)" % (num(fps["120"][0]), num(fps["120"][1]), 100.0 * fps["120"][1] / max(fps["120"][0], 1)))
    put("Runs with the hands still", "%s (the rate cannot matter: %d of them again at 30 frames a second, %d came out another way)" % (num(rate["any"]), same[0], same[1]), "-")
    put("Passed through", through_s, through_e)
    if S:
        put("In the trees' crowns", crowns.sentence(crowns.count(S, crowns.Wood(trees))) if os.path.exists(os.path.join(trees, "col.bin")) else "the level (col.bin) is not there to be looked at: %s" % trees, "walls and falls: in the summary")
    in_trees = sum(r.get("falls", {}).get("Caught in the tree", 0) for r in S) if S else 0
    if in_trees:
        cf = crown_report.falls(work)
        put("Caught in a tree", "%s runs fell where they touched a tree (nobody skates one; most of them were begun on a bough by the program). A looks at him until two ticks past the fall; how his body falls out of a tree is %s" % (
            num(in_trees), "looked at by itself: " + crown_report.falls_text(cf)[0] if cf["falls"] else "not looked at here (prove_crown_falls.gd)"), "-")
    if S and apart:
        put("Only where the program puts him", "; ".join("%s %d: %s (needs %s m of speed and height together, the most anybody had near there %s; could.py, %.1f m margin: %d of %d could%s)" % (
            g["check"], g["n"], g["object"], g["needs"], ("%s m" % g["most"]) if g["most"] is not None else "nobody was ever there", (unreached or {}).get("margin", 0.5), g["could"], g["examples"],
            "; no surface is crossed, he falls off a place nobody gets to" if g["check"] in ("below", "inside") else "; a surface IS crossed there, at a speed nobody has") for g in apart), "-")
    if E and any(r.get("ground", {}).get("n") for r in E):
        gn, gl = sum(r["ground"]["n"] for r in E), sum(r["ground"]["locked"] for r in E)
        gs = sum(sum(r["ground"]["skips"].values()) for r in E)
        gf = collections.Counter()
        for r in E:
            for k, q in r["ground"]["fails"].items():
                gf[k] += q["n"]
        put("From the ground", "-", "**%d of %d** (%.1f %%) of tries from the ground lock: 5 m of run-up, an ollie, LOCK (the flights above begin placed in the air); %s more had no room or no ground before it%s" % (
            gl, gn, 100.0 * gl / max(gn, 1), num(gs), "; what came instead: " + ", ".join("%s %d" % q for q in gf.most_common(5)) if gf else ""))
    put("Edges that should grind and did not", "-", ground_e)
    put("Taken from higher than 0.10 m", "-", high_e)
    put("The command", "`%s`" % command, "the same")
    put("The simulation", "`%s` (md5 of skater_sim.gd, world_query.gd, edge_set.gd), level `%s`; %s" % (sim, level, what), "the same")
    fi = os.path.join(work, "final.txt")
    if os.path.exists(fi):
        line = open(fi).read().strip().replace("|", "/")
        k = re.search(r"key ([0-9a-f]+)", line)
        put("The final commit", "`%s`%s" % (line, " (named; checked before the run: the sources of the copy are that commit's and the simulation's key is this one)" if k and k.group(1) == sim else " **NOT THE KEY OF THE ROWS (`%s`)**" % sim), "the same")
    sc = os.path.join(work, "session_commit.txt")
    if os.path.exists(sc):
        put("E's session and falls", "driven on the session code of another copy, named by the coordinator: `%s`; the simulation is the same (the key above)" % "; ".join(open(sc).read().split("\n")).strip("; ").replace("|", "/"), "in the summary")
    put("The time it took", "%s of one processor" % secs(d.get("surfaces", {}).get("secs", 0)), "%s of one processor" % secs(d.get("edges", {}).get("secs", 0)))
    out.append("")
    for k, w in decided.items():
        out += ["**DECIDED** (there is no row \"%s\" on this page): %s" % (k, w), ""]
    # --- whatever was passed through, one by one
    lines = []
    for head, R in (("surf", S), ("edges", E)):
        by = collections.OrderedDict()
        for r in R:
            for k, v in r["faults"].items():
                c, who = (k.split("|") + [""])[:2]
                if head == "surf" and (c, who) in {(g["check"], g["object"]) for g in apart}:
                    continue
                if c in THROUGH + DRAWN:
                    q = by.setdefault((c, who or "%s/%s" % (r.get("zone", ""), r.get("name", ""))), [0, None])
                    q[0] += v["n"]
                    if q[1] is None and v.get("examples"):
                        q[1] = v["examples"][0]
        for (c, who), (n, e) in sorted(by.items(), key=lambda x: (THROUGH + DRAWN).index(x[0][0])):
            at = begun = ""
            if e:
                at = " at (%s)" % ", ".join("%.1f" % v for v in fails.vec(e["fault"].get("pos", e["run"]["pos"])))
                begun = ", begun at %.1f m/s" % (sum(v * v for v in fails.vec(e["run"]["vel"])) ** 0.5)
            lines.append("- %s %d x: %s%s%s" % (c, n, who, at, begun))
    if lines:
        out += ["What was passed through, one by one (the full list with the hands: `tools/prove/fails.py`):", ""] + lines + [""]
    if laid_open:
        out += ["## The runs that went through, one by one", ""] + list(laid_open) + [""]
    out += sets
    out += same_by_identity(work, level, sim, before)
    out += ["Made by `tools/prove/first_page.py` on %s from the rows in `%s`. Nothing in it is typed by hand." % (d["made"], os.path.basename(os.path.abspath(work)))]
    return "\n".join(out) + "\n", d


def main(argv=None):
    a = argparse.ArgumentParser()
    a.add_argument("--work", required=True)
    a.add_argument("--out", required=True)
    a.add_argument("--command", default="zsh tools/prove/full.sh DEST")
    a.add_argument("--why", default="")
    a.add_argument("--unreached", default="", help="what tools/prove/unreached.py wrote with --out")
    a.add_argument("--trees", default="", help="the folder with col.bin and col.json (the frozen copy's level; without it: the one beside the rows, else the game's)")
    a.add_argument("--decided", default="", help="lines  ROW: who decided what")
    a.add_argument("--before", default="", help="the rows of another run: how many rows give the same numbers to the last one")
    a.add_argument("--through", default="", help="what tools/prove/through.py wrote with --out")
    a.add_argument("--sets", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "research", "prove", "windows"), help="where the reports on the fixed sets of lines are")
    a.add_argument("--level")
    a.add_argument("--sim")
    a = a.parse_args(argv)
    level, sim = a.level, a.sim
    if not level:
        level, sim = merge.newest(a.work, ("surf", "edges"))
    if not level:
        sys.exit("nothing to read in " + a.work)
    words = {}
    if a.why:
        for l in open(a.why):
            if ": " in l:
                k, v = l.strip().split(": ", 1)
                words[k] = v
    what = open(os.path.join(a.work, "what.txt")).read().strip() if os.path.exists(os.path.join(a.work, "what.txt")) else "of which copy is not said"
    trees = a.trees
    if not trees:
        here = [os.path.join(a.work, "..", "level"), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "level")]
        trees = next((x for x in here if os.path.exists(os.path.join(x, "col.bin"))), here[0])
    u = a.unreached or (os.path.join(a.work, "unreached.json") if os.path.exists(os.path.join(a.work, "unreached.json")) else "")
    text, d = page(a.work, level, sim, a.command, words, what, trees, json.load(open(u)) if u else None, sets_table(a.sets, level, sim), open(a.through).read().rstrip("\n").split("\n") if a.through else (), a.before,
                   dict(l.strip().split(": ", 1) for l in open(a.decided) if ": " in l and not l.startswith("#")) if a.decided else None)
    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, "first_page.md"), "w") as f:
        f.write(text)
    with open(os.path.join(a.out, "first_page.json"), "w") as f:
        json.dump(d, f, indent=1)
    print(text)


if __name__ == "__main__":
    main()
