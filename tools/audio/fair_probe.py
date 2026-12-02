#!/usr/bin/env python3
"""Is "ours sounds real, theirs does not" the sound or where it comes from? The classifier of listen.py fitted anew without every recordist of our library, without every game film and without
the skate tapes it is compared with; and asked about the critic's pairs, with and without music.

  .venv/bin/python tools/gpu.py run -- .venv/bin/python -I tools/audio/fair_probe.py hear [--secs 120]     (ask again until it says done; needs work/audio/fair/stems, see below)
  .venv/bin/python -I tools/audio/fair_probe.py judge [--md OUT] [--json OUT]

Stems of the runs in the critic's films: render_sound.py of the same tapes into work/audio/fair/stems (NAME_skate, NAME_place, NAME_music); a clip is found in them by its hits.
"""
import argparse, hashlib, json, re, sys, time
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
KEEP = alib.ROOT / "work/audio/fair"
STEMS = KEEP / "stems"
PAIRS = next(p for p in (alib.ROOT / "rounds/02/pairs/out", (alib.ROOT / "work").resolve().parent / "rounds/02/pairs/out") if p.exists() or p.parent == alib.ROOT)
SONGS = ["square-people-write-it-down", "yellow-cop-run-run", "quantum-jazz-orbiting-a-distant-planet", "angstbreaker-two-thirds-straight-edge", "broke-for-free-my-always-mood"]
OVER = [None, -12.0, -6.0, 0.0, 6.0, 12.0]           # LUFS of the music against the skating
CLASSES3 = ["real", "other", "synth"]


def our_authors():
    """Whoever recorded something that is in the library (or its beds), as validate_listen names groups."""
    from sources import all_sources
    S = all_sources()
    out = set()
    for f in json.load(open(alib.ROOT / "game/audio/sfx_manifest.json"))["files"]:
        s = S.get(f["source_id"])
        if s:
            out.add(("fs:" if f["source_id"].startswith("fs_") else "other:") + s["author"])
    return out


def left(y, g, ours):
    """Which clips may be learned from: no game, no study tape, nothing of a recordist of ours."""
    return np.array([not (int(c) == 3 or str(k).startswith("raw-") or str(k) in ours) for c, k in zip(y, g)])


def over(x, music, db):
    if db is None:
        return x
    n = min(len(x), len(music))
    return x[:n] + music[:n] * 10 ** ((alib.lufs(x) + db - alib.lufs(music)) / 20)


def envelope(x):
    h = SR // 200
    y = signal.sosfilt(signal.butter(2, [1500, 9000], "band", fs=SR, output="sos"), x)
    e = np.sqrt((y[:len(y) // h * h].reshape(-1, h) ** 2).mean(axis=1)) + 1e-6
    d = np.maximum(np.diff(np.log(e), prepend=np.log(e[0])), 0.0)
    return d - d.mean()


def where(long, clip, near, within=3.0):
    """Where in `long` (s) this clip begins: there its rises fall on those of `long` (`near`: where it is thought to)."""
    a, b = envelope(long), envelope(clip)
    best = None
    for i in range(max(0, int((near - within) * 200)), min(len(a) - len(b), int((near + within) * 200)) + 1):
        s = float(np.dot(a[i:i + len(b)], b))
        if best is None or s > best[0]:
            best = (s, i)
    return best[1] / 200.0


def song(k):
    m = json.load(open(alib.ROOT / "game/audio/music_manifest.json"))["tracks"]
    t = next(t for t in m if SONGS[k % len(SONGS)] in t["file"])
    return alib.load(alib.ROOT / "game" / t["file"].replace("res://", ""), start=(t.get("drop") or 5.0) + 4.0, dur=10.0)


def clips():
    """name -> {side, make}"""
    from pairs_sound import RAW, CLIPS
    C = {}
    level = lambda x: x * 10 ** ((-23.0 - alib.lufs(x)) / 20)
    key = json.load(open(alib.ROOT / "rounds/02/pairs_key/key.json"))["pairs"]
    kb = alib.ROOT / "rounds/02/pairs_key/key_p05b.json"
    if kb.exists():
        key.update(json.load(open(kb))["pairs"])
    for p, q in sorted(key.items()):
        ours = q["ours"]
        for side, l in (("ours", ours), ("theirs", "B" if ours == "A" else "A")):
            f = PAIRS / p / (l + ".wav")
            C[f"{side} {p}"] = dict(side=side, pair=p, make=(lambda f=f: level(alib.load(f))))
        film = Path(q["our_film"]["film"]).stem
        if (STEMS / f"{film}_skate.wav").exists() or spot(f"ours bare {p} None").exists():          # (what has been heard stays in the tables when the renders are gone)
            def bare(f=PAIRS / p / (ours + ".wav"), film=film, at=float(q["our_film"]["start"])):
                clip = alib.load(f)
                sk = alib.load(STEMS / f"{film}_skate.wav")
                i = int(where(sk, clip, at) * SR)
                pl = alib.load(STEMS / f"{film}_place.wav")
                n = min(len(clip), len(sk) - i, len(pl) - i)
                return (sk[i:i + n] + pl[i:i + n]) * 10 ** (-1.8 / 20)
            k = len([1 for c in C if c.startswith("ours bare ")])
            for db in OVER:
                C[f"ours bare {p} {db}"] = dict(side="ours, music %s" % ("none" if db is None else "%+d dB" % db), pair=p, make=(lambda b=bare, db=db, k=k: level(over(b(), song(k), db))))
    for k, (f, t) in enumerate(RAW):
        for db in OVER:
            C[f"raw {f}@{t} {db}"] = dict(side="real tape, music %s" % ("none" if db is None else "%+d dB" % db), pair="", make=(lambda f=f, t=t, k=k, db=db: level(over(alib.load(CLIPS / f, start=t or None, dur=10.0), song(k), db))))
    import ask_lm
    import functools
    sets = functools.lru_cache(1)(ask_lm.known)
    for s in ask_lm.SETS:
        if s != "quiet" and (s != "bad mix" or len(list(STEMS.glob("*_skate.wav"))) >= 6 or spot("known bad mix|0|good").exists()):          # (how loud a clip is the probe does not hear: alib.condition)
            for k in range(10):
                for i, side in enumerate(("good", "bad")):
                    C[f"known {s}|{k}|{side}"] = dict(side="known", pair="", make=(lambda s=s, k=k, i=i: sets(s)[k][i]))
    for k in range(len(SONGS)):
        C[f"song {k}"] = dict(side="song alone", pair="", make=(lambda k=k: level(song(k))))
    return C


def known_table(out, which):
    """set -> right / undecided / wrong of the known pairs (ask_lm.py), by p(real) of the old or the refitted probe."""
    from aesthetics import count
    return count({k[6:]: {which: v[which]} for k, v in out.items() if k.startswith("known ")}).get(which, {})


def spot(name):
    return KEEP / "feats" / (hashlib.sha1(name.encode()).hexdigest()[:20] + ".npz")


def hear(secs):
    from listen import Ears
    (KEEP / "feats").mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    C = clips()
    todo = [n for n in C if not spot(n).exists()]
    if not todo:
        print("done", len(C))
        return
    ears = Ears()
    for i in range(0, len(todo), 8):
        if time.time() - t0 > secs:
            print("not done: %d left" % (len(todo) - i))
            return
        part = [n for n in todo[i:i + 8] if not spot(n).exists()]          # (another one may have been at it)
        if not part:
            continue
        f = ears.embed([alib.condition(C[n]["make"]()) for n in part])
        for j, n in enumerate(part):
            np.savez(spot(n), **{k: f[k][j] for k in ("ast", "unf", "gen", "tags")})
    print("done", len(C))


def probe_fair():
    """(the refitted probe, what it was fitted on, how well it does on sources it has not seen)"""
    from sklearn.model_selection import StratifiedGroupKFold
    from listen import probe_x, probe_predict
    from validate_listen import auc, fit, load_feats
    truth, d, names, y, g, kind = load_feats()
    ours = our_authors()
    keep = left(y, g, ours) & (kind != "tiny")
    X = probe_x({k: d[k] for k in ("ast", "unf", "gen")}, None)
    Xk, yk, gk = X[keep], y[keep], g[keep]
    C, best = 0.003, None
    for c in (0.0003, 0.001, 0.003, 0.01, 0.03, 0.1):
        P = np.zeros((len(yk), 3))
        for a, b in StratifiedGroupKFold(5, shuffle=True, random_state=1).split(Xk, yk, gk):
            P[b] = probe_predict(Xk[b], fit(Xk[a], yk[a], c))
        s = -np.mean(np.log(P[np.arange(len(yk)), yk] + 1e-6))
        if best is None or s < best[0]:
            best, C, Pb = (s, c), c, P
    info = dict(clips={CLASSES3[i]: int((yk == i).sum()) for i in range(3)}, sources={CLASSES3[i]: len(set(gk[yk == i])) for i in range(3)}, C=C, dropped=int((~keep & (kind != "tiny")).sum()),
                auc_real_against_the_rest_on_unseen_sources=round(auc(Pb[:, 0], (yk == 0).astype(int)), 3), authors_of_ours=len(ours),
                of_ours_among_real=int(((y == 0) & (kind != "tiny") & np.array([str(k) in ours for k in g])).sum()))
    P = fit(Xk, yk, C)
    info["mistakes_on_sources_it_has_not_heard"] = mistakes(Pb[:, 0], yk)
    m = kind != "tiny"
    pg = probe_predict(X[m], P)[:, 0]
    quiet = (y[m] == 3) & (d["tags"][m][:, 137] <= 0.2)
    info["games_without_music"] = [round(float(v), 3) for v in pg[quiet]]
    info["tapes_called_not_real"] = [int((pg[np.array([str(k).startswith("raw-") for k in g[m]]) & (y[m] == 0)] < 0.5).sum()), int((np.array([str(k).startswith("raw-") for k in g[m]]) & (y[m] == 0)).sum())]
    info["games_without_music_called_real"] = [int((pg[quiet] >= 0.5).sum()), int(quiet.sum())]
    info["tapes"] = [round(float(v), 3) for v in pg[np.array([str(k).startswith("raw-") for k in g[m]]) & (y[m] == 0)]]
    info["tapes_and_games_it_was_not_fitted_on"] = unseen(probe_predict(X[m], P)[:, 0], y[m], g[m], d["tags"][m][:, 137])          # (137: Music)
    return P, info


def mistakes(p, y):
    """p(real) of clips it was not fitted on, by class: [mistakes, of so many] (real under 0.5, the others over)."""
    p, y = np.asarray(p), np.asarray(y)
    out = {"real called not real": [int((p[y == 0] < 0.5).sum()), int((y == 0).sum())]}
    for c, n in ((1, "other"), (2, "synth")):
        out[n + " called real"] = [int((p[y == c] >= 0.5).sum()), int((y == c).sum())]
    return out


def unseen(p, y, g, music):
    """The skate tapes and the game films of the old training set, which the refitted probe has not been fitted on: p(real) of each, and how well they are told apart; games split by AST's tag Music (over 0.2)."""
    from validate_listen import auc
    tape = np.array([str(k).startswith("raw-") for k in g]) & (y == 0)
    game = y == 3
    kinds = {"all games": game, "games with music": game & (music > 0.2), "games without music": game & (music <= 0.2)}
    out = {"tapes": dict(n=int(tape.sum()), middle=round(float(np.median(p[tape])), 3)), "auc": {}}
    for k, m in kinds.items():
        if m.any():
            out[k] = dict(n=int(m.sum()), middle=round(float(np.median(p[m])), 3))
            out["auc"][k] = round(float(auc(np.concatenate([p[tape], p[m]]), np.concatenate([np.ones(tape.sum()), np.zeros(m.sum())]).astype(int))), 3)
    return out


def judge():
    from listen import PROBE, probe_predict, probe_x
    P, info = probe_fair()
    old = {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
    out = {}
    for n, c in clips().items():
        if not spot(n).exists():
            continue
        f = {k: v[None] for k, v in np.load(spot(n)).items()}
        x = probe_x(f, None)
        out[n] = dict(side=c["side"], pair=c["pair"], old=float(probe_predict(x, old)[0][0]), fair=float(probe_predict(x, P)[0][0]))
    return out, info


def show(out, info):
    L = ["What the probe was fitted on (no game film, no study tape, none of the %d recordists of our library): real %d clips of %d sources, other %d of %d, imitations %d of %d; %d clips of the old %d left out. On sources it has not seen: AUC %.3f (real against the rest). C %g." % (
        info["authors_of_ours"], info["clips"]["real"], info["sources"]["real"], info["clips"]["other"], info["sources"]["other"], info["clips"]["synth"], info["sources"]["synth"], info["dropped"],
        info["dropped"] + sum(info["clips"].values()), info["auc_real_against_the_rest_on_unseen_sources"], info["C"]), "", "Skate tapes and game films of the old training set, which it has not been fitted on: " + "; ".join("%s %s" % (k, ("%.2f (middle of %d)" % (v["middle"], v["n"])) if "n" in v else ", ".join("AUC %.2f against %s" % (w, u) for u, w in v.items())) for k, v in info["tapes_and_games_it_was_not_fitted_on"].items()) + ".", "", "| side | clips | old probe: p(real), middle (least..most) | refitted: p(real), middle (least..most) |", "|---|---|---|---|"]
    sides = []
    for v in out.values():
        if v["side"] not in sides:
            sides.append(v["side"])
    for s in [s for s in sides if s != "known"]:
        a = [v for v in out.values() if v["side"] == s]
        fm = lambda k: "%.2f (%.2f..%.2f)" % (np.median([v[k] for v in a]), min(v[k] for v in a), max(v[k] for v in a))
        L.append("| %s | %d | %s | %s |" % (s, len(a), fm("old"), fm("fair")))
    L += ["", "Known pairs (ask_lm.py), p(real) higher for the better one / the same / lower of ten:", "", "| probe | " + " | ".join(t for t in known_table(out, "fair")) + " |", "|---|" + "---|" * len(known_table(out, "fair"))]
    for w in ("old", "fair"):
        L.append("| %s | %s |" % ({"old": "old", "fair": "refitted"}[w], " | ".join("%d/%d/%d" % (r["right"], r["order"], r["wrong"]) for r in known_table(out, w).values())))
    ps = sorted({v["pair"] for v in out.values() if v["pair"] and v["side"] == "ours"})
    L += ["", "| pair | ours old / fair | theirs old / fair | ours without music, fair |", "|---|---|---|---|"]
    for p in ps:
        a, b = out[f"ours {p}"], out[f"theirs {p}"]
        c = out.get(f"ours bare {p} None")
        L.append("| %s | %.2f / %.2f | %.2f / %.2f | %s |" % (p, a["old"], a["fair"], b["old"], b["fair"], "%.2f" % c["fair"] if c else "-"))
    bare = [v["fair"] for v in out.values() if v["side"] == "ours, music none"]
    if bare and info.get("games_without_music"):
        w = lambda a, b: float(np.mean([np.mean(x > np.array(b)) for x in a]))
        L += ["", "Where nobody has music, refitted: ours without music (%d clips) higher than a game film without music (%d) in %.0f %% of all pairings; the skate tapes (%d) in %.0f %%; ours higher than a skate tape in %.0f %%." % (
            len(bare), len(info["games_without_music"]), 100 * w(bare, info["games_without_music"]), len(info["tapes"]), 100 * w(info["tapes"], info["games_without_music"]), 100 * w(bare, info["tapes"]))]
    n = [p for p in ps if p != "p05"]
    L += ["", "Pairs (p01..p10 with p05b for p05): ours higher by the refitted probe in %d of %d, by the old one in %d." % (sum(out[f"ours {p}"]["fair"] > out[f"theirs {p}"]["fair"] for p in n), len(n), sum(out[f"ours {p}"]["old"] > out[f"theirs {p}"]["old"] for p in n))]
    return "\n".join(L)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", choices=["hear", "judge"])
    a.add_argument("--secs", type=float, default=110.0)
    a.add_argument("--md")
    a.add_argument("--json")
    a = a.parse_args()
    if a.what == "hear":
        hear(a.secs)
    else:
        o, i = judge()
        print(show(o, i))
        if a.md:
            Path(a.md).write_text(show(o, i) + "\n")
        if a.json:
            json.dump(dict(info=i, clips=o), open(a.json, "w"), indent=1)
