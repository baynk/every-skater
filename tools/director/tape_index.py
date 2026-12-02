#!/usr/bin/env python3
"""What is on every tape that exists, second by second (trick, thing, light), and a way to find ten seconds of a kind in it, without knowing what stands beside them.

    python3 tools/director/tape_index.py list LIST.txt                      what tapes there are (NAME<tab>FILE a line; SOURCES below), for tape_seconds.gd
    python3 tools/director/tape_index.py lines jitter_set_found_X.json.gz work/director2/index_lines      the prover's found lines as files (before list)
    python3 tools/director/tape_index.py mark NEW.jsonl OLD.jsonl OUT.jsonl beside the list of the game they were played on: how far each is the same ride (an old tape on a newer game)
    python3 tools/director/tape_index.py text INDEX.jsonl DIR               DIR/NAME.txt: every second of every tape; DIR/README.txt
    python3 tools/director/tape_index.py find INDEX.jsonl [what is wanted]  ten seconds that are so; every match with its seconds told

    python3 tools/director/tape_index.py kinds INDEX.jsonl OUT.txt                 the page of kinds: for every kind of moment the first six in the drawn order
    python3 tools/director/tape_index.py choose INDEX.jsonl PICKS.json CHOICE.json SPEC.json MOMENTS.json      what pairs_films.py draws from: PICKS.json is of who has picked
                           theirs ({"pairs": [{"id", "what", "theirs": {"film", "start", "crop"}, "hide": [...]}]}), CHOICE.json of who has matched ours ({"p01": "NAME:START", ...})

What is wanted (all of it has to be so):
    --has KIND[+KIND...]   a trick that is all of these (more than once: each one). Kinds: grind manual wallride revert flip grab spin (360 and more) ollie;
                           on what: ledge rail hubba stairs bank quarter bowl hip pipe wall pad kicker bump gap; big (1 s in the air and more), drop (1.5 m down and more),
                           far (6 m and more), wall_air (out of a ramp or a wall)
    --word WORD            a trick with that word in its name (Smith, Kickflip, 50-50, ...)
    --on NAME              a trick on that thing
    --not KIND[+KIND...]   no such trick
    --tricks A:B           from A to B tricks in it
    --light sun|shade|roof most of it is in that light
    --sun into|with        riding into the sun, or with it behind
    --zone NAME            most of it is there (a part of the name will do)
    --speed A:B            m/s in the middle of it
    --high M               he is M metres over the ground at some time in it (--low M: never more)
    --fall yes             with a fall (otherwise there is none in it)
    --tape PART            only tapes with that in their name (ten film player critic moment line)
    --keys yes             only what was skated with keys
    --secs 10  --n 12      how long, how many at most
    --used NAME:START,...  already taken: nothing within ten seconds of it
What fits equally well comes in an order drawn from its name (a checksum): no taste, and the same every time. First come those in which no trick is cut off at the edges.
"""
import argparse
import base64
import glob
import gzip
import hashlib
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import moments_list as told

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MAIN = "."
# (kind of tape, files): what is on it is played on the game that is asked, so only tapes of the frozen simulation say what they said
SOURCES = [
    ("ten", ROOT + "/rounds/04/director/ten/s_*.json"),
    ("ten3", ROOT + "/rounds/03/ten_runs/tapes/s_*.json"),
    ("keys", ROOT + "/rounds/04/director/keys*/*_keys.json"),
    ("more", ROOT + "/work/director2/keysF/more/s_*.json"),
    ("ten_off", ROOT + "/rounds/02/director/ten/s_*.json"),
    ("film", ROOT + "/rounds/02/director/fz/film*_0.json"),
    ("moment", ROOT + "/rounds/02/director/m44/m*.json"),
    ("critic", MAIN + "/rounds/03/critic/tapes/run_0[1-8].json"),
    ("line", ROOT + "/work/director2/index_lines/found_*.json"),
    # (the fresh persons of the screens' helper, and the player and the critic of round 4 when they have played)
    ("person", MAIN + "/work/screens2/person*/tapes/run_*.json"),
    ("player4", MAIN + "/rounds/04/player/tapes/run_*.json"),
    ("critic4", MAIN + "/rounds/04/critic/tapes/run_*.json"),
    # (the fresh player of round 3, got again from the keys as far as it is exactly what was played: replay_keys.py)
    ("player", ROOT + "/rounds/04/director/player_tapes/exact/run_*.json"),
]


def air_of(r, t):
    return next((a for a in r["airs"] if abs(a[0] - t["t1"]) < 0.08), None)


def kinds(r, t):
    k = set(t["is"])
    a = air_of(r, t) if t["kind"] == "air" else None
    if a:
        if a[1] >= 1.0:
            k.add("big")
        if a[3] >= 1.5:
            k.add("drop")
        if a[7] >= 6.0:
            k.add("far")
        if a[6]:
            k.add("wall_air")
    return k


OFF = 0.15                                      # m: so far from where he was in that second on the other game, he is elsewhere


def mark(rows, old):
    """Beside the list of the game they were played on: how far each is the same ride (same_to: None for all of it, or the last whole second), where that list has it."""
    by = {r["file"]: r for r in old}
    for r in rows:
        o = by.get(r["file"])
        if o is None:
            continue
        r["same_to"] = None
        for k in range(max(len(r["sec"]), len(o["sec"]))):
            if k >= len(r["sec"]) or k >= len(o["sec"]) or max((abs(a - b) for a, b in zip(r["sec"][k]["pos"], o["sec"][k]["pos"])), default=0.0) > OFF:
                r["same_to"] = max(k - 1, 0)
                break


def same_here(r):
    """Is it here the run that was played? (What pays a little more or less by the score's rules is.)"""
    if "same_to" in r:
        return r["same_to"] is None or r["same_to"] >= 10
    if r["said"] >= 0 and abs(r["total"] - r["said"]) > 0.02 * max(r["said"], 1):
        return False
    return "downs" not in r or r["falls"] - r["downs"] in (0, 1)


def lines(r):
    L = ["%s: %s, %d points, %d falls, %d tricks%s" % (r["tape"], r["file"], r["total"], r["falls"], len(r["tricks"]), ", skated with keys" if r.get("keys") else "")]
    if r["said"] >= 0 and r["total"] != r["said"]:
        L.append("(the file says %d: it pays %d here)" % (r["said"], r["total"]))
    if r.get("same_to") is not None and same_here(r):
        L.append("(what was played up to second %d; after it it is another run here)" % r["same_to"])
    if not same_here(r):
        L.append("(ANOTHER RUN here than the one that was played: %d points where the file says %s, %d falls where he got up %s times)" % (r["total"], r["said"], r["falls"], r.get("downs", "?")))
    L.append("%4s  %-22s %-12s %-9s %5s %5s  %s" % ("s", "where", "light", "does", "m/s", "high", "tricks that begin in it (seconds from here; what it is)"))
    for k, q in enumerate(r["sec"]):
        words = []
        for t in r["tricks"]:
            if k <= t["t0"] < k + 1:
                words.append("+%.1f %s [%s]" % (t["t0"] - k, told.told(r, t), " ".join(sorted(kinds(r, t)))))
            elif t["t0"] < k < t["t1"] - 0.05:
                words.append("%s (goes on)" % t["name"])
        words += ["FALLS at %.1f: %s" % tuple(f) for f in r["fell"] if k <= f[0] < k + 1]
        light = q["light"] + ("" if q["light_part"] >= 0.8 else " partly") + (" >" if q["into_sun"] > 0.5 else " <" if q["into_sun"] < -0.5 else "")
        L.append("%4d  %-22s %-12s %-9s %5.1f %5s  %s" % (k, q["zone"][:22], light, q["doing"], q["v"], "%.1f" % q["high"] if q["high"] > 0.2 else "", "; ".join(words)))
    L.append("(light: > he rides into the sun, < it is behind him; high: m over the ground while in the air)")
    return L


def asked(argv):
    ap = argparse.ArgumentParser(add_help=False)
    for k in ("has", "word", "on", "not", "zone", "tape"):
        ap.add_argument("--" + k, action="append", default=[], dest=k + "_")
    for k in ("tricks", "speed"):
        ap.add_argument("--" + k, default="", dest=k)
    ap.add_argument("--light", default="")
    ap.add_argument("--sun", default="")
    ap.add_argument("--high", type=float, default=0.0)
    ap.add_argument("--low", type=float, default=0.0)
    ap.add_argument("--fall", default="")
    ap.add_argument("--keys", default="")
    ap.add_argument("--secs", type=float, default=10.0)
    ap.add_argument("--n", type=int, default=12)
    ap.add_argument("--used", default="")
    return ap.parse_args(argv)


def between(text, lo, hi):
    if not text:
        return lo, hi
    a, b = text.split(":")
    return float(a or lo), float(b or hi)


def window(r, start, secs):
    """What is in these seconds."""
    end = start + secs
    inside = [t for t in r["tricks"] if t["t0"] >= start and t["t1"] <= end and t["full"] >= 10]
    cut = [t for t in r["tricks"] if t["full"] >= 10 and (t["t0"] < start < t["t1"] - 0.05 or t["t0"] + 0.05 < end < t["t1"])]
    sec = r["sec"][int(start):int(end + 0.999)]
    n = max(len(sec), 1)
    most = lambda key: max({q[key] for q in sec} or {""}, key=lambda v: (sum(q[key] == v for q in sec), v))
    return {"tape": r["tape"], "file": r["file"], "start": start, "secs": secs, "in": inside, "cut": len(cut), "cut_off": cut, "tricks": len(inside), "light": most("light"), "zone": most("zone"),
            "light_part": sum(q["light"] == most("light") for q in sec) / n, "zone_part": sum(q["zone"] == most("zone") for q in sec) / n, "zones": {q["zone"]: sum(p["zone"] == q["zone"] for p in sec) / n for q in sec},
            "lights": {q["light"]: sum(p["light"] == q["light"] for p in sec) / n for q in sec},
            "v": sum(q["v"] for q in sec) / n, "high": max((q["high"] for q in sec), default=0.0), "into_sun": sum(q["into_sun"] for q in sec) / n, "falls": [f for f in r["fell"] if start <= f[0] < end],
            "stands": sum(q["doing"] in ("stands",) for q in sec)}


def fits(r, w, q):
    has = [kinds(r, t) for t in w["in"]]
    one = lambda spec, of=has: any(set(spec.split("+")) <= k for k in of)
    all_of_it = has + [kinds(r, t) for t in w["cut_off"]]
    names = " | ".join(t["name"] for t in w["in"])
    lo, hi = between(q.tricks, 0, 99)
    vlo, vhi = between(q.speed, 0, 99)
    return (all(one(s) for s in q.has_) and not any(one(s, all_of_it) for s in q.not_) and all(s.lower() in names.lower() for s in q.word_)
            and all(any(s.lower() in (t["what"] + " " + t["name"]).lower() for t in w["in"]) for s in q.on_)
            and lo <= w["tricks"] <= hi and vlo <= w["v"] <= vhi and (not q.light or w["lights"].get(q.light, 0.0) >= 0.6)
            and (not q.zone_ or all(sum(p for z, p in w["zones"].items() if s.lower() in z.lower()) >= 0.5 for s in q.zone_))
            and (not q.sun or (w["into_sun"] > 0.35 if q.sun == "into" else w["into_sun"] < -0.35))
            and w["high"] >= q.high and (not q.low or w["high"] <= q.low) and bool(w["falls"]) == (q.fall == "yes"))


def drawn(w):
    """A place in a row that has nothing to do with what is on it."""
    return hashlib.md5(("%s:%.1f" % (w["tape"], w["start"])).encode()).hexdigest()


def find(rows, q):
    used = [(u.rsplit(":", 1)[0], float(u.rsplit(":", 1)[1])) for u in q.used.split(",") if u]
    got = []
    for r in rows:
        if not same_here(r):
            continue
        if q.tape_ and not any(s in r["tape"] for s in q.tape_) or q.keys == "yes" and not r.get("keys"):
            continue
        for k in range(int(max(0.0, len(r["sec"]) - q.secs) * 2) + 1):
            if r.get("same_to") is not None and k / 2.0 + q.secs > r["same_to"]:
                break
            w = window(r, k / 2.0, q.secs)
            if any(n == r["tape"] and abs(s - w["start"]) < q.secs for n, s in used):
                continue
            if fits(r, w, q):
                got.append(w)
    # (of those that overlap the one in which what was asked for lies most in the middle)
    wanted = [set(s.split("+")) for s in q.has_]

    def off(w):
        r = next(x for x in rows if x["tape"] == w["tape"])
        mids = [(t["t0"] + t["t1"]) / 2.0 for t in w["in"] if not wanted or any(s <= kinds(r, t) for s in wanted)]
        return abs(sum(mids) / len(mids) - w["start"] - q.secs / 2.0) if mids else q.secs
    got.sort(key=lambda w: (w["cut"], round(off(w)), drawn(w)))
    out = []
    for w in got:
        if not any(o["tape"] == w["tape"] and abs(o["start"] - w["start"]) < q.secs for o in out):
            out.append(w)
    # (and these, uncut before cut, in the order that is drawn)
    out.sort(key=lambda w: (w["cut"], drawn(w)))
    if q.has_ or q.word_ or q.on_:
        whole = [w for w in out if w["cut"] == 0]
        out = whole or out
    return out[:q.n]


def tell(w, r):
    L = ["%s from %.1f s: %s (%d %%), %s (%d %%), %.1f m/s, %d tricks, at most %.1f m high%s%s" % (
        w["tape"], w["start"], w["zone"], round(100 * w["zone_part"]), w["light"], round(100 * w["light_part"]), w["v"], w["tricks"], w["high"], ", %d tricks cut off" % w["cut"] if w["cut"] else "", ", into the sun" if w["into_sun"] > 0.35 else ", the sun behind" if w["into_sun"] < -0.35 else "")]
    L += ["     %4.1f  %s [%s]" % (t["t0"] - w["start"], told.told(r, t), " ".join(sorted(kinds(r, t)))) for t in w["in"]]
    L += ["     %4.1f  FALLS: %s" % (f[0] - w["start"], f[1]) for f in w["falls"]]
    return L


# the kinds of moments for the page of kinds (title, what find is asked)
KINDS = [
    ("rolling, nothing or one trick", ["--tricks", "0:1"]),
    ("rolling and one flip on plain ground or over something low", ["--has", "flip", "--tricks", "1:2", "--low", "1.2"]),
    ("a line of four tricks and more, all low", ["--tricks", "4:9", "--low", "1.4"]),
    ("a flip down stairs", ["--has", "flip+stairs"]),
    ("a grind on a rail", ["--has", "grind+rail"]),
    ("a grind on a rail, a flip into it", ["--has", "grind+rail+flip"]),
    ("a grind on a ledge", ["--has", "grind+ledge"]),
    ("a grind down a hubba", ["--has", "grind+hubba"]),
    ("two grinds in ten seconds", ["--has", "grind+ledge", "--has", "grind", "--tricks", "3:6"]),
    ("a manual between two tricks", ["--has", "manual", "--tricks", "3:5"]),
    ("a wallride", ["--has", "wallride"]),
    ("a bank", ["--has", "bank"]),
    ("a gap or a drop", ["--has", "drop"]),
    ("far: six metres and more", ["--has", "far"]),
    ("one big air out of a ramp with a grab", ["--has", "big+wall_air+grab"]),
    ("a spin of 540 and more out of a ramp", ["--has", "wall_air+spin+big"]),
    ("a bowl or a pool", ["--has", "bowl"]),
    ("a bowl under a roof", ["--has", "bowl", "--light", "roof"]),
    ("a quarter and a hip", ["--has", "quarter", "--high", "2.0"]),
    ("a transfer over a hip", ["--has", "hip"]),
    ("a pipe", ["--has", "pipe"]),
    ("from a ramp into the street", ["--has", "wall_air", "--has", "grind"]),
    ("under a roof", ["--light", "roof", "--tricks", "2:6"]),
    ("in the shade", ["--light", "shade", "--tricks", "2:6"]),
    ("riding into the sun", ["--sun", "into", "--tricks", "2:6"]),
    ("fast: more than 8 m/s in the middle of it", ["--speed", "8:99"]),
    ("slow: less than 4 m/s", ["--speed", "0:4", "--tricks", "1:6"]),
    ("a fall", ["--fall", "yes"]),
    ("skated with keys", ["--keys", "yes", "--tricks", "2:6"]),
]


def neutral(rows, n=6):
    """The page of kinds."""
    L = ["What ten seconds there are on the tapes, by kind: the first %d of each in an order drawn from a checksum (tape_index.py find has them all). A number in brackets: how many there are that do not overlap." % n, ""]
    for title, argv in KINDS:
        got = find(rows, asked(argv + ["--n", "999"]))
        L.append("%s (%d)%s" % (title, len(got), "" if got else ": none"))
        for w in got[:n]:
            L.append("    %-28s %-22s %-6s %4.1f m/s  %s" % ("%s:%.1f" % (w["tape"], w["start"]), w["zone"][:22], w["light"], w["v"], "; ".join("%.1f %s%s" % (t["t0"] - w["start"], t["name"], " (%s)" % t["what"] if t["what"] and t["what"] not in t["name"] else "") for t in w["in"]) or "nothing"))
        L.append("")
    return L


LEAD = 0.1                                      # s of film before the tape's first tick (film_moments.py)


def chosen(rows, picks, choice):
    """(spec, moments) for pairs_films.py: PICKS.json of who has picked theirs, {id: "NAME:START"} of who has matched ours."""
    by = {r["tape"]: r for r in rows}
    spec, moments, taken = [], [], []
    for p in picks["pairs"]:
        if p["id"] not in choice:
            raise SystemExit("nothing chosen for " + p["id"])
        name, start = choice[p["id"]].rsplit(":", 1)
        start, secs = float(start), float(p.get("secs", 10.0))
        if name not in by:
            raise SystemExit("%s: no tape called %s" % (p["id"], name))
        r = by[name]
        if start < 0.0 or start + secs > len(r["sec"]) + 0.01:
            raise SystemExit("%s: %s has %d seconds" % (p["id"], name, len(r["sec"])))
        if any(n == name and abs(s - start) < secs for n, s in taken):
            raise SystemExit("%s: these seconds of %s are taken already" % (p["id"], name))
        taken.append((name, start))
        w = window(r, start, secs)
        q = {k: p[k] for k in ("id", "what", "theirs", "secs", "hide", "via") if k in p}
        q["ours"] = {"film": "(not drawn yet)", "start": round(start + LEAD, 3)}
        spec.append(q)
        moments.append({"kind": p["what"], "tape": r["file"], "start": start, "name": name, "second_by_second": tell(w, r)})
    return {"pairs": spec}, moments


def kind_of_file(kind, path):
    """The kind that stands in the name; a person's number goes along."""
    m = re.search(r"/(person\d+)/", path)
    return m.group(1) if kind == "person" and m else kind


def name_of(kind, base, taken):
    n = "%s_%s" % (kind, re.sub(r"_s1_0$", "", base))
    n = re.sub(r"_0$", "", n)
    while n in taken:
        n += "_"
    taken.add(n)
    return n


def line_as_tape(q):
    """A line the prover found (jitter_set_found_*.json.gz), as the game keeps a run."""
    return {"at": {k: q["start"][k] for k in ("pos", "dir", "speed")}, "seconds": 120.0, "total": -1, "tape": base64.b64encode(gzip.decompress(base64.b64decode(q["tape"]))).decode(), "what": "a line the prover found: " + q["key"]}


def found_lines(path, out, least=1200):
    """The found lines that last ten seconds and more, as files."""
    os.makedirs(out, exist_ok=True)
    n = 0
    for k, q in enumerate(json.loads(gzip.open(path).read())["lines"]):
        if q["ticks"] >= least:
            json.dump(line_as_tape(q), open(os.path.join(out, "found_%02d.json" % k), "w"))
            n += 1
    return n


def rows_of(path):
    return [json.loads(q) for q in open(path) if q.strip()]


def tapes():
    out, seen, names = [], set(), set()
    for kind, pattern in SOURCES:
        for p in sorted(glob.glob(pattern)):
            b = os.path.splitext(os.path.basename(p))[0]
            d = json.load(open(p))
            if d["tape"] in seen:
                continue
            seen.add(d["tape"])
            out.append((name_of(kind_of_file(kind, p), b, names), p))
    return out


def main(argv):
    what = argv[0] if argv else ""
    if what == "list":
        q = tapes()
        open(argv[1], "w").write("".join("%s\t%s\n" % x for x in q))
        print("%d tapes" % len(q))
    elif what == "lines":
        print("%d found lines" % found_lines(argv[1], argv[2]))
    elif what == "text":
        rows = rows_of(argv[1])
        os.makedirs(argv[2], exist_ok=True)
        for r in rows:
            open(os.path.join(argv[2], r["tape"] + ".txt"), "w").write("\n".join(lines(r)) + "\n")
        print("%d tapes, %d seconds, %d tricks" % (len(rows), sum(len(r["sec"]) for r in rows), sum(len(r["tricks"]) for r in rows)))
    elif what == "mark":
        rows = rows_of(argv[1])
        mark(rows, rows_of(argv[2]))
        open(argv[3], "w").write("".join(json.dumps(r) + "\n" for r in rows))
        print("%d tapes: %d all the same ride as in the old list, %d up to some second, %d not in it; %d cannot be used" % (len(rows), sum("same_to" in r and r["same_to"] is None for r in rows), sum(r.get("same_to") is not None for r in rows), sum("same_to" not in r for r in rows), sum(not same_here(r) for r in rows)))
    elif what == "find":
        rows = rows_of(argv[1])
        got = find(rows, asked(argv[2:]))
        for w in got:
            print("\n".join(tell(w, next(r for r in rows if r["tape"] == w["tape"]))))
        print("%d" % len(got) if got else "none")
    elif what == "kinds":
        open(argv[2], "w").write("\n".join(neutral(rows_of(argv[1]))) + "\n")
        print("%d kinds" % len(KINDS))
    elif what == "choose":
        spec, moments = chosen(rows_of(argv[1]), json.load(open(argv[2])), json.load(open(argv[3])))
        json.dump(spec, open(argv[4], "w"), indent=1)
        json.dump(moments, open(argv[5], "w"), indent=1)
        print("%d pairs" % len(moments))
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
