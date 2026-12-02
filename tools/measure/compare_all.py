#!/usr/bin/env python3
"""Ours beside the best skateboarding games and beside real skating: every target that was measured, like with like.

  compare_all.py --out DIR [--place place.json] [--falls falls.json] [--lot lot.json] [--film film.json]

Reads research/measure_games.json (every target with a number is in a row), tools/measure/rows_all.py (which way is better and why, written
before our numbers were read), tools/measure/real_all.py (real skaters, from research/track) and our numbers, made by ours_all.py from
recordings of the frozen game (game/tests/measure_rec.gd). Writes DIR/compare_all.md and DIR/compare_all.json. compare.py and its 20 rows
are another thing and stay as they are.

Two verdicts, side by side and never mixed:
  beside the games   our mean against each game's mean: "beats" (better by more than theirs can be read, TOL in rows_all.py), "matches" (no
                     further off than that), "behind". Where neither way is better: "same" or "differs", which is neither won nor lost.
                     A row holds when it is behind neither game. The range of theirs is shown and decides nothing.
                     Largest: our largest against their largest, where more or less is better and both sides have several. When more is
                     better ours is the largest that so many draws as theirs would give (the mean over all choices of n of ours), so that
                     our many samples are no help; when less is better it is the plain largest of all of ours, for the same reason.
  beside real skating   our mean inside the range measured on real skaters (smallest to largest; one skater alone is a point and its
                     reading error), or outside. No real number: "not measured". How many of our samples lie inside is told beside it.
A third verdict is made of the two and of nothing else (DECISIONS.md, Ryan, Nov 30: "Count a row as met if it matches real skating or beats the games."):
  Ryan's rule   met: behind neither game, or inside the range measured on real skaters. Not met: behind a game, and outside that range or no real
                number; or neither way is better, and outside the range. Not asked: neither way is better and no real number.
Which of ours decides: the place (ten runs), where it has five samples or more; else the fresh critic's runs on the same place ("falls": the ten
runs have no fall and hardly a line that is paid before the horn); else the test lot; else whatever the place has. Both are shown.
Exit code 0: the table was made. It is a report and not a test: what does not hold is in it.
"""
import argparse
import json
import math
import os
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rows_all as RO  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
GAMES = ["thps34", "thps12", "thps", "skate3", "thps2", "skaterxl"]
NAMES = {"thps34": "THPS 3+4", "thps12": "THPS 1+2", "thps": "THPS, both", "skate3": "Skate 3", "thps2": "THPS2", "skaterxl": "Skater XL"}
ENOUGH = 5


# --- theirs --------------------------------------------------------------------------------------------------------------------

def keys_of(row, T):
    """{game: the name of its target, or a list of names} of every target of this row that has a number."""
    out = {}
    if row["id"] == "sound.loudness":
        for g in ("thps34", "thps12"):
            k = sorted(x for x in T if x.startswith(g + "-") and x.endswith(".sound.loudness"))
            if k:
                out[g] = k
        return out
    for g in GAMES:
        k = g + "." + row.get("keys", {}).get(g, row["id"])
        if k in T and T[k].get("mean") is not None:
            out[g] = k
    return out


def stat_of(T, k):
    if isinstance(k, list):
        v = [T[x]["mean"] for x in k]
        return {"mean": statistics.fmean(v), "min": min(v), "max": max(v), "n": len(v)}
    v = T[k]
    return {"mean": v["mean"], "min": v.get("min"), "max": v.get("max"), "n": v.get("n", 1)}


def theirs(row, T):
    if row["id"] == "carve.lean_short":
        out = {}
        for g in ("thps34", "thps12"):
            need = T[g + ".derived.balanced_lean_earth_gravity_heading_rate"]["mean"]
            out[g] = {"mean": need - T[g + ".turning.body_lean_change"]["mean"], "min": None, "max": None, "n": T[g + ".turning.body_lean_change"]["n"]}
        return out
    return {g: stat_of(T, k) for g, k in keys_of(row, T).items()}


def deciding(games):
    """The two remakes decide; the contrast games (n = 1 or 2, "a direction only") do where there is nothing else. What is pooled counts where it stands alone."""
    two = [g for g in ("thps34", "thps12") if g in games]
    return two or [g for g in ("thps",) if g in games] or [g for g in games]


# --- beside a game -------------------------------------------------------------------------------------------------------------

def off(tol, game_mean):
    kind, v = tol
    return abs(game_mean) * v if kind == "share" else v


def beside_game(ours, game, better, tol, real):
    """The mean against the mean. Nothing else of theirs is looked at."""
    a, b, d = ours["mean"], game["mean"], off(tol, game["mean"])
    if better is None:
        return "same" if abs(a - b) <= d + 1e-12 else "differs"
    if better == "real":
        gain = abs(b - real["mean"]) - abs(a - real["mean"])
    else:
        gain = (b - a) if better == "less" else (a - b)
    if abs(gain) <= d + 1e-12:
        return "matches"
    return "beats" if gain > 0 else "behind"


def together(vs):
    order = ["behind", "differs", "matches", "same", "beats"]
    if not vs:
        return "-"
    if len(set(vs)) == 1:
        return vs[0] + {1: "", 2: " both"}.get(len(vs), " all")
    num = {1: "one", 2: "two", 3: "three"}
    return ", ".join("%s %s" % (o, num[vs.count(o)]) for o in order if o in vs)


def holds(word):
    """True: behind neither. False: behind one at least. None: there was nothing to win."""
    if word in ("-", "") or "same" in word or "differs" in word:
        return None
    return "behind" not in word


def largest_of(x, n):
    """The largest that n of these give: the mean of it over all choices of n (all of them if there are no more)."""
    x = sorted(x)
    N = len(x)
    if n >= N:
        return x[-1]
    whole = math.comb(N, n)
    return sum(v * (math.comb(i, n - 1) / whole) for i, v in enumerate(x) if i >= n - 1)


def largest(samples, game, better, tol, draws=None):
    if better not in ("less", "more") or len(samples) < 2 or game.get("max") is None or (game.get("n") or 1) < 2 or game["min"] == game["max"]:
        return None
    n = draws or game["n"]
    plain = max(samples)
    ours = largest_of(samples, n) if better == "more" else plain
    v = beside_game({"mean": ours}, {"mean": game["max"]}, better, tol, None)
    return {"verdict": v, "ours": ours, "ours_plain": plain, "theirs": game["max"], "draws": n}


# --- beside real skating -------------------------------------------------------------------------------------------------------

def real_range(real):
    e = real.get("err", 0.0) if real["n"] == 1 else 0.0
    return real["min"] - e, real["max"] + e


def beside_real(ours, real):
    if real is None:
        return "not measured"
    lo, hi = real_range(real)
    return "inside" if lo - 1e-9 <= ours["mean"] <= hi + 1e-9 else "outside"


# --- Ryan's rule ---------------------------------------------------------------------------------------------------------------

def ryan(r):
    """Met, not met or not asked, from the two verdicts of a row."""
    if r["state"] != "measured":
        return r["state"]
    if r["real_verdict"] == "inside":
        return "met"
    h = holds(r["games_mean"])
    if h is None:                     # neither way is better: nothing to beat
        return "not met" if r["real_verdict"] == "outside" else "not asked"
    return "met" if h else "not met"


def times(a, b):
    """How many times a is off b (2 and 0.5 are both twice off)."""
    if a <= 0 or b <= 0:
        return 1.0 + abs(a - b) / max(abs(b), 1e-9)
    return max(a / b, b / a)


def how_far(r):
    """How many times off: where nearer to people is better from their mean, where neither way is from the near end of their range, else from the game it is furthest behind."""
    a = r["ours"]["mean"]
    if r["better"] == "real":
        return times(a, r["real"]["mean"])
    if r["better"] is None:
        lo, hi = real_range(r["real"])
        return times(a, lo if a < lo else hi)
    return max(times(a, r["games"][g]["mean"]) for g, v in r["games_each"].items() if v == "behind")


def not_met(rows):
    """Worst first."""
    return sorted((r for r in rows if r.get("ryan") == "not met"), key=lambda r: -how_far(r))


# --- ours ----------------------------------------------------------------------------------------------------------------------

def which(place, lot):
    p = place if place and place.get("n") else None
    q = lot if lot and lot.get("n") else None
    if p and (p["n"] >= ENOUGH or p.get("enough") or not q):
        return "place", p
    if q:
        return "lot", q
    return None, None


def judge(row, ours, games, real):
    tol = RO.TOL[row["tol"]]
    dec = deciding(games)
    each = {g: beside_game(ours, games[g], row["better"], tol, real) for g in dec}
    big = {}
    if row.get("largest", True):
        for g in dec:
            b = largest(ours.get("samples") or [], games[g], row["better"], tol, (row.get("draws") or {}).get(g))
            if b:
                big[g] = b
    out = {"games_each": each, "games_mean": together(list(each.values())), "largest_each": big, "games_largest": together([b["verdict"] for b in big.values()]), "real_verdict": beside_real(ours, real)}
    if real is not None and ours.get("samples"):
        lo, hi = real_range(real)
        out["inside_share"] = sum(1 for x in ours["samples"] if lo <= x <= hi) / len(ours["samples"])
    return out


def table(T, REAL, place, falls, lot, film):
    out = []
    for row in RO.ROWS + RO.EXTRA:
        games = theirs(row, T)
        real = REAL.get(row["id"])
        p, where = place["rows"].get(row["id"]), "place"
        for src, name in ((falls, "falls"), (film, "film")):
            c = src["rows"].get(row["id"])
            if c and c.get("n") and (not p or not p.get("enough") and p.get("n", 0) < min(ENOUGH, c["n"])):
                p, where = c, name
        q = lot["rows"].get(row["id"])
        r = {"id": row["id"], "words": row["words"], "better": row["better"], "why": row["why"], "derived": bool(row.get("derived")), "games": games, "real": real,
             "unit": (p or q or {}).get("unit") or unit_of(row, T), "place": p, "lot": q, "where": where}
        if "cannot" in row:
            r.update(state="cannot", reason=row["cannot"])
        else:
            src, ours = which(p, q)
            if ours is None:
                r.update(state="not measured", reason=(p or {}).get("note") or (q or {}).get("note") or "nothing of it in what was recorded")
            else:
                r.update(state="measured", source=where if src == "place" else src, ours=ours)
                r.update(judge(row, ours, games, real))
                other = q if src == "place" else p
                if other and other.get("n"):
                    r["other"] = judge(row, other, games, real)
                    r["other_source"] = "lot" if src == "place" else where
        r["ryan"] = ryan(r)
        out.append(r)
    return out


def unit_of(row, T):
    for k in keys_of(row, T).values():
        return T[k[0] if isinstance(k, list) else k].get("unit", "")
    return ""


def counts(rows):
    k = {"rows": len(rows), "measured": 0, "cannot": 0, "not measured": 0}
    for part, pick in (("own", lambda r: not r["derived"]), ("derived", lambda r: r["derived"])):
        c = {"rows": 0, "measured": 0, "games: holds": 0, "games: behind one": 0, "games: behind": 0, "games: same": 0, "games: differs": 0, "largest: holds": 0, "largest: behind": 0,
             "real: inside": 0, "real: outside": 0, "real: not measured": 0, "ryan: met": 0, "ryan: not met": 0, "ryan: not asked": 0}
        for r in rows:
            if not pick(r):
                continue
            c["rows"] += 1
            if r["state"] != "measured":
                continue
            c["measured"] += 1
            h = holds(r["games_mean"])
            if h is None:
                c["games: same" if "differs" not in r["games_mean"] else "games: differs"] += 1
            elif h:
                c["games: holds"] += 1
            elif "beats" in r["games_mean"] or "matches" in r["games_mean"]:
                c["games: behind one"] += 1
            else:
                c["games: behind"] += 1
            g = holds(r["games_largest"])
            if g is not None:
                c["largest: holds" if g else "largest: behind"] += 1
            c["real: " + r["real_verdict"]] += 1
            c["ryan: " + r["ryan"]] += 1
        k[part] = c
    for r in rows:
        k[r["state"]] += 1
    return k


# --- words ---------------------------------------------------------------------------------------------------------------------

def num(x):
    return "%.3g" % x if abs(x) < 1000 else "%.0f" % x


def cell(s):
    if not s or not s.get("n"):
        return "-"
    t = num(s["mean"])
    if s.get("min") is not None and s["n"] > 1 and s["min"] != s["max"]:
        t += " (%s to %s)" % (num(s["min"]), num(s["max"]))
    return t + ", n=%d" % s["n"]


def by_how_much(r):
    """For a row that is behind: ours against the game it is furthest behind."""
    w = []
    for g, v in r.get("games_each", {}).items():
        if v == "behind":
            w.append("%s against %s of %s" % (num(r["ours"]["mean"]), num(r["games"][g]["mean"]), NAMES[g]))
    return "; ".join(w)


WAY = {"less": "less", "more": "more", "real": "nearer to real", None: "neither"}


def markdown(rows, meta):
    k = counts(rows)
    L = ["# Ours beside the games and beside real skating: every target", "",
         "Made by `tools/measure/compare_all.py` (what its columns mean is in its first lines). Which way is better was written down in `tools/measure/rows_all.py` before our numbers were read.", ""]
    L += ["Again: `zsh tools/measure/record_all.sh GAME REC` (recordings, one slot, about five minutes), `python tools/measure/ours_all.py lot|place|falls|film ...`,",
          "`python tools/measure/compare_all.py --out DIR --place ... --falls ... --lot ... --film ...`; tests: `python -m pytest tools/measure/test_compare_all.py tools/measure/test_ours_all.py`.", ""]
    for a, b in meta.items():
        L.append("- %s: %s" % (a, b))
    o, d = k["own"], k["derived"]
    L += ["", "**%d rows**: %d measured on ours, %d cannot be, %d were not (nothing of it in what was recorded). %d of the rows follow by arithmetic from others and are counted apart." % (k["rows"], k["measured"], k["cannot"], k["not measured"], d["rows"]), "",
          "| | rows | beside the games, mean with mean: holds | behind one of two | behind | neither way: same | neither way: differs | largest with largest: holds | behind | beside real skating: inside | outside | not measured on real | Ryan's rule: met | not met | not asked |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for name, c in (("measured", o), ("by arithmetic", d)):
        L.append("| %s | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d | **%d** | **%d** | %d |" % (name, c["measured"], c["games: holds"], c["games: behind one"], c["games: behind"], c["games: same"], c["games: differs"],
                                                                                  c["largest: holds"], c["largest: behind"], c["real: inside"], c["real: outside"], c["real: not measured"], c["ryan: met"], c["ryan: not met"], c["ryan: not asked"]))
    L += ["", "## Not met under Ryan's rule, worst first", "", "(behind a game and not inside what was measured on real skaters, or outside it where neither way is better; how many times off)", ""]
    for r in not_met(rows):
        w = [by_how_much(r)] if by_how_much(r) else ["%s" % num(r["ours"]["mean"])]
        L.append("- %.1f times: %s%s: %s; real: %s" % (how_far(r), "*" if r["derived"] else "", r["words"], w[0], cell(r["real"]) if r["real"] else "not measured"))
    L += ["", "## The rows", "",
          "Ours: the place (ten runs; *falls*: the fresh critic's runs; *film*: the film of one run) and the test lot. The one in bold decides. Means (smallest to largest), n.", "",
          "| target | ours, the place | ours, test lot | THPS 3+4 | THPS 1+2 | other games | real skaters | better is | beside the games: mean with mean | largest with largest | beside real skating | Ryan's rule |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        g = r["games"]
        oth = "; ".join("%s %s" % (NAMES[x], cell(g[x])) for x in g if x not in ("thps34", "thps12") and not (x == "thps" and ("thps34" in g or "thps12" in g)))
        p, q = cell(r["place"]), cell(r["lot"])
        if r["state"] == "measured":
            if r["source"] == "lot":
                q = "**%s**" % q
            else:
                p = "**%s**" % p + ("" if r["where"] == "place" else " (%s)" % r["where"])
            each = r["games_mean"]
            if holds(each) is False:
                each = "**%s**" % each
            big = "; ".join("%s: %s against %s" % (b["verdict"], num(b["ours"]), num(b["theirs"])) for b in r["largest_each"].values()) or "-"
            rv = r["real_verdict"] + (" (%d %% of ours)" % round(100 * r["inside_share"]) if "inside_share" in r else "")
            if r["real_verdict"] == "outside":
                rv = "**%s**" % rv
            if "other" in r and (holds(r["other"]["games_mean"]) != holds(each.strip("*")) or r["other"]["real_verdict"] != r["real_verdict"]):
                each += " (%s: %s; real: %s)" % (r["other_source"], r["other"]["games_mean"], r["other"]["real_verdict"])
        else:
            each = big = rv = r["state"]
        rr = r["ryan"] if r["ryan"] != "not met" else "**not met**"
        L.append("| %s%s%s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % ("*" if r["derived"] else "", r["words"], (", " + r["unit"].split(" (")[0]) if r["unit"] else "", p, q, cell(g.get("thps34")), cell(g.get("thps12")), oth or "-",
                                                                                  cell(r["real"]), WAY[r["better"]], each, big, rv, rr))
    L += ["", "(* by arithmetic from other rows)", "", "## Behind a game", ""]
    for r in rows:
        if r["state"] == "measured" and holds(r["games_mean"]) is False:
            L.append("- %s: %s" % (r["words"], by_how_much(r)))
    L += ["", "## Outside what was measured on real skaters", ""]
    for r in rows:
        if r["state"] == "measured" and r["real_verdict"] == "outside":
            L.append("- %s: %s, real %s" % (r["words"], cell(r["ours"]), cell(r["real"])))
    L += ["", "## Cannot be measured on ours, or was not", ""]
    for r in rows:
        if r["state"] != "measured":
            L.append("- %s (%s): %s" % (r["words"], r["state"], r["reason"]))
    L += ["", "## Which way is better, and why (written before)", "", "| target | better is | why | read on the games to within |", "|---|---|---|---|"]
    byid = {x["id"]: x for x in RO.ROWS + RO.EXTRA}
    for r in rows:
        kind, v = RO.TOL[byid[r["id"]]["tol"]]
        L.append("| %s | %s | %s | %s |" % (r["words"], WAY[r["better"]], r["why"], "not said" if v == 0 else ("%d %%" % round(100 * v) if kind == "share" else "%.3g" % v)))
    L += ["", "## How ours were read", ""]
    for r in rows:
        n = [x["note"] for x in (r["place"], r["lot"]) if x and x.get("note")]
        if n:
            L.append("- %s: %s" % (r["words"], "; lot: ".join(dict.fromkeys(n))))
    L += ["", "## Where the real numbers come from", ""]
    for r in rows:
        if r["real"]:
            L.append("- %s: %s%s" % (r["words"], r["real"]["src"], (" (" + r["real"]["note"] + ")") if r["real"]["note"] else ""))
    return "\n".join(L) + "\n"


def load(p):
    return json.load(open(p)) if p else {"rows": {}, "meta": {}}


def real_numbers():
    """What was measured on real skaters: on the tracks (real_all.py) and on the footage, later (real_more.py); where both have a row the readings are together."""
    import real_all
    import real_more
    return real_more.together(real_all.real(), real_more.real_more())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    for a in ("place", "falls", "lot", "film"):
        ap.add_argument("--" + a, default="")
    a = ap.parse_args()
    T = json.load(open(os.path.join(ROOT, "research", "measure_games.json")))["targets"]
    P = {k: load(getattr(a, k)) for k in ("place", "falls", "lot", "film")}
    rows = table(T, real_numbers(), P["place"], P["falls"], P["lot"], P["film"])
    meta = {}
    for k in P:
        if P[k].get("meta"):
            meta["ours, " + k] = "; ".join("%s %s" % (x, y) for x, y in P[k]["meta"].items())
    os.makedirs(a.out, exist_ok=True)
    open(os.path.join(a.out, "compare_all.md"), "w").write(markdown(rows, meta))
    for r in rows:
        for s in ("place", "lot", "ours"):
            if r.get(s):
                r[s] = {k: v for k, v in r[s].items() if k != "samples"}
    json.dump({"counts": counts(rows), "rows": rows}, open(os.path.join(a.out, "compare_all.json"), "w"), indent=1)
    k = counts(rows)
    print(json.dumps(k, indent=1))
    print("Ryan's rule: %d met, %d not met, %d not asked (by arithmetic: %d, %d, %d)" % tuple(k[p]["ryan: " + w] for p in ("own", "derived") for w in ("met", "not met", "not asked")))
    for r in not_met(rows):
        print("  %.1f times  %s  %s" % (how_far(r), r["id"], by_how_much(r) or num(r["ours"]["mean"])))


if __name__ == "__main__":
    main()
