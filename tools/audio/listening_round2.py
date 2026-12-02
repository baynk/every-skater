#!/usr/bin/env python3
"""Blind listening, round 2: the sound of the game, the games it is compared with, and tapes of real skating, all unlabelled.

  .venv/bin/python -I tools/audio/listening_round2.py --ours DIR [--before DIR] [--secs 10] [--out research/listening_round2.md] [--json FILE]

DIR holds runs rendered by tools/audio/render_sound.py (NAME.wav or .flac: what is heard; NAME_skate, NAME_place, NAME_music; NAME.json: events).
--before: the same runs (same names) rendered with the older sound, for a before and after of the same tape.

Which clips (a rule, nothing is chosen by ear or by score):
  ours    every run in DIR: ten seconds from 2 s on and ten from 24 s on (only the first when the run is shorter); runs named run_NN are the
          critic's tapes of round 1: of those the ten seconds that were in round 1's pairs (the tapes go other ways on today's simulation, so
          these are not the same tricks, but the same player in about the same places)
  games   the ten clips of round 1's pairs (rounds/01/pairs/out, the game's side), and ten seconds from every second start of the windows of play
          in tools/audio/testset.py that are followed by another such window (there is play for ten seconds)
  tapes   the raw tapes of refs/clips (study only): ten seconds from every fourth of the windows with a rider on screen
Every clip is cut, levelled and passed through a codec in the same way (alib.condition), given a random name and heard in random order.
Only its samples reach the model.

research/listening_round2.md is written again from the answers that are kept in research/listening_round2/ (nothing is asked; a full hearing is --ours DIR):
  .venv/bin/python -I tools/audio/listening_round2.py --again research/listening_round2/listening_fin.json --levels research/listening_round2/films_film3_crit.json
     --levels-before research/listening_round2/films_old3.json --later research/listening_round2/listening_live.json --later-what "..." \
     --later research/listening_round2/listening_film3.json --later-what "..." --paired research/listening_round2/paired_kinds.json --out research/listening_round2.md

Two answers for every clip, because the classifier's training examples include recordings by people whose recordings are in our library:
  p       the classifier as it was validated (tools/audio/listen_probe.npz; main's judge uses the same one)
  p held  a classifier fitted anew without: every recordist in our library (for ours), that tape (tapes), every game (games)
"""
import argparse, hashlib, json, random, sys
from collections import Counter, defaultdict
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

ROOT, SR = alib.ROOT, alib.SR
MANIFEST = ROOT / "game/audio/sfx_manifest.json"
STARTS = (2.0, 24.0)
EACH = 6
# as the settings of the game stand when nobody changes them (buses.gd): the stems are taken before them
SET = {"skate": -1.8, "place": -1.8, "music": -6.2}
MOVES = ("pop", "flip", "land", "lock", "manual", "revert", "slide", "bail", "grab", "push", "pump", "bump")
# the same kinds as the effects: what is heard 0.9 s around the moment (the length the classifier was validated on)
SLIDES = ("board", "lip", "noseslide", "tailslide")
KINDS = ("pop", "land, flat", "land, transition", "lock on metal", "lock on stone", "grind, metal", "grind, stone", "slide, metal", "slide, stone", "grind, coping", "catch", "push",
         "powerslide", "bump", "rolling: smooth", "rolling: concrete", "rolling: brick", "rolling: asphalt", "rolling: granite", "rolling: other", "fall")


def find(d, name, what=""):
    for ext in (".flac", ".wav"):
        f = Path(d) / f"{name}{'_' + what if what else ''}{ext}"
        if f.exists():
            return f
    return None


def runs(d):
    return [p.stem for p in sorted(Path(d).glob("*.json")) if not p.stem.endswith("_played") and find(d, p.stem)]


def pair_starts():
    """{run_NN: [(second in it, pair)]} of round 1's pairs."""
    out = defaultdict(list)
    for p, v in sorted(json.load(open(ROOT / "rounds/01/pairs_key/key.json"))["pairs"].items()):
        out[Path(v["our_film"]["film"]).stem].append((float(v["our_film"]["start"]), p))
    return out


def starts(length, secs, pairs=()):
    """Where the clips of a run begin: fixed places, as many as fit."""
    return [t for t in ([q[0] for q in pairs] or STARTS) if t + secs <= length]


def told(ev, t, secs):
    """The moves of a stretch in a few words."""
    n = Counter(e["e"] for e in ev if t <= e["frame"] / 60.0 < t + secs)
    return ", ".join("%d %s" % (n[k], k) for k in MOVES if n[k]) or "rolling"


def kinds_of(ev, length):
    """[(kind, time of the middle of 0.9 s)] for single moments of a run."""
    out = []
    t_of = lambda e: e["frame"] / 60.0
    stone = lambda s: s not in ("steel",)
    for i, e in enumerate(ev):
        t = t_of(e)
        if t < 1.2 or t > length - 1.2:
            continue
        k = e["e"]
        if k == "pop":
            out.append(("pop", t))
        elif k == "land":
            out.append(("land, transition" if e.get("vert") else "land, flat", t))
        elif k == "lock" and not e.get("stall"):
            s, slide = e.get("surf", ""), e.get("type") in SLIDES
            where = "coping" if e.get("kind") == "coping" else "stone" if stone(s) else "metal"
            out.append(("lock on " + ("metal" if where != "stone" else "stone"), t))
            off = next((x for x in ev[i + 1:] if x["e"] == "grind_end"), None)
            if off is not None and t_of(off) - t > 0.6:
                what = ("slide, " if slide and where != "coping" else "grind, ") + where
                out.append((what, t + min(0.75, (t_of(off) - t) / 2 + 0.15)))
        elif k in ("catch", "push", "bump"):
            out.append((k, t + (0.2 if k == "push" else 0.0)))
        elif k == "slide":
            out.append(("powerslide", t + 0.3))
        elif k == "bail":
            out.append(("fall", t + 0.5))
    # rolling: a second in which nothing else happens, on one surface (named by the last event that says where)
    busy = sorted(t_of(e) for e in ev if e["e"] in ("pop", "land", "lock", "grind_end", "catch", "push", "bump", "bail", "respawn", "slide", "revert", "flip", "grab", "air", "roll_off"))
    for e in ev:
        if e["e"] != "land" or t_of(e) > length - 2.5:
            continue
        t = t_of(e) + 1.0
        nxt = next((b for b in busy if b > t_of(e) + 0.01), 1e9)
        if nxt > t + 0.6 and e.get("surf", "") and not e.get("vert"):
            s = {"smooth": "smooth", "concrete": "concrete", "tile": "concrete", "brick": "brick", "asphalt": "asphalt", "rough": "asphalt", "granite": "granite"}.get(e["surf"], "other")
            out.append(("rolling: " + s, t))
    return out


def piece(x, t, secs):
    a = max(0, int((t - secs / 2) * SR))
    return x[a:a + int(secs * SR)]


def hits(x, h=240):
    """Seconds at which something is struck: 9 dB louder within 20 ms, the loudest within 50 ms around."""
    n = len(x) // h
    e = 10 * np.log10((np.asarray(x[:n * h]).reshape(n, h) ** 2).max(1) + 1e-9)
    up = np.zeros(n)
    up[4:] = e[4:] - np.minimum.reduce([e[:-4], e[1:-3], e[2:-2]])
    return np.array([i * h / SR for i in range(4, n - 1) if up[i] > 9 and e[i] > -24 and e[i] >= e[max(0, i - 10):i + 11].max()])


def fitted(at, struck):
    """A run that was rendered live (render_sound.py --live) lies in its recording at a * t + b: the mixer began before the run and, without a window,
    goes a little slower than the game. (how well it fits: 0 to 1, a, b), from the seconds of its pops, landings and locks and those that are heard."""
    best = (-1.0, 1.0, 0.0)
    at = np.array(at)
    if not len(at) or not len(struck):
        return best
    for a in np.arange(0.86, 1.021, 0.004):
        for b in np.arange(0.0, 5.0, 0.04):
            d = np.abs(struck[:, None] - (a * at + b)[None]).min(0)
            s = float(np.exp(-(d / 0.05) ** 2).mean())
            if s > best[0]:
                best = (s, float(a), float(b))
    return best


def place_of(d, name, events, live):
    if not live:
        return 1.0, 0.0
    s, a, b = fitted([e["t"] for e in events if e["e"] in ("pop", "land", "lock")], hits(alib.load(find(d, name, "skate"))))
    return a, b


def mix(d, name, gains):
    out = None
    for what, db in gains.items():
        x = alib.load(find(d, name, what)) * 10 ** (db / 20)
        n = len(x) if out is None else min(len(out), len(x))
        out = x[:n] if out is None else out[:n] + x[:n]
    c = 10 ** (-1 / 20)
    return np.clip(out, -c, c)


class Judge:
    """The classifier: as it was validated, and fitted anew without some of its examples."""

    def __init__(self):
        from listen import Ears, PROBE, probe_predict, probe_x
        from validate_listen import fit, load_feats
        self.ears, self.predict, self.px, self.fit = Ears(), probe_predict, probe_x, fit
        self.full = {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
        self.truth, d, self.names, self.y, self.g, self.kind = load_feats()
        self.X = probe_x({k: d[k] for k in ("ast", "unf", "gen")}, None)
        self.heads = {}

    def head(self, without):
        key = tuple(sorted(without))
        if key not in self.heads:
            m = (self.kind != "tiny") & ~np.isin(self.g, list(key))
            self.heads[key] = (self.fit(self.X[m], self.y[m], float(self.full["C"])), int((~np.isin(self.g, list(key))).sum()))
        return self.heads[key][0]

    def ask(self, clips, batch=8):
        """clips: [{x, without}] -> [(p, p held)], each [real, other, synth, game]."""
        out = []
        for i in range(0, len(clips), batch):
            part = clips[i:i + batch]
            f = self.ears.embed([alib.condition(c["x"]) for c in part])
            X = self.px(f, None)
            p = self.predict(X, self.full)
            for j, c in enumerate(part):
                h = self.predict(X[j:j + 1], self.head(c["without"]))[0] if c["without"] else p[j]
                out.append(([round(float(v), 3) for v in p[j]], [round(float(v), 3) for v in h]))
            print("%d of %d heard" % (min(i + batch, len(clips)), len(clips)), flush=True)
        return out


def later(rows, again, what):
    """Runs that were rendered and heard once more after a change, beside the first answers: lines of a table."""
    key = lambda rs: {(r["side"], r["name"], r["t"]): r["p"][0] for r in rs}
    one, two = key(rows), key(again)
    out = ["", "## Heard once more: " + what, "", "| run | from | music on: first | then | music off: first | then |", "|---|---|---|---|---|---|"]
    num = lambda v: "-" if v != v else "%.2f" % v
    both, then = [], []
    for _, n, t in sorted(k for k in two if k[0] == "ours"):
        v = [k.get((s, n, t), float("nan")) for s in ("ours", "ours, no music") for k in (one, two)]
        then.append((v[1], v[3]))
        if all(q == q for q in v):
            both.append(v)
        out.append("| %s | %g s | %s |" % (n, t, " | ".join(num(q) for q in v)))
    if both:
        out.append("| middle of the %d heard both times | | %.2f | %.2f | %.2f | %.2f |" % (len(both), *np.median(both, axis=0)))
        out.append("| lowest of them | | %.2f | %.2f | %.2f | %.2f |" % tuple(np.min(both, axis=0)))
    if then:
        f = lambda q: "%.2f, %.2f, %d" % (np.nanmedian(q), np.nanmin(q), sum(v < 0.5 for v in q))
        out.append("| all %d: middle, lowest, under 0.5 | | | %s | | %s |" % (len(then), f([q[0] for q in then]), f([q[1] for q in then])))
    ks = [k for k in KINDS if any(r["side"] == k for r in again)]
    if ks:
        mid = lambda rs, side: float(np.median([r["p"][0] for r in rs if r["side"] == side])) if any(r["side"] == side for r in rs) else float("nan")
        out += ["", "| single kind (0.9 s), middle | music on: first | then | music off: first | then |", "|---|---|---|---|---|"]
        for k in ks:
            out.append("| %s | %.2f | %.2f | %.2f | %.2f |" % (k, mid(rows, k), mid(again, k), mid(rows, k + " / no music"), mid(again, k + " / no music")))
    return out


def paired(rows):
    """The same moments of the same runs before and now (paired_kinds.py --json), 0.9 s each, no music: lines of a table."""
    out = ["", "## The same moments before and now", "", "0.9 s each, without music, the same moment of the same run in the render of before and in the one of now (`tools/audio/paired_kinds.py`): what changed is the sound, not the windows.",
           "", "| kind | moments | before, middle | now, middle | difference, mean | difference, middle |", "|---|---|---|---|---|---|"]
    for k in dict.fromkeys(r["k"] for r in rows):
        v = {}
        for r in rows:
            if r["k"] == k:
                v.setdefault((r["n"], r["t"]), {})[r["v"]] = r["p"][0]
        a, b = [q["before"] for q in v.values()], [q["now"] for q in v.values()]
        d = [y - x for x, y in zip(a, b)]
        out.append("| %s | %d | %.2f | %.2f | %+.2f | %+.2f |" % (k, len(v), np.median(a), np.median(b), np.mean(d), np.median(d)))
    return out


LEVELS = (("pop_over", "a pop over the wheels before it"), ("land_over_bed", "a landing over what is heard in the air"), ("land_over_roll", "a landing over the wheels before the jump"),
          ("land_over_after", "a landing over the wheels after it"), ("lock_over", "a lock over the air before it"), ("grind_over_roll", "a grind over the wheels"),
          ("air_drop", "how far it falls when the wheels leave the ground"), ("push_over", "a push over the wheels"),
          ("pop_high", "a pop, 1.2 to 4 kHz"), ("pop_top", "a pop, 4 to 11 kHz"), ("land_high", "a landing, 1.2 to 4 kHz"), ("land_top", "a landing, 4 to 11 kHz"),
          ("grind_high", "a grind, 1.2 to 4 kHz"), ("grind_top", "a grind, 4 to 11 kHz"),
          ("rollis_high", "the wheels, 1.2 to 4 kHz against all of their sound"), ("rollis_top", "the wheels, 4 to 11 kHz against all of their sound"))


def levels(real, before, now):
    """Films of real skating, ours before and ours now, side by side (mix_check.py films --json): lines of a table."""
    show = lambda q: "%.1f (%.1f to %.1f, %d)" % (q["median"], q["p10"], q["p90"], q["n"]) if q and q.get("n") else "-"
    old = (before or {}).get("heard", {})
    out = ["", "## Levels beside films of real skating", "", "dB, the middle of all that were measured (10 to 90 % of them, how many). Films: `tools/audio/real_events.py` (refs/clips, study only); ours, as heard with music:",
           "`tools/audio/mix_check.py films DIR --json FILE`. Bands: how far the same moment stands over the wheels in that band.", "", "| | real films | ours before | ours now |", "|---|---|---|---|"]
    for k, name in LEVELS:
        if now["heard"].get(k, {}).get("n"):
            out.append("| %s | %s | %s | %s |" % (name, show(real.get(k)), show(old.get(k)), show(now["heard"][k])))
    for k, name in (("heard", "everything"), ("skate", "the skating alone"), ("place", "the place alone"), ("music", "the music alone")):
        q, w = now["loud"].get(k), (before or {}).get("loud", {}).get(k)
        if q:
            out.append("| %s, LUFS | | %s | %.1f |" % (name + ("" if k == "heard" else " (before the volume settings)"), "%.1f" % w["lufs"] if w else "-", q["lufs"]))
    return out


def library_groups():
    m = json.load(open(MANIFEST))
    return sorted({"fs:" + f["author"] for f in m["files"] if f["source_id"].startswith("fs_")})


def ref_clips(secs):
    """The other side and the real thing, by rule."""
    import testset as ts
    out = []
    key = json.load(open(ROOT / "rounds/01/pairs_key/key.json"))["pairs"]
    for p, v in sorted(key.items()):
        f = ROOT / "rounds/01/pairs/out" / p / (("B" if v["ours"] == "A" else "A") + ".wav")
        if f.exists():
            out.append({"side": "game", "name": "%s: %s @%.0f s" % (p, Path(v["their_film"]["film"]).name, v["their_film"]["start"]), "x": alib.load(f)[: int(secs * SR)], "without": sorted(ts.GAME)})
    for f, at in ts.GAME.items():
        two = [t for t in at if t + 5 in at]
        for t in two[::2]:
            out.append({"side": "game", "name": "%s @%g s" % (f, t), "x": alib.load(ts.GAMES / f, start=t or None, dur=secs), "without": sorted(ts.GAME)})
    for f, at in ts.RAW.items():
        two = [t for t in at if t + 5 in at]
        for t in two[::4]:
            out.append({"side": "tape", "name": "%s @%g s" % (f, t), "x": alib.load(ts.REAL / f, start=t or None, dur=secs), "without": [f]})
    return out


def blind(clips, seed=5):
    """Random names, random order; the key stays here."""
    order = list(range(len(clips)))
    random.Random(seed).shuffle(order)
    return [(hashlib.sha256(b"%d %d" % (seed, i)).hexdigest()[:10], clips[i]) for i in order]


def stats(v):
    v = np.array(v, dtype=float)
    return {"n": int(len(v)), "median": round(float(np.median(v)), 2), "lowest": round(float(v.min()), 2), "under_half": int((v < 0.5).sum()), "over_08": int((v >= 0.8).sum())} if len(v) else {"n": 0}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ours", default="")
    ap.add_argument("--before", default="")
    ap.add_argument("--secs", type=float, default=10.0)
    ap.add_argument("--out", default="")
    ap.add_argument("--json", default="")
    ap.add_argument("--norefs", action="store_true")
    ap.add_argument("--nokinds", action="store_true")
    ap.add_argument("--only", default="", help="only the runs whose names begin so")
    ap.add_argument("--game", default="", help="the frozen copy the runs were rendered from, when its library is not the one in game/")
    ap.add_argument("--again", default="", help="answers kept by --json: only the report is written anew, nothing is heard")
    ap.add_argument("--live", action="store_true", help="ours was rendered live (render_sound.py --live)")
    ap.add_argument("--paired", default="", help="answers of paired_kinds.py --json")
    ap.add_argument("--later", action="append", default=[], help="answers (--json) about some of the runs after a change; may be given several times (the first is the one that counts)")
    ap.add_argument("--later-what", action="append", default=[], help="what was changed, one for each --later")
    ap.add_argument("--levels", default="", help="what mix_check.py films --json measured in these runs")
    ap.add_argument("--levels-before", default="")
    ap.add_argument("--films", default=str(ROOT / "work/audio/r2/real_events.json"))
    a = ap.parse_args()
    if a.again:
        d = json.load(open(a.again))
        a.before = a.before or d["before"]
        text = report(d["rows"], a, d["library"])
        print(text)
        if a.out:
            Path(a.out).write_text(text)
        return
    if a.game:
        global MANIFEST
        MANIFEST = Path(a.game) / "audio/sfx_manifest.json"
    lib = library_groups()
    clips, singles, pairs = [], [], pair_starts()
    for side, d in (("ours", a.ours), ("before", a.before)):
        if not d:
            continue
        for n in [q for q in runs(d) if q.startswith(a.only)]:
            ev = json.load(open(Path(d) / (n + ".json")))["events"]
            x = alib.load(find(d, n))
            dry = mix(d, n, {k: SET[k] for k in ("skate", "place")})
            f, o = place_of(d, n, ev, a.live and side == "ours")
            for t in starts((len(x) / SR - o) / f + 0.01, a.secs, pairs.get(n, ())):
                i = int((f * t + o) * SR)
                if i + a.secs * SR > len(x):
                    continue
                y = x[i:i + int(a.secs * SR)]
                clips.append({"side": side, "name": n, "t": t, "what": "".join(p + ": " for q, p in pairs.get(n, ()) if q == t) + told(ev, t, a.secs), "x": y, "without": lib, "lufs": round(float(alib.lufs(y)), 1)})
                if side == "ours":
                    clips.append({"side": "ours, no music", "name": n, "t": t, "what": "", "x": dry[i:i + int(a.secs * SR)], "without": lib})
            if side == "ours" and not a.nokinds:
                for k, t in kinds_of(ev, (len(x) / SR - o) / f):
                    singles.append({"side": k, "name": n, "t": t, "x": piece(x, f * t + o, 0.9), "dry": piece(dry, f * t + o, 0.9), "without": lib})
    if not a.norefs:
        clips += ref_clips(a.secs)
    # every kind at most EACH times, spread evenly over the runs
    by = defaultdict(list)
    for s in singles:
        by[s["side"]].append(s)
    few = []
    for k, v in by.items():
        step = max(1, len(v) / EACH)
        for q in [v[int(i * step)] for i in range(min(EACH, len(v)))]:
            few.append(q)
            few.append({**q, "side": q["side"] + " / no music", "x": q["dry"]})
    J = Judge()
    res = []
    todo = blind(clips + few)
    for (h, c), (p, held) in zip(todo, J.ask([c for _, c in todo])):
        res.append({"id": h, "side": c["side"], "name": c["name"], "t": c.get("t"), "what": c.get("what", ""), "lufs": c.get("lufs"), "p": p, "held": held})
    if a.json:
        Path(a.json).write_text(json.dumps({"ours": a.ours, "before": a.before, "library": lib, "rows": res}, indent=1) + "\n")
    text = report(res, a, lib)
    print(text)
    if a.out:
        Path(a.out).write_text(text)


def report(res, a, lib):
    pick = lambda s: [r for r in res if r["side"] == s]
    row = lambda s, r: "| %s | %d | %.2f | %.2f | %d | %.2f | %.2f | %d |" % (s, len(r), *(lambda p, h: (p["median"], p["lowest"], p["under_half"], h["median"], h["lowest"], h["under_half"]))(stats([q["p"][0] for q in r]), stats([q["held"][0] for q in r])))
    out = ["# Blind listening, round 2", "", "Written by `tools/audio/listening_round2.py` (what is heard, which clips and why: its first lines). Ten seconds each, unlabelled, in random order, heard by the model of",
           "`research/listening_model.md`. `p` is what it gives to \"a recording of real skateboarding\" (the rest goes to other real sounds, synthetic, video game); `held` is the same",
           "by a classifier that was fitted without the %d recordists in our library (ours), without that tape (tapes) or without any of the games (games)." % len(lib), "",
           "| | clips | p, middle | p, lowest | under 0.5 | held, middle | held, lowest | under 0.5 |", "|---|---|---|---|---|---|---|---|"]
    for s, name in (("ours", "ours, music on, as in the game"), ("ours, no music", "ours, music off"), ("before", "the sound before, music on, same runs"),
                    ("game", "the games"), ("tape", "tapes of real skating")):
        if pick(s):
            out.append(row(name, pick(s)))
    if getattr(a, "later", ""):
        w = stats([r["p"][0] for r in json.load(open(a.later[0]))["rows"] if r["side"] == "ours"])
        out += ["", "The rows of ours above are the first hand-over of the round; as the sound is now, music on: %d clips, middle %.2f, lowest %.2f, %d under 0.5 (\"Heard once more\", below)." % (
            w["n"], w["median"], w["lowest"], w["under_half"])]
    out += ["", "## Ours, clip by clip", "", "| run | from | moves in it | LUFS | p | held | p without music |" + (" p before |" if a.before else ""), "|---|---|---|---|---|---|---|" + ("---|" if a.before else "")]
    look = {(r["side"], r["name"], r["t"]): r for r in res}
    for r in sorted(pick("ours"), key=lambda r: (r["name"], r["t"])):
        n = look.get(("ours, no music", r["name"], r["t"]))
        b = look.get(("before", r["name"], r["t"]))
        out.append("| %s | %g s | %s | %s | %.2f | %.2f | %s |" % (r["name"], r["t"], r["what"], r["lufs"], r["p"][0], r["held"][0], "%.2f" % n["p"][0] if n else "") + (" %s |" % ("%.2f" % b["p"][0] if b else "") if a.before else ""))
    if pick("game") or pick("tape"):
        out += ["", "## The others, clip by clip", "", "| side | clip | p real | p game | held real | held game |", "|---|---|---|---|---|---|"]
        for r in sorted(pick("game") + pick("tape"), key=lambda r: (r["side"], r["name"])):
            # (fitted without any game it cannot say game)
            out.append("| %s | %s | %.2f | %.2f | %.2f | %s |" % (r["side"], r["name"], r["p"][0], r["p"][3], r["held"][0], "%.2f" % r["held"][3] if len(r["held"]) > 3 else "-"))
    ks = [k for k in KINDS if pick(k)]
    if ks:
        out += ["", "## Single kinds, as they sound in the game", "", "0.9 s around the moment (real single events of other people's: 87 %% recognised, research/listening_model.md), at most %d of a kind, spread over the runs." % EACH, "",
                "| kind | heard | with music: p middle | over 0.5 | without music: p middle | over 0.5 | held, without music: middle |", "|---|---|---|---|---|---|---|"]
        for k in ks:
            w, d = pick(k), pick(k + " / no music")
            out.append("| %s | %d | %.2f | %d%% | %.2f | %d%% | %.2f |" % (k, len(w), np.median([q["p"][0] for q in w]), round(100 * np.mean([q["p"][0] >= 0.5 for q in w])),
                                                                     np.median([q["p"][0] for q in d]), round(100 * np.mean([q["p"][0] >= 0.5 for q in d])), np.median([q["held"][0] for q in d])))
    if getattr(a, "paired", ""):
        out += paired(json.load(open(a.paired)))
    if getattr(a, "later", ""):
        for f, what in zip(a.later, list(a.later_what) + ["after a change"] * len(a.later)):
            out += later(res, json.load(open(f))["rows"], what)
    if a.levels:
        now = json.load(open(a.levels))
        real = json.load(open(a.films))["summary"]["clean"] if Path(a.films).exists() else {}
        out += levels(real, json.load(open(a.levels_before)) if a.levels_before else None, now)
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    main()
