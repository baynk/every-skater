#!/usr/bin/env python3
"""The ten final sound pairs without music, from the director's list of moments to the report, with ONE command (outside the gate; it asks for its own turns there):

  .venv/bin/python -I tools/audio/final_pairs.py NAME DIRECTOR_DIR [--freeze] [--game work/snap/sound_base]

  NAME           m55, app_nov30, ...: everything is made under it (a name is never made over: a second run goes on where the first ended, and makes again only what is new in the list, the tape or the game)
  DIRECTOR_DIR   work/director2/pairs_m55: spec.json (ids, films, starts), tapes/FILM.json, films/FILM_log.json
  --freeze       first throws away my frozen copy and makes it again from main's game as it is now (tools/snap.sh of main's tree; says which commit)

Makes   work/sound2/pairs_NAME/       renders (render_sound.py --bare, so --nomusic=1: the place as it is with the music off), one log each, made.json (of which tape, which game)
        work/sound2/sp_NAME/sNN/      A.wav B.wav (for the listening model), work/sound2/sp_NAME_key/
        rounds/02/sound/NAME/pairs/   what the critic gets: sNN/sheet.jpg, table.md, what.txt; rounds/02/sound/NAME/key/ is not for the critic
        rounds/02/sound/NAME_pairs.md the report
Steps (each by itself: --step renders | make | listen | report). Theirs are the same six pieces as in every set before (PIECES); nothing is downloaded, nothing in the game is changed.
"""
import argparse, collections, hashlib, json, math, os, re, shutil, subprocess, sys, time
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import sound_pairs as P

ROOT = Path(__file__).resolve().parents[2]
MAIN = Path(".")
SR = alib.SR
PIECES = {"A": ("refs/clips/games/skate3-x360-360p.mp4", 0.0, 10.0), "B": ("refs/clips/games/skate3-x360-360p.mp4", 10.0, 10.0), "C": ("refs/clips/games/skate3-x360-360p.mp4", 20.0, 10.0),
          "D": ("refs/clips/games/skate3-x360-360p.mp4", 155.0, 10.0), "E": ("refs/clips/games/skater-xl-clip.mp4", 0.0, 8.3), "F": ("refs/clips/games/thps34-pc-a.mp4", 40.0, 7.5)}
WHICH = dict(zip(["s%02d" % k for k in range(1, 11)], "EBFCCDAEBF"))       # (as in every set before)
SAME = 0.004                                                              # s of the simulation an event of the render may lie off the film's (they are the same run: the same time to the last digit)
COUNTED = ("pop", "land", "lock", "catch", "bail", "grind_end", "push", "grab", "flip")
LIBRARY = ROOT / "rounds/02/sound/library_s4.sha256"


# ---- the list

def moments(d):
    d, out = Path(d), []
    for p in json.load(open(d / "spec.json"))["pairs"]:
        n = Path(p["ours"]["film"]).stem
        t = d / "tapes" / (n + ".json")
        if not t.exists():
            raise SystemExit("no tape for %s: %s" % (p["id"], t))
        out.append(dict(id="s" + p["id"][1:], q=p["id"], what=p["what"], start=float(p["ours"]["start"]), secs=float(p.get("secs", P.SECS)), name=n, tape=t, film_log=d / "films" / (n + "_log.json")))
    if [q["id"] for q in out] != list(WHICH):
        raise SystemExit("the list is not q01 to q10: %s" % [q["q"] for q in out])
    return out


def render_secs(start, secs):
    return math.ceil(start + secs + 1.5)                                    # (1 s after it is read too: sound_pairs.to)


def buttons(tape):
    """What was pressed: two files with the same buttons are the same run, whatever else is written into them."""
    return hashlib.sha256(json.load(open(tape))["tape"].encode()).hexdigest()


def spec(m, renders, later=None):
    """later: pair -> pictures the film has before the run that the render has not (the list's start is in the film's time)."""
    ps = []
    for q in m:
        f, at, most = PIECES[WHICH[q["id"]]]
        ps.append(dict(id=q["id"], what=q["what"], secs=round(min(q["secs"], most), 2), ours=dict(wav="%s/%s_bare.wav" % (renders, q["id"]), log="%s/%s.json" % (renders, q["id"]), start=round(max(0.0, q["start"] - (later or {}).get(q["id"], 0) / 60.0), 4), film_start=q["start"], tape=q["name"]),
                       theirs=dict(file=f, start=at, stretch=WHICH[q["id"]])))
    return dict(about="sound without music: ours = the director's ten final moments, theirs = the six pieces without music; only SIX different pieces of three games, four of them used twice", pairs=ps)


def pieces(s):
    u = collections.Counter(p["theirs"]["stretch"] for p in s["pairs"])
    return dict(different=len(u), twice=sum(v == 2 for v in u.values()), used={k: v for k, v in u.items()})


# ---- checks

def stale(old, new):
    return old is None or any(old.get(k) != v for k, v in new.items())


def agree(film, ours, start=0.0, secs=1e9):
    """Of the film's pops, landings, locks ... in those seconds of it: how many the render has, the same kind at the same time of the simulation; how many pictures later the film has them (the middle), and
    how far off that the worst of them is."""
    cut = lambda ev: [e for e in ev if e["e"] in COUNTED]
    left, gap = cut(ours), []
    f = [e for e in cut(film) if start * 60 <= e["frame"] < (start + secs) * 60]
    for e in f:
        c = [o for o in left if o["e"] == e["e"] and abs(o["t"] - e["t"]) <= SAME]
        if c:
            o = min(c, key=lambda o: abs(o["t"] - e["t"]))
            left.remove(o)
            gap.append(e["frame"] - o["frame"])
    later = int(np.median(gap)) if gap else 0
    return dict(same=len(gap), of=len(f), later=later, worst=max((abs(g - later) for g in gap), default=0))


def loudness(a, b):
    la, lb, peak = alib.lufs(a), alib.lufs(b), float(max(np.abs(a).max(), np.abs(b).max()))
    held = peak > P.TOP - 0.005
    ok = abs(la - lb) < 0.3 and peak <= P.TOP + 0.005 and (abs(la - P.TO) < 0.3 or (held and la < P.TO))
    return dict(A=round(la, 1), B=round(lb, 1), peak=round(peak, 2), ok=bool(ok), note="both down together, so that no blow goes over the top" if ok and abs(la - P.TO) >= 0.3 else "")


def library(game, sums):
    ok = n = 0
    for l in open(sums):
        h, f = l.split()
        n += 1
        p = Path(game) / re.sub(r"^game/", "", f)
        ok += p.exists() and hashlib.sha256(p.read_bytes()).hexdigest() == h
    return ok, n


def fingerprint(game):
    h = hashlib.sha256()
    for f in sorted([*Path(game).glob("src/**/*.gd"), Path(game) / "level/col.bin", Path(game) / "audio/sfx_manifest.json"]):
        if f.exists():
            h.update(str(f.relative_to(game)).encode() + f.read_bytes())
    return h.hexdigest()[:12]


def still_true(hear, was, now):
    """What the model heard, but of sounds that are no longer what they were (a new tape, a new start) nothing."""
    return {i: v for i, v in hear.items() if i in now and was.get(i) == now[i]}


def verdicts(key, hear, judge):
    """By the key: which side is ours. (judge: listener.judge with what is known.)"""
    out, sig = {}, lambda z: 1 / (1 + math.exp(-z))
    for i in sorted(key):
        o, r = key[i]["ours"], hear[i]
        t = "B" if o == "A" else "A"
        v = {q: (r[q]["A"], r[q]["B"]) for q in r if isinstance(r[q], dict) and "A" in r[q]}
        j = judge(v, r["music"])
        out[i] = dict({q: "ours" if j[q]["answer"] == o else "theirs" if j[q]["answer"] == t else j[q]["answer"] for q in j}, p_ours=sig(r["real skating"][o]), p_theirs=sig(r["real skating"][t]),
                      music_ours=r["music"]["AB".index(o)], music_theirs=r["music"]["AB".index(t)])
    return out


def count(v, q):
    return dict(collections.Counter(x[q] for x in v.values() if q in x))


def caveats():
    return """- no one with ears has listened. The critic of these pairs sees pictures of sound (`sheet.jpg`, `table.md`); the listening model is a classifier.
- six pieces of theirs (three games), four of them used twice: these are not ten independent pairs (count them as 6 and 4).
- the model is not to be trusted for timing (hits 150 ms late: 7 of 10 known pairs), left and right, what is over 14 kHz, loudness, the mix, or whether it sounds nice; where both are over 0.9 "real" it does not rank them.
- it likes close, clean, dry recordings, as Freesound skaters are, and ours are cut from such recordings: a bias in our favour that is not measured. Of real tapes it has never heard it calls 10 of 87 not real.
- "ours" is what is heard with the music off in the settings (`--nomusic=1`): the place rises by 5.5 dB in the air and 2.25 rolling then, with music by a third of it.
- the place's 5.5 and 2.25 dB were fitted on ten older moments (range of level 16.0 dB); whether a moment is one of those is in the table above ("tape also in the older ten"). Nothing was fitted on this set.
"""


# ---- the steps

def dirs(name):
    r = ROOT / "rounds/02/sound" / name
    return dict(renders=ROOT / "work/sound2" / ("pairs_" + name), pairs=ROOT / "work/sound2" / ("sp_" + name), key=ROOT / "work/sound2" / ("sp_%s_key" % name), round=r, spec=r / "spec.json",
                listen=ROOT / "work/sound2" / ("sp_%s_listen.json" % name), listen_md=ROOT / "work/sound2" / ("sp_%s_listen.md" % name), report=ROOT / "rounds/02/sound" / (name + "_pairs.md"))


def need(a, D, m):
    """Of every pair: is there something to render?"""
    made = json.load(open(D["renders"] / "made.json")) if (D["renders"] / "made.json").exists() else {}
    g = fingerprint(Path(a.game).resolve())
    for q in m:
        secs = render_secs(q["start"], min(q["secs"], PIECES[WHICH[q["id"]]][2]))
        yield stale(made.get(q["id"]), dict(tape=hashlib.sha256(q["tape"].read_bytes()).hexdigest()[:16], game=g, secs=secs)) or not (D["renders"] / (q["id"] + "_bare.wav")).exists()


def step_renders(a, D, m):
    import render_sound as R
    made = json.load(open(D["renders"] / "made.json")) if (D["renders"] / "made.json").exists() else {}
    game = Path(a.game).resolve()
    g = fingerprint(game)
    D["renders"].mkdir(parents=True, exist_ok=True)
    for q in m:
        secs = render_secs(q["start"], min(q["secs"], PIECES[WHICH[q["id"]]][2]))
        new = dict(tape=hashlib.sha256(q["tape"].read_bytes()).hexdigest()[:16], game=g, secs=secs)
        if not stale(made.get(q["id"]), new) and (D["renders"] / (q["id"] + "_bare.wav")).exists():
            continue
        bad = R.render(str(q["tape"]), D["renders"], q["id"], secs, a.game, bare_=True)
        R.bare(D["renders"], q["id"])
        made[q["id"]] = new
        json.dump(made, open(D["renders"] / "made.json", "w"), indent=1)
        print(q["id"], q["name"], "rendered, %d s" % secs, "; errors of the game: %d" % len(bad), sorted(set(b[:70] for b in bad))[:2], flush=True)


def together(q, D, secs=1e9):
    """What the film of it and the render of it have in common in the seconds of the pair (None: there is no log of the film)."""
    if not q["film_log"].exists():
        return None
    ev = lambda f: json.load(open(f))["events"]
    return agree(ev(q["film_log"]), ev(D["renders"] / (q["id"] + ".json")), q["start"], min(secs, q["secs"]))


def step_make(a, D, m):
    D["round"].mkdir(parents=True, exist_ok=True)
    s = spec(m, str(D["renders"].relative_to(ROOT)), {q["id"]: together(q, D)["later"] for q in m if together(q, D)})
    old = json.load(open(D["spec"])) if D["spec"].exists() else None
    salt = json.load(open(D["key"] / "key.json"))["salt"] if (D["key"] / "key.json").exists() else None
    json.dump(s, open(D["spec"], "w"), indent=1)
    if old != s and D["pairs"].exists():
        shutil.rmtree(D["pairs"])                                                       # (made by this command, under this name)
    P.make(D["spec"], D["pairs"], D["key"] / "key.json", salt)
    for q in m:
        d = D["round"] / "pairs" / q["id"]
        d.mkdir(parents=True, exist_ok=True)
        for f in ("sheet.jpg", "table.md", "what.txt"):
            shutil.copy(D["pairs"] / q["id"] / f, d / f)
    (D["round"] / "key").mkdir(exist_ok=True)
    for f in D["key"].iterdir():
        shutil.copy(f, D["round"] / "key" / f.name)
    rows = side(json.load(open(D["key"] / "key.json"))["pairs"], D["pairs"])
    (D["round"] / "numbers.md").write_text("\n".join(rows) + "\n")


def side(key, pairs):
    import soundfile as sf
    R = {"ours": [], "theirs": []}
    for i in sorted(key):
        o = key[i]["ours"]
        for who, w in (("ours", o), ("theirs", "B" if o == "A" else "A")):
            x, _ = sf.read(Path(pairs) / i / (w + ".wav"))
            h = P.hits_of(x)
            R[who].append(dict(P.numbers(x), **{b: round(100 * v, 1) for b, v in P.shares(x).items()}, hits_per_s=round(len(h) / (len(x) / SR), 2), rise=round(float(np.median([q["rise"] for q in h])), 1) if h else 0, bright=round(100 * np.mean([q["bright"] for q in h])) if h else 0))
    md = lambda who, b: "%.1f (%.1f to %.1f)" % (np.median([r[b] for r in R[who]]), min(r[b] for r in R[who]), max(r[b] for r in R[who]))
    return ["| measure | ours, middle (least to most) | theirs, middle (least to most) |", "|---|---|---|"] + ["| %s | %s | %s |" % (b, md("ours", b), md("theirs", b)) for b in R["ours"][0] if b != "lufs"]


def step_report(a, D, m):
    import soundfile as sf
    import listener as L
    K = json.load(open(D["key"] / "key.json"))["pairs"]
    S = json.load(open(D["spec"]))
    hear = json.load(open(D["listen"]))
    known = json.load(open(L.KNOWN))["known"]
    V = verdicts(K, hear, lambda v, music: L.judge(v, music, known))
    u, (ok, n) = pieces(S), library(a.game, LIBRARY)
    made = json.load(open(D["renders"] / "made.json"))
    older = {buttons(p) for p in (MAIN / "work/pairs2/tapes").glob("*.json")}
    rows, warn = [], []
    for q in m:
        i = q["id"]
        x = {s: sf.read(D["pairs"] / i / (s + ".wav"))[0] for s in "AB"}
        l = loudness(x["A"], x["B"])
        secs = next(p["secs"] for p in S["pairs"] if p["id"] == i)
        ag = together(q, D, secs)
        rows.append("| %s / %s | %s | %s | %.1f, %.1f s | %s%s | %s | %d of %d | %s |" % (i, q["q"], q["what"], q["name"], q["start"], secs, "ok %.1f" % l["A"] if l["ok"] else "NOT OK A %.1f B %.1f peak %.2f" % (l["A"], l["B"], l["peak"]), " (held)" if l["note"] else "",
                                                                                         "no film log" if ag is None else "%d of %d, %d pictures later in the film%s%s" % (ag["same"], ag["of"], ag["later"], "" if ag["worst"] == 0 else " (worst %d off)" % ag["worst"], "" if ag["same"] == ag["of"] else " NOT the same run?"), K[i]["found"][0], K[i]["found"][1], "yes" if buttons(q["tape"]) in older else "no"))
        if not l["ok"]:
            warn.append("%s: loudness" % i)
        if ag and ag["same"] != ag["of"]:
            warn.append("%s: the render and the film part (%d of %d)" % (i, ag["same"], ag["of"]))
        if ag and ag["worst"] > 1:
            warn.append("%s: an event lies %d pictures off where the others of it are" % (i, ag["worst"]))
    if u["different"] != 6:
        warn.append("there are %d pieces of theirs, not six" % u["different"])
    if ok != n:
        warn.append("the library of the frozen copy is not library_s4: %d of %d" % (ok, n))
    found = [K[i]["found"] for i in K]
    T = ["# Ten sound pairs without music, set `%s` (made by `tools/audio/final_pairs.py %s %s`)" % (a.name, a.name, a.dir), "",
         "Frozen game: `%s`, fingerprint `%s`%s; library %d of %d files as in `library_s4.sha256`. Moments: `%s/spec.json`. **The critic gets `rounds/02/sound/%s/pairs/s01 ... s10` only** (pictures and tables; ids s01..s10 are the director's q01..q10)." % (
             a.game, fingerprint(Path(a.game)), ", made from main's `%s`" % (ROOT / "work/sound2" / ("frozen_%s.txt" % a.name)).read_text().strip() if (ROOT / "work/sound2" / ("frozen_%s.txt" % a.name)).exists() else "", ok, n, a.dir, a.name),
         "The key (`rounds/02/sound/%s/key`) is not for the critic." % a.name, "", "## Checks", "",
         "| pair | what | tape | start, seconds | loudness, LUFS (want %g) | film and render: same events | the game's hits the eyes found | tape also in the older ten |" % P.TO, "|---|---|---|---|---|---|---|---|"] + rows + ["",
         "Pieces of theirs: %d different (%s), %d used twice. Hits of ours found: %d of %d. %s" % (u["different"], ", ".join("%s x%d" % kv for kv in sorted(u["used"].items())), u["twice"], sum(f for f, _ in found), sum(w for _, w in found), "**All checks passed.**" if not warn else "**Not all right: " + "; ".join(warn) + ".**"), "",
         "## What the two sides are like (`%s/numbers.md`)" % a.name, ""] + (D["round"] / "numbers.md").read_text().splitlines() + ["", "## The listening model (not labelled; the refitted probe, `judge.md` says what it is worth)", "",
         "| pair | what | theirs | p(real): ours | theirs | real skating | board in front |", "|---|---|---|---|---|---|---|"]
    for q in m:
        i = q["id"]
        v = V[i]
        T.append("| %s | %s | %s | %.2f | %.2f | %s | %s |" % (i, q["what"], WHICH[i], v["p_ours"], v["p_theirs"], v.get("real skating", "-"), v.get("board in front", "-")))
    by = collections.defaultdict(list)
    for i, v in V.items():
        by[WHICH[i]].append(v.get("real skating", "-"))
    weak = ["%s (ours %.2f, theirs %.2f)" % (i, v["p_ours"], v["p_theirs"]) for i, v in sorted(V.items()) if v["p_ours"] < 0.5]
    both = [i for i, v in sorted(V.items()) if v["p_ours"] > 0.9 and v["p_theirs"] > 0.9]
    T += ["", "Ours is under 0.5 to it (it would not call it a recording of skateboarding) in: %s. Both over 0.9 (not ranked) in: %s." % (", ".join(weak) or "none", ", ".join(both) or "none")]
    T += ["", "Real skating: **%s**. By piece of theirs: %s. Board in front: %s." % (count(V, "real skating"), "; ".join("%s %s" % (k, ", ".join(x)) for k, x in sorted(by.items())), count(V, "board in front")), "",
          RANGE(D), "", "## What it is not", "", caveats(), ""]
    (D["report"]).write_text("\n".join(T))
    print("report: %s" % D["report"])
    print(count(V, "real skating"), "found %d of %d" % (sum(f for f, _ in found), sum(w for _, w in found)), "warnings:", warn or "none")


def RANGE(D):
    import soundfile as sf
    K = json.load(open(D["key"] / "key.json"))["pairs"]
    v = sorted(P.numbers(sf.read(D["pairs"] / i / (K[i]["ours"] + ".wav"))[0])["range"] for i in K)
    mid = float(np.median(v))
    return "Range of level of ours, 95th less 10th percentile: %.1f dB (%.1f to %.1f); the aim was 15 to 16 (theirs 13.3, real tapes 14.4): **%s**." % (mid, v[0], v[-1], "inside it" if 15.0 <= mid <= 16.0 else "not inside it")


def step_listen(a, D, m):
    now = {q["id"]: hashlib.sha256(b"".join((D["pairs"] / q["id"] / (k + ".wav")).read_bytes() for k in "AB")).hexdigest()[:16] for q in m}
    sums = D["listen"].with_name(D["listen"].stem + "_of.json")
    if D["listen"].exists():
        was = json.load(open(sums)) if sums.exists() else {}
        json.dump(still_true(json.load(open(D["listen"])), was, now), open(D["listen"], "w"), indent=1)
    json.dump(now, open(sums, "w"), indent=1)
    env = {**os.environ, "LISTEN_DEV": "cpu"}
    r = subprocess.run([sys.executable, "-I", str(ROOT / "tools/audio/listener.py"), "pairs", str(D["pairs"]), "--json", str(D["listen"]), "--md", str(D["listen_md"])], env=env, timeout=140)
    if r.returncode:
        raise SystemExit("the listening model did not come to its end (%d)" % r.returncode)


# ---- all of it

def gate(what, cmd, short=True, secs=148):
    r = subprocess.run([sys.executable, str(ROOT / "tools/heavy.py"), "run"] + (["--short"] if short else []) + ["--what", "sound: " + what, "--", "timeout", str(secs)] + cmd, cwd=ROOT)
    return r.returncode


def card_free(who, sleep, most=5400, every=20):
    """Is nobody drawing (tools/gpu.py who)? Asked every 20 s before a slot of the gate is taken: one that sits in a slot waiting for the card keeps it from everybody. (A turn is taken by the renders themselves.)"""
    waited = 0
    while who().strip() != "nobody":
        if waited >= most:
            return False
        sleep(every)
        waited += every
    return True


def main(a):
    D = dirs(a.name)
    if a.freeze:
        head = lambda: subprocess.run(["git", "-C", str(MAIN), "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
        dirty = lambda: subprocess.run(["git", "-C", str(MAIN), "status", "--short", "--", "game"], capture_output=True, text=True, check=True).stdout.strip()
        h = head()
        if dirty():
            raise SystemExit("main's game is not clean: not frozen")
        subprocess.run(["zsh", str(MAIN / "tools/snap.sh"), Path(a.game).name], check=True)
        if head() != h or dirty():
            raise SystemExit("main moved while it was copied: run it again")
        (ROOT / "work/sound2" / ("frozen_%s.txt" % a.name)).write_text(h[:10] + "\n")
    m = moments(a.dir)
    me = [sys.executable, "-I", str(Path(__file__).resolve()), a.name, str(a.dir), "--game", str(a.game)]
    steps = [("renders", False), ("make", True), ("listen", True)]
    for s, short in steps:
        for attempt in range(3):
            if s == "renders" and any(need(a, D, m)) and not card_free(lambda: subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "who"], capture_output=True, text=True).stdout, time.sleep):
                raise SystemExit("the card was not free in an hour and a half")
            if gate("%s: %s" % (a.name, s), me + ["--step", s], short, 148 if short else 1150) == 0:
                break
        else:
            raise SystemExit("the step %s did not come to its end in three tries" % s)
    step_report(a, D, m)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name")
    ap.add_argument("dir")
    ap.add_argument("--game", default=str(ROOT / "work/snap/sound_base"))
    ap.add_argument("--freeze", action="store_true")
    ap.add_argument("--step", choices=["renders", "make", "listen", "report"])
    a = ap.parse_args()
    if not re.fullmatch(r"[a-z0-9_]+", a.name):
        raise SystemExit("a name is of a to z, 0 to 9 and _")
    if a.step:
        {"renders": step_renders, "make": step_make, "listen": step_listen, "report": step_report}[a.step](a, dirs(a.name), moments(a.dir))
    else:
        main(a)
