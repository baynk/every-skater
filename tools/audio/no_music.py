#!/usr/bin/env python3
"""Ten-second stretches of films (refs/clips/games) in which nobody has music, so that a sound pair can be decided (rounds/02/handoff/no_music_stretches.md).

  LISTEN_DEV=cpu .venv/bin/python -I tools/audio/no_music.py scan [DIR] [--secs 110]          the tag Music (AST) of every 5 s, every 2.5 s (goes on where it was: ask again until it says done)
  .venv/bin/python -I tools/audio/no_music.py list [DIR] [--md OUT] [--sheets OUTDIR]          the stretches, what is heard in each (hits that stand out, tags) and a sheet of pictures of each

A stretch is free of music when no 5 s window that reaches 2.5 s into it has the tag over 0.10. The tag is not proof: look at the sheet and at the hits.
"""
import argparse, json, subprocess, sys, time
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
KEEP = alib.ROOT / "work/audio/no_music"
WIN, HOP, TEN = 5.0, 2.5, 10.0
NONE, FLOOR = 0.10, -55.0             # the tag; LUFS of a window that is nothing at all
FILES = [".mp4", ".webm", ".ogv", ".mkv"]


def stretches(t, music, length, loud=None):
    """Non-overlapping stretches of ten seconds, each free of music: greedily, from the first window on."""
    ok = (np.asarray(music) <= NONE) & (np.ones(len(t), bool) if loud is None else np.asarray(loud) > FLOOR)
    out, at = [], 0.0
    for x in t:
        if x < at - 1e-6:
            continue
        end = x + TEN
        if end > length - 1e-3:
            break
        inside = (np.asarray(t) >= x - HOP - 1e-6) & (np.asarray(t) <= end - HOP + 1e-6)          # (every window that reaches 2.5 s and more into it: what began there began inside)
        if inside.any() and ok[inside].all():
            out.append((round(float(x), 2), round(float(end), 2)))
            at = end
    return out


def wav(f):
    return alib.load(f)


def scan(d, secs):
    from models import Tagger
    KEEP.mkdir(parents=True, exist_ok=True)
    t0, tag = time.time(), None
    for f in sorted(p for p in Path(d).iterdir() if p.suffix in FILES):
        p = KEEP / (f.stem + ".json")
        if p.exists():
            continue
        if time.time() - t0 > secs:
            print("not done")
            return
        if tag is None:
            tag = Tagger()
        x = wav(f)
        at = [i * HOP for i in range(int((len(x) / SR - WIN) / HOP) + 1)]
        W = [x[int(a * SR):int((a + WIN) * SR)] for a in at]
        m, sk, ld, top = [], [], [], []
        for i in range(0, len(W), 8):
            pr, _ = tag(W[i:i + 8])
            for k, q in enumerate(pr):
                m.append(float(q[tag.ix["Music"]]))
                sk.append(float(q[tag.ix["Skateboard"]]))
                ld.append(float(10 * np.log10(np.mean(W[i + k] ** 2) + 1e-12)))
                o = np.argsort(-q)[:3]
                top.append([tag.labels[j] for j in o])
        json.dump(dict(t=at, music=m, skate=sk, loud=ld, top=top, length=len(x) / SR), open(p, "w"))
        print(f.name, "windows", len(at), flush=True)
    print("done")


def sheet(f, a, out):
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", "%.2f" % a, "-t", "10", "-i", str(f), "-vf", "fps=2,scale=320:-1,tile=5x4", "-frames:v", "1", "-q:v", "5", str(out)], check=True)


def listing(d, md, sheets):
    from listener import hits
    L = ["| stretch | file | seconds | music tag (most of its windows) | hits that stand out | Skateboard tag | tags of its windows |", "|---|---|---|---|---|---|---|"]
    n = 0
    for f in sorted(p for p in Path(d).iterdir() if p.suffix in FILES):
        p = KEEP / (f.stem + ".json")
        if not p.exists():
            continue
        q = json.load(open(p))
        for a, b in stretches(np.array(q["t"]), q["music"], q["length"], q["loud"]):
            n += 1
            k = [i for i, t in enumerate(q["t"]) if t >= a - 1e-6 and t + WIN <= b + 1e-6]
            c = hits(alib.load(f, start=a, dur=TEN))
            name = "N%02d" % n
            if sheets:
                sheet(f, a, Path(sheets) / (name + ".jpg"))
            L.append("| %s | %s | %.1f to %.1f | %.2f | %d (by %.0f dB) | %.2f | %s |" % (name, f.name, a, b, max(q["music"][i] for i in k), c[0], c[1], max(q["skate"][i] for i in k), ", ".join(sorted({t for i in k for t in q["top"][i]})[:6])))
    print("\n".join(L))
    if md:
        Path(md).write_text("\n".join(L) + "\n")


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", choices=["scan", "list"])
    a.add_argument("dir", nargs="?", default=str(alib.ROOT / "refs/clips/games"))
    a.add_argument("--secs", type=float, default=110)
    a.add_argument("--md")
    a.add_argument("--sheets")
    a = a.parse_args()
    if a.what == "scan":
        scan(a.dir, a.secs)
    else:
        listing(a.dir, a.md, a.sheets)
