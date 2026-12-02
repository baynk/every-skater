#!/usr/bin/env python3
"""Ten-second pairs, unlabelled: ours beside the games and beside real skate videos, heard by the models that run here (AST, two CLAPs; tools/audio/listen.py).

  .venv/bin/python tools/gpu.py run -- .venv/bin/python -I tools/audio/pairs_sound.py hear OURS_DIR [--secs 120]     hears what has not been heard yet, at most so long; ask again until it says done
  .venv/bin/python -I tools/audio/pairs_sound.py judge OURS_DIR [--md OUT.md] [--json OUT.json]
  OURS_DIR of sound_only.sh --whole or render_sound.py (NAME.wav, what is heard)

Every stretch is brought to -23 LUFS, so that loudness decides nothing, and gets a number for a name. Questions are put as two sets of sentences (CLAP: which set is nearer), and first
to stretches whose answer is known (VALID): a question that cannot tell those apart (AUC under 0.8) is not used. The classifier of research/listening_model.md ("is this a recording of
real skateboarding") is asked as well.
"""
import argparse, hashlib, json, sys, time
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
KEEP = alib.ROOT / "work/audio/pairs"
CLIPS = alib.ROOT / "refs/clips"
QUESTIONS = {
    "skate video": (["a skate video: skateboard wheels, trucks and landings with music", "a filmed skateboarder doing tricks in the street, with music under it", "a skateboarding video part with the real sound of the board"],
                    ["a video game with sound effects and music", "skateboarding video game gameplay", "arcade sound effects and a crowd over music"]),
    "the board in front": (["the loud clear sound of a skateboard rolling, popping and landing", "a skateboard in the foreground, close to the microphone"],
                           ["music playing with no skateboard", "a song, and nothing else", "music and faint noise"]),
    "full": (["a rich, full, professionally mixed sound track with bass, music and sharp sounds", "a full and powerful sound with deep bass"],
             ["a thin, tinny, weak recording", "a quiet, empty recording with no bass"]),
    "hits": (["hard sharp impacts, loud cracks of wood on concrete", "sudden loud bangs of a skateboard hitting the ground"],
             ["soft, muffled, dull sounds without impacts", "a smooth steady sound"]),
}
GAMES = [("games/thps34-pc-c.mp4", 48.7), ("games/thps34-pc-c.mp4", 126.5), ("games/thps34-pc-b.mp4", 137.3), ("games/thps34-pc-a.mp4", 58.0), ("games/thps34-pc-c.mp4", 31.4), ("games/thps34-pc-b.mp4", 38.0),
         ("games/thps34-pc-b.mp4", 49.0), ("games/thps12-pc-a.mp4", 45.0), ("games/thps34-pc-b.mp4", 58.0), ("games/thps12-pc-b.mp4", 70.0)]
VIDEOS = [("real/prod-me-myself-and-i-360p.mp4", t) for t in (70, 100, 130, 160, 190)] + [("real/commons-fredrik-andersson.webm", t) for t in (30, 50, 80)] + [("real/commons-paris-montage.webm", t) for t in (40, 90)]
RAW = [("real/raw-element-spain-2008.mp4", t) for t in (0, 125, 175)] + [("real/raw-hi8-late90s-a.mp4", t) for t in (100, 165, 200)] + [("real/raw-hi8-late90s-b.mp4", t) for t in (30, 65)] + [("real/raw-mayhem-2021.mp4", t) for t in (60, 175)]


def level(x, to=-23.0):
    return x * 10 ** ((to - alib.lufs(x)) / 20)


def thin(x):
    return level(alib.highpass(alib.highpass(x, 500), 500), alib.lufs(x))


def soft(x):
    """The same without its hits: whatever stands over the middle of its own level is brought down to it."""
    h = int(0.002 * SR)
    e = np.sqrt(np.convolve(x ** 2, np.ones(2 * h) / (2 * h), "same")) + 1e-9
    m = np.sqrt(np.median(e ** 2))
    g = np.minimum(1.0, 1.6 * m / e)
    from scipy.ndimage import minimum_filter1d
    g = minimum_filter1d(g, 4 * h)
    g = np.convolve(g, np.ones(2 * h) / (2 * h), "same")
    return level(x * g, alib.lufs(x))


def auc(a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    return float(np.mean([(x > b).mean() + 0.5 * (x == b).mean() for x in a]))


def asked(valid, least=0.8):
    return [k for k, v in valid.items() if v["auc"] >= least]


def wins(a, b, same=1e-9):
    d = np.asarray(a, float) - np.asarray(b, float)
    return int(np.sum(d > same)), int(np.sum(np.abs(d) <= same)), int(np.sum(d < -same))


def ours_windows(d, n=10):
    out = []
    for f in sorted(Path(d).glob("*.wav")):
        if f.stem.rsplit("_", 1)[-1] in ("skate", "place", "music", "in", "out"):
            continue
        dur = alib.duration(f)
        for t in np.arange(3.0, dur - 10.0, 14.0):
            out.append((str(f), float(t)))
    # (spread over the runs)
    return [out[int(i * len(out) / n)] for i in range(n)] if len(out) > n else out


def stretches(d):
    """side -> [(key, samples maker)]"""
    S = {}
    cut = lambda f, t: (lambda: level(alib.load(f, start=t, dur=10.0)))
    S["ours"] = [(f"{f}@{t}", cut(f, t)) for f, t in ours_windows(d)]
    for side, of in (("games", GAMES), ("videos", VIDEOS), ("raw", RAW)):
        S[side] = [(f"{f}@{t}", cut(CLIPS / f, t)) for f, t in of]
    S["videos, thin"] = [(k + "#thin", (lambda m: (lambda: thin(m())))(m)) for k, m in S["videos"]]
    S["raw, soft"] = [(k + "#soft", (lambda m: (lambda: soft(m())))(m)) for k, m in S["raw"]]
    mus = sorted((alib.ROOT / "game/audio/music").glob("*.ogg"))
    S["music alone"] = [(f"{f}@60", cut(f, 60.0)) for f in mus]
    return S


VALID = {"skate video": (("videos", "raw"), ("games",)), "the board in front": (("raw",), ("music alone",)), "full": (("videos",), ("videos, thin",)), "hits": (("raw",), ("raw, soft",))}


def spot(key, path=None):
    tag = key
    f = key.split("@")[0]
    if Path(f).exists():
        tag += str(int(Path(f).stat().st_mtime))
    return KEEP / (hashlib.sha1(tag.encode()).hexdigest()[:20] + ".npz")


def hear(d, secs):
    from listen import Ears, PROBE, probe_x, probe_predict
    KEEP.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    todo = [(k, m) for v in stretches(d).values() for k, m in v if not spot(k).exists()]
    if not todo:
        print("done")
        return
    ears = Ears()
    P = {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
    txt = {n: {q: [m.text(s) for s in QUESTIONS[q]] for q in QUESTIONS} for n, m in (("unf", ears.unf), ("gen", ears.gen))}
    for i in range(0, len(todo), 6):
        if time.time() - t0 > secs:
            print("not done: %d left" % (len(todo) - i))
            return
        part = todo[i:i + 6]
        f = ears.embed([alib.condition(m()) for _, m in part])
        p = probe_predict(probe_x(f, ears.tag.ix), P)
        for j, (k, _) in enumerate(part):
            o = dict(p=p[j], tags=f["tags"][j])
            for n, m in (("unf", ears.unf), ("gen", ears.gen)):
                e = f[n][j] / np.linalg.norm(f[n][j])
                for q in QUESTIONS:
                    a, b = txt[n][q]
                    o[f"{n}:{q}"] = m.scale * (np.mean(e @ a.T) - np.mean(e @ b.T))
            o["skate"] = f["tags"][j, ears.tag.ix["Skateboard"]]
            o["music"] = f["tags"][j, ears.tag.ix["Music"]]
            np.savez(spot(k), **o)
    print("done")


def judge(d):
    S = {side: [(k, np.load(spot(k))) for k, _ in v if spot(k).exists()] for side, v in stretches(d).items()}
    score = lambda o, q: float(np.mean([o["unf:" + q], o["gen:" + q]]))
    val = {}
    for q, (good, bad) in VALID.items():
        a = [score(o, q) for g in good for _, o in S[g]]
        b = [score(o, q) for g in bad for _, o in S[g]]
        val[q] = dict(auc=auc(a, b) if a and b else 0.0, good=len(a), bad=len(b))
    use = asked(val)
    out = dict(validation=val, used=use, sides={}, pairs={})
    for side, v in S.items():
        if v:
            out["sides"][side] = dict(n=len(v), real=float(np.median([o["p"][0] for _, o in v])), game=float(np.median([o["p"][3] for _, o in v])), skate_tag=float(np.median([o["skate"] for _, o in v])),
                                      music_tag=float(np.median([o["music"] for _, o in v])), **{q: float(np.median([score(o, q) for _, o in v])) for q in QUESTIONS})
    for other in ("games", "videos", "raw"):
        n = min(len(S["ours"]), len(S[other]))
        a, b = [o for _, o in S["ours"][:n]], [o for _, o in S[other][:n]]
        out["pairs"][other] = {q: wins([score(o, q) for o in a], [score(o, q) for o in b]) for q in use}
        out["pairs"][other]["real skateboarding (classifier)"] = wins([o["p"][0] for o in a], [o["p"][0] for o in b])
    return out


def show(o):
    L = ["Questions, put first to stretches whose answer is known (AUC; 0.5 is guessing, under 0.8 it is not asked):", ""]
    L += ["- %s: %.2f (%d against %d)%s" % (q, v["auc"], v["good"], v["bad"], "" if q in o["used"] else ": NOT ASKED") for q, v in o["validation"].items()]
    L += ["", "| side | n | p real | p game | tag Skateboard | tag Music | " + " | ".join(o["used"]) + " |", "|---|---|---|---|---|---|" + "---|" * len(o["used"])]
    for s, v in o["sides"].items():
        L.append("| %s | %d | %.2f | %.2f | %.2f | %.2f | %s |" % (s, v["n"], v["real"], v["game"], v["skate_tag"], v["music_tag"], " | ".join("%.2f" % v[q] for q in o["used"])))
    L += ["", "Pairs (ours wins / equal / theirs wins):", ""]
    for other, v in o["pairs"].items():
        L.append("- ours against %s: " % other + "; ".join("%s %d / %d / %d" % (q, *w) for q, w in v.items()))
    return "\n".join(L)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("what", choices=["hear", "judge"])
    a.add_argument("ours")
    a.add_argument("--secs", type=float, default=120.0)
    a.add_argument("--md")
    a.add_argument("--json")
    a = a.parse_args()
    if a.what == "hear":
        return hear(a.ours, a.secs)
    o = judge(a.ours)
    print(show(o))
    if a.md:
        Path(a.md).write_text(show(o) + "\n")
    if a.json:
        Path(a.json).write_text(json.dumps(o, indent=1) + "\n")


if __name__ == "__main__":
    main()
