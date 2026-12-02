"""Hand-coded random sample of negative Steam reviews, to check the keyword counts.

    python3 -I research/coding_sample.py draw   # print the fixed-seed sample to read (text stays in work/, not in git)
    python3 -I research/coding_sample.py draw_gameplay   # the same for sample B
    python3 -I research/coding_sample.py tally  # count research/coded_sample.csv -> research/coded_sample.json
    python3 -I research/coding_sample.py rank   # the ranking table in complaints.md
    python3 -I research/coding_sample.py ramps|bails    # every THPS remake review, good or bad, that mentions ramps or bails
    python3 -I research/coding_sample.py mention_tally  # count the hand codes in ramp_mentions.csv and bail_mentions.csv

Sample A population: English negative Steam reviews, at least 80 characters, at least 1 hour played.
Sample B population: the same, but only reviews whose text matches at least one moment-to-moment
keyword theme (GAMEPLAY below), because most negative reviews are about price, launchers and missing
content, which says nothing about how the skating feels.

In sample B only the sentences around a gameplay word were read, so price, launcher and content
complaints are not coded there. An empty code means a keyword hit that was not a gameplay complaint.

One reviewer-coder read every sampled review and gave it zero or more codes. A code means
the reviewer COMPLAINS about that thing, not that the word appears. One coder, so treat
small differences as noise; `wilson` prints the 95% interval.
"""
import csv
import json
import math
import os
import random
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import steam_complaints as sc  # noqa: E402

CSV = os.path.join(HERE, "coded_sample.csv")
OUT = os.path.join(HERE, "coded_sample.json")
CACHE = os.path.join(os.path.dirname(HERE), "work", "steam_reviews")
APPID = {"thps12": 2395210, "thps34": 2545710, "session": 861650, "skaterxl": 962730, "skate": 3354750, "olliolliworld": 1190170}
K = 40
K_GAMEPLAY = 40
SEED = 20261125
GAMEPLAY = {"bails", "landing", "grinds", "manuals", "air_vert", "physics", "animation", "input_lag", "camera",
            "stuck_collision", "respawn"}

CODES = {
    "BAIL": "bails too easy, unfair or unexplained; ragdoll silly",
    "BAIL_SOFT": "bails have no weight or consequence: glitch rewind, no scrapes, no impact",
    "RECOV": "time lost after a bail; respawn or restart slow",
    "LAND": "landings wrong: glued on, auto-corrected, impossible or unpredictable",
    "GRIND_SNAP": "pulled into a grind or stall that was not wanted, or from a distance",
    "GRIND_DROP": "will not lock, falls off, or sticks on the rail",
    "GRIND": "grinds bad, floating over the rail, or no more detail",
    "VERT": "ramps, vert, bowls, transfers or launch behave wrongly or are missing",
    "FLOAT": "floaty, weightless, gravity or board weight wrong",
    "SPEED": "too fast or slow, momentum inconsistent",
    "PHYS": "physics janky or broken, no more detail",
    "STUCK": "collision, clutter, seams or invisible things stop you",
    "ANIM": "animation, body, feet or board look wrong",
    "INPUT": "inputs lag, are missed or misread; tricks come out wrong",
    "CTRL_HARD": "controls too complex, unintuitive or badly taught",
    "HARD": "difficulty spikes, memorisation, no room to learn",
    "SHALLOW": "too easy, shallow or assisted",
    "CAM": "camera",
    "SCORE": "scoring, combos, specials, leaderboards, exploits",
    "MANUAL": "manuals, reverts or linking",
    "LEVEL": "level layout, size, density, dead areas",
    "GOALS": "goals, challenges, missions, collecting",
    "TIMER": "time limit",
    "TONE": "dialogue, corporate, sanitised, wrong culture, branding",
    "LOOKS": "graphics, art style, lighting",
    "SOUND": "sound effects",
    "MUSIC": "music",
    "PERF": "frame rate, stutter, crash, optimisation",
    "UI": "menus, HUD, prompts",
    "ONLINE": "online requirement, DRM, servers, launcher",
    "MONEY": "microtransactions, price, live service",
    "CONTENT": "too little content, missing features or modes, abandoned",
    "AIART": "AI-generated art",
    "BUG": "bugs, no more detail",
}


GROUPS = {
    "ramps and vert": ["VERT"],
    "weightless board": ["FLOAT"],
    "bails": ["BAIL", "BAIL_SOFT", "RECOV"],
    "grinds": ["GRIND_SNAP", "GRIND_DROP", "GRIND"],
    "stopped by clutter or collision": ["STUCK"],
    "animation": ["ANIM"],
    "inputs missed or misread": ["INPUT", "MANUAL"],
    "speed and momentum": ["SPEED"],
    "camera": ["CAM"],
    "level layout and density": ["LEVEL"],
    "timer": ["TIMER"],
    "goals": ["GOALS"],
    "scoring and combos": ["SCORE"],
    "controls hard to learn": ["CTRL_HARD", "HARD"],
    "shallow": ["SHALLOW"],
    "tone and looks": ["TONE", "LOOKS", "AIART"],
    "music": ["MUSIC"],
    "sound effects": ["SOUND"],
    "performance": ["PERF"],
    "menus and HUD": ["UI"],
    "physics, no detail": ["PHYS"],
}


# Every THPS review, recommended or not, that mentions riding from one ramp to another or levelling out.
RAMP = re.compile(r"\bspine|\b(?:hip|ramp|broken|buggy|janky|unexpected|messy) transfers?|\btransfers?\b(?! (?:my|your|the|a) )(?=[^.]{0,60}"
                  r"(?:ramp|pipe|wall|floor|ground|weird|work|behav|qp|halfpipe))|\blevel+(?:ing|ed)?[ -]?outs?\b|\bacid drop|\bquarter ?pipes?\b",
                  re.I)
STANCES = {"complaint", "praise", "mention"}
RAMP_CSV = os.path.join(HERE, "ramp_mentions.csv")


# Every THPS review, recommended or not, that mentions bails, falls, blood or the get-up effect.
BAILS = re.compile(r"\bbail(?:s|ed|ing)?\b|\brag ?doll|\brewind|\bglitch (?:effect|animation|out)|\bblood\b|\bwip(?:e|ing) ?outs?\b|"
                   r"\bgetting (?:back )?up\b|back on your feet", re.I)
# soft: the fall has no weight (rewind effect, no blood or scrapes, weak animation). unfair: fell for a bad reason.
# recovery: where, when or how fast you restart after a fall. praise: likes falls or recovery. mention: anything else.
BAIL_STANCES = {"soft", "unfair", "recovery", "praise", "mention"}
BAIL_CSV = os.path.join(HERE, "bail_mentions.csv")


def stances(rows, allowed=STANCES):
    out = {}
    for r in rows:
        if r["stance"] not in allowed:
            raise ValueError(r["stance"])
        d = out.setdefault(r["game"], {}).setdefault(r["kind"], {})
        d[r["stance"]] = d.get(r["stance"], 0) + 1
    return out


# Ranking used in complaints.md. The third value is one person's 1-5 opinion of how badly the thing breaks a
# two-minute score run; the shares are counted. score = mean(THPS share, all-game share) in sample B x hurt x 100.
RANK = [
    ("ramps, transfers, levelling out", ["VERT"], 5),
    ("stopped or slowed for no good reason", ["STUCK", "SPEED"], 4),
    ("inputs missed or misread", ["INPUT", "MANUAL"], 5),
    ("unfair or unexplained falls", ["BAIL"], 5),
    ("levels, goals and timer that do not fit", ["LEVEL", "TIMER", "GOALS"], 3),
    ("grinds: snap, drop, refuse", ["GRIND_SNAP", "GRIND_DROP", "GRIND"], 5),
    ("body and feet", ["ANIM"], 3),
    ("weightless board, landings", ["FLOAT", "LAND"], 4),
    ("falls with no weight; restart", ["BAIL_SOFT", "RECOV"], 3),
    ("camera", ["CAM"], 4),
    ("scoring", ["SCORE"], 4),
    ("presentation", ["TONE", "LOOKS", "AIART"], 2),
    ("controls hard to learn", ["CTRL_HARD", "HARD"], 2),
    ("performance", ["PERF"], 3),
    ("menus and HUD", ["UI"], 2),
    ("music", ["MUSIC"], 2),
    ("sound effects", ["SOUND"], 3),
    ("shallow", ["SHALLOW"], 3),
]


def rank(coded, table=RANK):
    b = [c for c in coded if c["sample"] == "B"]
    thps = [c for c in b if c["game"].startswith("thps")]
    out = []
    for name, codes, hurt in table:
        hit = lambda rows: sum(1 for c in rows if set(c["codes"].split()) & set(codes)) / len(rows)  # noqa: E731
        t, a = hit(thps), hit(b)
        out.append({"name": name, "thps": t, "all": a, "hurt": hurt, "score": 100 * (t + a) / 2 * hurt,
                    "unique": len({(c["game"], c["id"]) for c in coded if set(c["codes"].split()) & set(codes)})})
    return sorted(out, key=lambda r: -r["score"])


def steamid(url):
    return url.split("/profiles/")[1].split("/")[0]


def complainers(coded, codes, mentions, stances_):
    """Distinct reviewers who complain, across the coded samples and one census of mentions."""
    a = {(c["game"], steamid(c["url"])) for c in coded if set(c["codes"].split()) & set(codes)}
    b = {(m["game"], m["steamid"]) for m in mentions if m["stance"] in stances_}
    return len(a | b)


def print_rank():
    with open(CSV, encoding="utf-8") as f:
        coded = list(csv.DictReader(f))
    print("share of sample B that complains: THPS remakes, all six games; hurt 1-5 is opinion")
    for i, r in enumerate(rank(coded), 1):
        print(f"{i:>2} {r['name']:<42} THPS {100 * r['thps']:4.0f}%  all {100 * r['all']:4.0f}%  hurt {r['hurt']}  score {r['score']:5.1f}  reviews in A or B {r['unique']:>3}")
    for path, codes, st, what in ((RAMP_CSV, ["VERT"], {"complaint"}, "ramps"),
                                  (BAIL_CSV, ["BAIL"], {"unfair"}, "unfair falls"),
                                  (BAIL_CSV, ["BAIL_SOFT", "RECOV"], {"soft", "recovery"}, "soft falls or restart")):
        with open(path, encoding="utf-8") as f:
            print(f"distinct reviewers who complain about {what}, samples plus census: {complainers(coded, codes, list(csv.DictReader(f)), st)}")


def print_mentions(pattern):
    for game in ("thps12", "thps34"):
        for kind in ("neg", "pos"):
            rows = sc.load(game, kind)
            hits = [(r, pattern.search(r["review"] or "")) for r in rows]
            hits = [(r, m) for r, m in hits if m]
            print(f"### {game} {kind}: {len(hits)} of {len(rows)} reviews")
            for r, m in hits:
                t = r["review"]
                snip = " ... ".join(re.sub(r"\s+", " ", t[max(0, x.start() - 160):x.end() + 160]) for x in list(pattern.finditer(t))[:2])
                print(f"{game},{kind},{r['steamid']} | {snip}")


def print_stances(path, pattern, allowed, what):
    with open(path, encoding="utf-8") as f:
        coded = list(csv.DictReader(f))
    out = stances(coded, allowed)
    for game in out:
        for kind, d in out[game].items():
            n = sum(d.values())
            print(f"{game} {kind}: {n} reviews mention {what}: " + ", ".join(f"{k} {v}" for k, v in sorted(d.items())))
    have = {(c["game"], c["kind"], c["steamid"]) for c in coded}
    want = {(g, k, r["steamid"]) for g in ("thps12", "thps34") for k in ("neg", "pos") for r in sc.load(g, k) if pattern.search(r["review"] or "")}
    print(f"coded {len(have)}, matching now {len(want)}, uncoded {len(want - have)}, stale {len(have - want)}")


def group_counts(coded):
    out = {g: {} for g in GROUPS}
    for c in coded:
        have = set(c["codes"].split())
        for g, codes in GROUPS.items():
            if have & set(codes):
                out[g][c["game"]] = out[g].get(c["game"], 0) + 1
    return out


def unique_reviews(coded, group):
    return len({(c["game"], c["id"]) for c in coded if set(c["codes"].split()) & set(GROUPS[group])})


def draw(rows, k=K, seed=SEED, min_chars=80, min_minutes=60):
    pop = [r for r in rows if not r["voted_up"] and len((r.get("review") or "").strip()) >= min_chars
           and r.get("playtime_at_review", 0) >= min_minutes]
    pop.sort(key=lambda r: r["id"])
    if len(pop) <= k:
        return pop
    return random.Random(seed).sample(pop, k)


def draw_gameplay(rows, k=K_GAMEPLAY, seed=SEED):
    return draw([r for r in rows if sc.match_themes(r.get("review")) & GAMEPLAY], k, seed)


def tally(coded):
    out = {}
    for c in coded:
        g = out.setdefault(c["game"], {"n": 0, "codes": {}})
        g["n"] += 1
        for code in sorted(set(c["codes"].split())):
            if code not in CODES:
                raise ValueError(f"unknown code {code} in {c['game']} {c['id']}")
            g["codes"][code] = g["codes"].get(code, 0) + 1
    return out


def wilson(x, n, z=1.96):
    if n == 0:
        return 0.0, 0.0
    p = x / n
    d = 1 + z * z / n
    mid = (p + z * z / (2 * n)) / d
    half = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return max(0.0, mid - half) if x else 0.0, min(1.0, mid + half)


def load(game):
    with open(os.path.join(CACHE, f"{game}_neg.jsonl"), encoding="utf-8") as f:
        return [json.loads(line) for line in f]


def cmd_draw(games, pick=draw):
    for g in games:
        rows = load(g)
        s = pick(rows)
        print(f"\n######## {g}: {len(s)} of the population")
        for i, r in enumerate(s, 1):
            d = time.strftime("%Y-%m-%d", time.gmtime(r["t"]))
            print(f"[{g} {i} id={r['id']} {d} {r['playtime_at_review'] // 60}h] " + re.sub(r"\s+", " ", r["review"])[:1500])


def cmd_tally():
    with open(CSV, newline="", encoding="utf-8") as f:
        coded = list(csv.DictReader(f))
    out = {"codebook": CODES, "seed": SEED, "samples": {}}
    for which in sorted({c["sample"] for c in coded}):
        print(f"\n== sample {which}")
        out["samples"][which] = print_tally(tally([c for c in coded if c["sample"] == which]))
    b = [c for c in coded if c["sample"] == "B"]
    thps = [c for c in b if c["game"].startswith("thps")]
    sims = [c for c in b if not c["game"].startswith("thps") and c["game"] != "olliolliworld"]
    gb, gt, gs = group_counts(b), group_counts(thps), group_counts(sims)
    print(f"\n== groups in sample B: THPS n={len(thps)}, sims n={len(sims)}, all n={len(b)}; unique = reviews in A or B")
    out["groups"] = {}
    for g in sorted(GROUPS, key=lambda g: -sum(gb[g].values())):
        nt, ns, na, u = sum(gt[g].values()), sum(gs[g].values()), sum(gb[g].values()), unique_reviews(coded, g)
        lo, hi = wilson(na, len(b))
        out["groups"][g] = {"thps": nt, "sims": ns, "all": na, "unique_A_or_B": u}
        print(g.ljust(34) + f"THPS {nt:>3} ({100*nt/len(thps):3.0f}%)   sims {ns:>3} ({100*ns/len(sims):3.0f}%)   all {na:>3} ({100*na/len(b):3.0f}%, {100*lo:.0f}-{100*hi:.0f})   unique {u:>3}")
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1)


def print_tally(t):
    games = list(t)
    print("n".ljust(12) + "".join(str(t[g]["n"]).rjust(15) for g in games))
    print("".ljust(12) + "".join(g.rjust(15) for g in games) + "total".rjust(15))
    N = sum(t[g]["n"] for g in games)
    tot = {c: sum(t[g]["codes"].get(c, 0) for g in games) for c in CODES}
    for c in sorted(CODES, key=lambda c: -tot[c]):
        lo, hi = wilson(tot[c], N)
        print(c.ljust(12) + "".join(str(t[g]["codes"].get(c, 0)).rjust(15) for g in games)
              + f"{tot[c]:>6} {100 * tot[c] / N:4.0f}% ({100 * lo:.0f}-{100 * hi:.0f})")
    return t


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tally"
    if cmd == "ramps":
        print_mentions(RAMP)
    elif cmd == "bails":
        print_mentions(BAILS)
    elif cmd == "rank":
        print_rank()
    elif cmd == "mention_tally":
        print_stances(RAMP_CSV, RAMP, STANCES, "transfers, levelling out, acid drops or quarter pipes")
        print_stances(BAIL_CSV, BAILS, BAIL_STANCES, "bails, falls, blood or getting up")
    elif cmd == "draw":
        cmd_draw(sys.argv[2:] or list(APPID))
    elif cmd == "draw_gameplay":
        cmd_draw(sys.argv[2:] or list(APPID), draw_gameplay)
    elif cmd == "tally":
        cmd_tally()
    else:
        raise SystemExit(__doc__)
