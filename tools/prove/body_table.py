#!/usr/bin/env python3
"""What the drawn body's parts of the proof gave on one frozen game after the other, in one table: the session, the falls, the wild players, standing, the walls, the falls out of the trees, what is seen and solid, and
A's counts as drawn (which the simulation makes: the same rows as long as its key is).
    tools/prove/body_table.py --meta LEVEL/meta.json NAME=OUT[=PAPERS] ...      OUT: a run's folder with the rows; PAPERS: where its drawn_*.txt is (else research/prove)
"Told under what he lies on": the session's "got up: does not lie there" by where the body was drawn: outside the place (the rule of round 6: he is told to lie on its border), or inside it."""
import argparse, collections, glob, hashlib, json, os, re


def rows(d, pat):
    out = []
    for f in sorted(glob.glob(os.path.join(d, pat))):
        for l in open(f):
            try:
                out.append(json.loads(l))
            except ValueError:
                pass
    return out


def within(p, poly):
    odd, b = False, poly[-1]
    for a in poly:
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
            odd = not odd
        b = a
    return odd


def count(v):
    n = v["n"] if isinstance(v, dict) else v
    return sum(n.values()) if isinstance(n, dict) else n


def quantile(c, q):
    """Of a histogram {tenths: how often}: the value (in the unit) that q of them are under."""
    n, want = 0, q * sum(c.values())
    for k in sorted(c):
        n += c[k]
        if n >= want:
            return k / 10.0
    return 0.0


def same(rs, drop=("secs", "ms")):
    return hashlib.md5("".join(sorted(json.dumps({k: v for k, v in r.items() if k not in drop}, sort_keys=True) for r in rs)).encode()).hexdigest()[:8]


def column(out, papers, zones):
    c = collections.OrderedDict()
    inside = lambda p: any(within((p[0], p[2]), z) for z in zones)
    a = collections.Counter()
    runs = 0
    for r in {r["chunk"]: r for r in rows(out, "surf_*.jsonl") if "chunk" in r}.values():
        runs += sum(r["runs"].values()) if isinstance(r["runs"], dict) else r["runs"]
        for k, v in r["faults"].items():
            a[k.split("|")[0]] += count(v)
    c["A: runs"] = runs
    c["A: through (simulated) board, legs, body, inside, below"] = sum(n for k, n in a.items() if k in ("through board", "through legs", "through body", "inside", "below the world", "through head", "through hips"))
    fp = os.path.join(papers, "first_page.md")
    m = re.search(r"runs as drawn \(([^)]*)\)", open(fp).read()) if os.path.exists(fp) else None
    c["A: as drawn (first page)"] = m.group(1) if m else "?"
    c["session: runs"] = len(rows(out, "session_*_v*.jsonl"))
    f, off, tenths, far_by, ev, pics, errs = collections.Counter(), collections.Counter(), collections.Counter(), collections.Counter(), [], 0, 0
    longest = 0.0
    for r in rows(out, "session_*_v*.jsonl"):
        pics += r.get("pictures", 0)
        errs += r.get("errors", 0)
        q = r["falls"]
        for k in ("n", "by_himself", "pop", "waited", "cut", "far"):
            f[k] += q[k]
        longest = max(longest, q["longest"])
        for k, n in q["off"].items():
            off[int(k)] += n
        for k, n in q["tenths"].items():
            tenths[int(k)] += n
        far_by.update(q["far_by"])
        ev += r["events"]
    c["session: pictures looked at"] = pics
    c["session: script errors"] = errs
    c["session: falls with the body"] = f["n"]
    c["... up by himself, by POP, waited for, still down when the run ended"] = "%d, %d, %d, %d" % (f["by_himself"], f["pop"], f["waited"], f["cut"])
    c["... put back somewhere else (in the water, nothing under him, on a slope, no room)"] = "%d (%s)" % (f["far"], ", ".join("%s %d" % (k, n) for k, n in sorted(far_by.items())))
    c["... down: middle, 95 in 100, longest (s)"] = "%.1f, %.1f, %.1f" % (quantile(tenths, 0.5), quantile(tenths, 0.95), longest)
    c["... from where he lay to where he is put: middle, 95 in 100 (m)"] = "%.1f, %.1f" % (quantile(off, 0.5), quantile(off, 0.95))
    e = collections.Counter(x["check"] for x in ev)
    for k in ("went through: hips", "went through: head", "went through: board", "got up: no way there"):
        c["session: " + k] = e.pop(k, 0)
    nl = [x for x in ev if x["check"] == "got up: does not lie there"]
    e.pop("got up: does not lie there", 0)
    c["session: got up: does not lie there"] = len(nl)
    c["... drawn outside the place (told to lie on its border)"] = sum(1 for x in nl if not inside(x["drawn"]))
    ins = [x for x in nl if inside(x["drawn"])]
    c["... drawn inside the place (told under what he lies on)"] = "%d%s" % (len(ins), (": " + "; ".join("%s (%.1f, %.1f), %.2f m over it" % (x["hit"].split("/")[-1], x["drawn"][0], x["drawn"][2], x["drawn"][1] - x["lies"][1]) for x in ins)) if ins else "")
    c["session: the rest (1.6 m up, told)"] = ", ".join("%s %d" % (k, n) for k, n in sorted(e.items())) or "nothing"
    r = rows(out, "falls_*.jsonl")
    g = collections.Counter()
    for x in r:
        for k, v in x["faults"].items():
            g[k.split("|")[0]] += count(v)
    c["falls on every square metre (the simulation alone)"] = "%d; %s" % (sum(x["falls"] for x in r), ", ".join("%s %d" % q for q in sorted(g.items())) or "nothing")
    c["falls on every square metre: rows (md5 without seconds)"] = same(r)
    r = rows(out, "wild_[0-9a-f]*_v*.jsonl")
    w = collections.Counter(x["check"] for q in r for x in q["events"])
    c["wild players: runs"] = len(r)
    c["... went through: hips, put back: not free to stand"] = "%d, %d" % (w.pop("went through: hips", 0), w.pop("put back: not free to stand", 0))
    c["wild players: the rest (told)"] = ", ".join("%s %d" % q for q in sorted(w.items())) or "nothing"
    c["wild players: rows (md5 without seconds)"] = same(r)
    r = rows(out, "walls_*.jsonl")
    c["LOCK at every wall: runs, faults"] = "%d, %d" % (sum(x["runs"] if isinstance(x["runs"], int) else sum(x["runs"].values()) for x in r), sum(count(v) for x in r for v in x["faults"].values()))
    c["LOCK at every wall: rows (md5 without seconds)"] = same(r)
    r = rows(out, "stand_*.jsonl")
    c["standing: places, stood, got away"] = "%d, %d, %d" % (len(r), sum(1 for x in r if x["stood"]), sum(1 for x in r if x["away"]))
    c["standing: rows (md5 without seconds)"] = same(r)
    r = rows(out, "crownfalls_*.jsonl")
    c["falls out of the trees: falls, through anything"] = "%d, %d" % (len(r), sum(1 for x in r if x["went_through"]))
    wood = [x for x in r if x["in_thick_wood"]]
    c["... with a part's middle in thick wood (longest, ticks)"] = "%d (%d)" % (len(wood), max([max(v if isinstance(v, (int, float)) else v[0] for v in x["in_thick_wood"].values()) for x in wood] or [0]))
    d = sorted(glob.glob(os.path.join(papers, "drawn_*.txt")), key=os.path.getmtime)
    t = open(d[-1]).read() if d else ""
    n = re.findall(r"things: (\d+)", t)
    m = re.search(r"more than 2\.5 cm off: (\S+)", t)
    c["F: solid and not drawn, drawn and not solid (things); lines off their picture"] = "%s, %s; %s" % ((n + ["?", "?"])[0], (n + ["?", "?"])[1], m.group(1) if m else "?")
    return c


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--meta", required=True)
    p.add_argument("runs", nargs="+")
    a = p.parse_args()
    zones = [z["area"] for z in json.load(open(a.meta))["zones"] if z.get("area")]
    cols = []
    for x in a.runs:
        q = x.split("=")
        cols.append((q[0], column(q[1], q[2] if len(q) > 2 else "research/prove", zones)))
    print("| | " + " | ".join(n for n, _ in cols) + " |")
    print("|---|" + "---|" * len(cols))
    for k in cols[0][1]:
        print("| %s | %s |" % (k, " | ".join(str(c[k]) for _, c in cols)))


if __name__ == "__main__":
    main()
