#!/usr/bin/env python3
"""For a critic who cannot hear: what can be said about the sound of a pair of clips, and what cannot (rounds/02/handoff/listener.md). On the processor, no turn of the card, 40 s for the first pair.

  python3 tools/heavy.py run --short --what "listener" -- timeout 148 .venv/bin/python -I tools/audio/listener.py A.wav B.wav [--json OUT]
  ...                                              tools/audio/listener.py pairs DIR [--json OUT] [--md OUT]       (DIR/NAME/A.wav and B.wav, or films with sound; goes on where OUT.json ends)
  .venv/bin/python -I tools/audio/listener.py can                          what it may be asked and how many known pairs it got right (no model)
  .venv/bin/python -I tools/audio/listener.py learn                        its known answers again, out of fair_probe.py's and aesthetics.py's (then listener_known.json is new)

Ten seconds are heard (the middle, of longer ones), all brought to one loudness. A question is answered only if its listener got the known pairs right (8 of 10 in the sets it must, 80 % over all), and a pair
only where nine of ten known pairs it was as sure about were right. Without `nobody can say` and `undecided` this would be a coin with a decimal point.
"""
import argparse, json, os, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import ask_lm as A

SR = alib.SR
KNOWN = Path(__file__).resolve().parent / "listener_known.json"
PROBE = Path(__file__).resolve().parent / "listen_fair_probe.npz"
MUSIC = 0.2                                        # AST's tag Music, above which there is music in it
SURE, FEW = 0.9, 8
BOTH = 0.9                                         # p(real): two clips that are both over it sound like real skating to it, and which is more so says nothing (real tapes: 10 of 87 it has not heard are under 0.5)
NO_MUSIC = ["skating or kitchen", "no hits", "dull", "imitation", "late hits"]
QUESTIONS = {
    "real skating": dict(by="probe", sets=NO_MUSIC, must=["skating or kitchen", "no hits", "dull", "imitation"], music=False, means="which is more like a recording of real skateboarding (the refitted probe)"),
    "board in front": dict(by="front", sets=["with skating or music alone", "music 12 dB less"], must=["with skating or music alone", "music 12 dB less"], music=True,
                           means="in which the skateboard stands more in front of everything else (sentences, two CLAPs). Not which is better"),
    "mix": dict(by="PQ", sets=A.QUESTIONS["mix"]["sets"], must=A.QUESTIONS["mix"]["must"], music=True, means="which is the fuller and better mix (Audiobox Aesthetics, production quality)"),
}


# ---- what is known

def edges(sets):
    return [a - b for v in sets.values() for a, b in v]


def passes(q, sets):
    w = QUESTIONS[q]
    if any(not sets.get(s) for s in w["sets"]):
        return False
    right = lambda s: sum(a > b for a, b in sets[s])
    return all(right(s) >= 0.8 * len(sets[s]) for s in w["must"]) and sum(right(s) for s in w["sets"]) >= 0.8 * sum(len(sets[s]) for s in w["sets"])


def trust(d, e):
    """(right, of) among the known pairs it was at least as sure about."""
    s = [x for x in e if abs(x) >= abs(d)]
    return sum(x > 0 for x in s), len(s)


def answer(d, e):
    if not d or not e or abs(d) < min(abs(x) for x in e):
        return "undecided"
    r, n = trust(d, e)
    if n < FEW:                                    # (surer than nearly all known pairs: as sure as the surest of them)
        s = sorted(e, key=abs)[-FEW:]
        r, n = sum(x > 0 for x in s), len(s)
    return ("A" if d > 0 else "B") if r >= SURE * n else "undecided"


def judge(values, music, kn):
    """values: question -> (what its listener says of A, of B); music: the tag of A, of B."""
    out = {}
    for q, w in QUESTIONS.items():
        if q not in values:
            continue
        a, b = values[q]
        sets = kn.get(q, {})
        if not passes(q, sets):
            out[q] = dict(answer="nobody can say", A=a, B=b, why="its listener did not get the known pairs right")
        elif q == "real skating" and min(a, b) >= logit(BOTH):
            out[q] = dict(answer="undecided", A=a, B=b, why="both sound like real skating to it (%.3f, %.3f): the difference says nothing" % (1 / (1 + np.exp(-a)), 1 / (1 + np.exp(-b))))
        elif max(music) > MUSIC and not w["music"]:
            out[q] = dict(answer="undecided", A=a, B=b, why="there is music in %s: then it says how loud the music is, not how real the skating is" % ("both" if min(music) > MUSIC else "A" if music[0] > MUSIC else "B"))
        else:
            e = edges(sets)
            r, n = trust(a - b, e)
            out[q] = dict(answer=answer(a - b, e), A=a, B=b, why="of %d known pairs it was as sure about %d were right" % (n, r))
    return out


def learn():
    import aesthetics
    import fair_probe as F
    from listen import probe_predict, probe_x
    P, info = F.probe_fair()
    np.savez(PROBE, **P)
    txt = front_texts()
    say, front = {}, {}
    for n, c in F.clips().items():
        if not F.spot(n).exists():
            raise SystemExit("not heard yet: " + n)
        f = {k: v[None] for k, v in np.load(F.spot(n)).items()}
        say[n] = logit(float(probe_predict(probe_x(f, None), P)[0][0]))
        front[n] = front_of(f, txt)[0]
    kn = {q: {} for q in QUESTIONS}
    for s in A.SETS:
        for q, v in (("real skating", say), ("board in front", front)):
            if s in QUESTIONS[q]["sets"] and s != "music 12 dB less":
                kn[q][s] = [(round(v["known %s|%d|good" % (s, k)], 3), round(v["known %s|%d|bad" % (s, k)], 3)) for k in range(10)]
    from pairs_sound import RAW
    kn["board in front"]["music 12 dB less"] = [(round(front["raw %s@%s -6.0" % (f, t)], 3), round(front["raw %s@%s 6.0" % (f, t)], 3)) for f, t in RAW]
    R = json.load(open(aesthetics.KEEP)) if aesthetics.KEEP.exists() else {}
    for s in QUESTIONS["mix"]["sets"]:
        if all("%s|%d|bad" % (s, k) in R for k in range(10)):
            kn["mix"][s] = [(R["%s|%d|good" % (s, k)]["PQ"], R["%s|%d|bad" % (s, k)]["PQ"]) for k in range(10)]
    json.dump(dict(known=kn, probe=info), open(KNOWN, "w"), indent=1)
    print(can(kn))


# ---- what it hears

def logit(p):
    p = min(max(p, 1e-6), 1 - 1e-6)
    return float(np.log(p / (1 - p)))


def front_texts(ears=None):
    from pairs_sound import QUESTIONS as S
    if ears is None:
        from models import Clap
        ears = type("E", (), dict(unf=Clap("clap-htsat-unfused"), gen=Clap("larger_clap_general")))
    return {n: (m.scale, [m.text(t) for t in S["the board in front"]]) for n, m in (("unf", ears.unf), ("gen", ears.gen))}


def front_of(f, txt):
    out = []
    for i in range(len(f["unf"])):
        v = []
        for n, (scale, (a, b)) in txt.items():
            e = f[n][i] / np.linalg.norm(f[n][i])
            v.append(scale * (np.mean(e @ a.T) - np.mean(e @ b.T)))
        out.append(float(np.mean(v)))
    return out


def ten_of(x):
    n = 10 * SR
    if len(x) > n:
        i = (len(x) - n) // 2
        return x[i:i + n]
    return A.ten(x)


def hits(x):
    """(sounds that rise 8 dB and more out of the half second before them within 30 ms, how far the middle one of them rises)"""
    import hit_levels as H
    e = H.Sound(x).e
    n = lambda s: max(1, int(s / H.HOP))
    out, last = [], -1
    for i in range(n(0.5), len(e) - n(0.03)):
        bed = np.median(e[i - n(0.5):i - n(0.03)])
        d = e[i:i + n(0.03)].max() - bed
        if d >= 8.0 and e[i] - e[i - 1] > 2.0 and i - last > n(0.12):
            out.append(float(d))
            last = i
    return len(out), round(float(np.median(out)), 1) if out else 0.0


def hear(clips, ears, txt, P, aes):
    from listen import probe_predict, probe_x
    f = ears.embed([alib.condition(A.level(c)) for c in clips])
    pr = [logit(float(p[0])) for p in probe_predict(probe_x(f, None), P)]
    v = {"real skating": tuple(pr), "board in front": tuple(front_of(f, txt))}
    if aes:
        import soxr
        import torch
        m, dev = aes
        w = torch.tensor(np.stack([A.ten(soxr.resample(A.ready(A.level(c)), SR, 16000, quality="VHQ"), 160000) for c in clips]), dtype=torch.float32, device=dev)[:, None, :]
        with torch.inference_mode():
            p = m({"wav": w, "mask": torch.ones_like(w, dtype=torch.bool)})["PQ"]
        v["mix"] = tuple(float(x) * m.target_transform["PQ"]["std"] + m.target_transform["PQ"]["mean"] for x in p)
    return v, tuple(float(t[137]) for t in f["tags"])          # (137: Music)


def lines(r, music, h):
    L = ["music tag: A %.2f, B %.2f (over %.1f: music)     hits that stand out in 10 s: A %d (by %.0f dB), B %d (by %.0f dB)" % (*music, MUSIC, *h[0], *h[1])]
    for q, v in r.items():
        L.append("%-15s %-14s A %.2f, B %.2f     %s" % (q, v["answer"], v["A"], v["B"], v["why"]))
    return "\n".join(L)


def can(kn):
    L = []
    for q, w in QUESTIONS.items():
        L.append("%-15s %s: %s     (%s%s)" % (q, "may be asked" if passes(q, kn.get(q, {})) else "NOT asked", ", ".join("%s %d of %d" % (s, sum(a > b for a, b in v), len(v)) for s, v in kn.get(q, {}).items()) or "not tested", w["means"],
                                            "" if w["music"] else "; only where there is no music in either"))
    return "\n".join(L)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("what", nargs="+")
    a.add_argument("--json")
    a.add_argument("--md")
    a = a.parse_args()
    if a.what == ["learn"]:
        return learn()
    kn = json.load(open(KNOWN))["known"]
    if a.what == ["can"]:
        return print(can(kn))
    if a.what[0] == "pairs":
        todo = {p.name: (next(p.glob("A.*")), next(p.glob("B.*"))) for p in sorted(Path(a.what[1]).iterdir()) if p.is_dir() and list(p.glob("A.*")) and list(p.glob("B.*"))}
        for n, (x, y) in list(todo.items()):
            w = lambda p: p.with_suffix(".wav") if p.with_suffix(".wav").exists() else p
            todo[n] = (w(x), w(y))
    else:
        todo = {Path(a.what[0]).stem + " / " + Path(a.what[1]).stem: tuple(map(Path, a.what[:2]))}
    os.environ.setdefault("LISTEN_DEV", "cpu")
    from listen import Ears
    ears = Ears()
    txt, P = front_texts(ears), {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
    aes = None
    if passes("mix", kn.get("mix", {})):
        import aesthetics
        aes = aesthetics.load()
    out = json.load(open(a.json)) if a.json and Path(a.json).exists() else {}
    for n, (x, y) in todo.items():
        if n in out:
            continue
        c = [ten_of(alib.load(p)) for p in (x, y)]
        v, music = hear(c, ears, txt, P, aes)
        h = [hits(z) for z in c]
        out[n] = dict(judge(v, music, kn), music=music, hits=h)
        print("== %s: A = %s, B = %s" % (n, x, y), lines({q: r for q, r in out[n].items() if q in QUESTIONS}, music, h), sep="\n", flush=True)
        if a.json:
            json.dump(out, open(a.json, "w"), indent=1)          # (after each pair)
    if a.md:
        Path(a.md).write_text("| pair | music tag A, B | hits that stand out A, B | " + " | ".join(QUESTIONS) + " |\n|---|---|---|" + "---|" * len(QUESTIONS) + "\n" + "\n".join(
            "| %s | %.2f, %.2f | %d, %d | %s |" % (n, *r["music"], r["hits"][0][0], r["hits"][1][0], " | ".join(r[q]["answer"] if q in r else "-" for q in QUESTIONS)) for n, r in out.items()) + "\n")


if __name__ == "__main__":
    main()
