#!/usr/bin/env python3
"""Why lines do not land with hands that are off: the rows of why_lines.gd put together, the worst cause first.
  tools/prove/why.py FOLDER [--hands sight|steered] [--out FILE.txt]
A cause: the press or release that did it (early or late), the kind of trick it was on the way to, what went wrong; how many plays, in how many lines; how far
it may be off (ms) before it does; what had happened before it and what comes after it on the tape (ms)."""
import collections, glob, json, os, re, statistics, sys

TICK = 1000.0 / 120.0


def read(folder, hands):
    by = collections.defaultdict(list)
    for f in glob.glob(os.path.join(folder, "why_*_%s_v*_*of*.jsonl" % hands)):
        by[re.search(r"_v([0-9a-f]+)_\d+of\d+\.jsonl$", f).group(1)].append(f)
    if not by:
        return []
    v = max(by, key=lambda k: max(os.path.getmtime(f) for f in by[k]))
    rows = {}
    for f in by[v]:
        for l in open(f):
            try:
                r = json.loads(l)
            except ValueError:
                continue
            rows[r["i"]] = r
    return [rows[i] for i in sorted(rows)]


def ms(t):
    return int(round(t * TICK))


def label(g):
    return "%s %s" % (g["press"], "early" if g["by"] < 0 else "late")


def together(rows):
    got = {}
    plays = 0
    for r in rows:
        plays += int(r.get("left_out") or 0)
        for c in r["causes"]:
            plays += c["plays"]
            k = (" + ".join(label(g) for g in c["guilty"]) or "(nothing moved alone does it)", c["kind"], c["what"])
            q = got.setdefault(k, {"press": k[0], "kind": k[1], "what": k[2], "plays": 0, "keys": collections.Counter(), "room_ms": [], "by_ms": [], "was": collections.Counter(), "next": collections.Counter(), "names": collections.Counter(), "eg": []})
            q["plays"] += c["plays"]
            q["keys"][r["key"]] += c["plays"]
            q["names"][c.get("name", "")] += c["plays"]
            q["eg"].append({"key": r["key"], "play": c["play"], "trick": c["trick"] + 1})
            if len(c["guilty"]) == 1:
                g = c["guilty"][0]
                q["room_ms"].append(ms(abs(g["room"])))
                q["by_ms"].append(ms(abs(g["by"])))
                q["was"]["%s %d ms before" % (g["was"][0], ms(g["was"][1]))] += 1
                q["next"]["%s %d ms after" % (g["next"][0], ms(g["next"][1]))] += 1
    causes = sorted(got.values(), key=lambda q: -q["plays"])
    for q in causes:
        q["lines"] = len(q["keys"])
        q["room_ms"].sort()
    single = collections.Counter()
    for q in causes:
        single[q["press"]] += q["plays"]
    # by the buttons that were off, each once, whether early or late
    buttons = {}
    for r in rows:
        for c in r["causes"]:
            gs = {g["press"]: "early" if g["by"] < 0 else "late" for g in c["guilty"]}
            k = " + ".join(sorted(gs)) or "(nothing moved alone does it)"
            q = buttons.setdefault(k, {"buttons": k, "plays": 0, "keys": set(), "when": collections.Counter(), "what": collections.Counter()})
            q["plays"] += c["plays"]
            q["keys"].add(r["key"])
            q["when"][", ".join(gs[x] for x in sorted(gs))] += c["plays"]
            q["what"][c["what"]] += c["plays"]
    by_buttons = []
    for q in sorted(buttons.values(), key=lambda q: -q["plays"]):
        by_buttons.append({"buttons": q["buttons"], "plays": q["plays"], "lines": len(q["keys"]), "when": q["when"].most_common(), "what": q["what"].most_common()})
    return {"lines": len(rows), "not mostly": len([r for r in rows if r["of"][0] * 2 <= r["of"][1]]), "plays": plays, "causes": causes, "by_press": single.most_common(), "by_buttons": by_buttons, "rows": rows}


def tell(res, most=40):
    t = ["%d lines; %d of them land in half of their plays or less; of these %d plays that did not land were looked into" % (res["lines"], res["not mostly"], res["plays"]), "", "the press or presses that did it, all kinds of tricks together:"]
    for k, n in res["by_press"][:20]:
        t.append("  %4d plays  %s" % (n, k))
    t += ["", "by the buttons that were off, early or late (a jump and its flick together are one):"]
    for q in res["by_buttons"][:24]:
        t.append("  %d of %d plays (%.0f%%) in %d lines  %s   (%s)   %s" % (q["plays"], res["plays"], 100.0 * q["plays"] / max(res["plays"], 1), q["lines"], q["buttons"], "; ".join("%s %d" % x for x in q["when"][:4]), "; ".join("%s %d" % x for x in q["what"][:4])))
    t += ["", "by press, trick and what went wrong:"]
    for q in res["causes"][:most]:
        t.append("  %d plays in %d lines  %s, on the way to a %s: %s" % (q["plays"], q["lines"], q["press"], q["kind"], q["what"]))
        if q["room_ms"]:
            t.append("        may be off by %d ms (middle; %s); was off by %d; on the tape: %s; %s" % (statistics.median(q["room_ms"]), " ".join(str(x) for x in q["room_ms"][:12]), statistics.median(q["by_ms"]), ", ".join(k for k, _ in q["was"].most_common(3)), ", ".join(k for k, _ in q["next"].most_common(3))))
        t.append("        %s; e.g. --key \"%s\" --play %d; lines: %s" % (", ".join("%s %d" % kv for kv in q["names"].most_common(3)), q["eg"][0]["key"], q["eg"][0]["play"], ", ".join("%s (%d)" % kv for kv in q["keys"].most_common(6))))
    t += ["", "line by line:"]
    for r in sorted(res["rows"], key=lambda r: r["of"][0]):
        if r["of"][0] * 2 <= r["of"][1]:
            t.append("  %-40s %2d of %d  (%d obstacles, %d tricks, %.0f s)  %s" % (r["key"], r["of"][0], r["of"][1], r["spots"], r["tricks"], r["secs"], "; ".join("%d x trick %d %s: %s" % (c["plays"], c["trick"] + 1, " + ".join("%s by %d (room %d)" % (g["press"], ms(g["by"]), ms(abs(g["room"]))) for g in c["guilty"]), c["what"]) for c in r["causes"])))
    return "\n".join(t) + "\n"


if __name__ == "__main__":
    a = sys.argv[1:]
    hands = a[a.index("--hands") + 1] if "--hands" in a else "sight"
    text = tell(together(read(a[0], hands)))
    if "--out" in a:
        open(a[a.index("--out") + 1], "w").write(text)
    print(text)
