#!/usr/bin/env python3
"""What the listening models say they hear on each side of a sound pair, for a judge who cannot hear: DIR/heard_A.txt and heard_B.txt. Not an ear: three open models that give tags and
choose among fixed phrases (listen.py: CAPTIONS, the fixed list that was written before any sound was looked at). They are not told which side is whose, and the two sides get the same
three questions in the same words.

   LISTEN_DEV=cpu .venv/bin/python -I tools/audio/heard.py PAIRS_DIR [NAME ...]        PAIRS_DIR/NAME/A.wav and B.wav (through the gate, not while anything is measured)
What the models answer is not a judgement and is often wrong about small sounds (a pop is a thing dropped to them); it tells which kinds of sound are there.
"""
import json, os, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
MODELS = alib.ROOT / "work/models"
# question 3: how much of it is ... (the surest of these tags of AudioSet)
GROUPS = {
    "board": ["Skateboard", "Scrape", "Roll", "Clatter"],
    "thumps and knocks": ["Thump, thud", "Slam", "Rattle", "Clatter"],
    "music": ["Music", "Drum", "Bass drum"],
    "voices": ["Speech", "Shout", "Crowd", "Cheering"],
    "wind, water, traffic": ["Wind", "Water", "Stream", "Vehicle", "Traffic noise, roadway noise"],
    "footsteps": ["Walk, footsteps"],
    "birds": ["Bird"],
    "room": ["Reverberation", "Echo", "Inside, large room or hall"],
    "effects": ["Sound effect", "Whoosh, swoosh, swish", "Beep, bleep"],
}


def labels():
    d = json.load(open(MODELS / "ast-audioset/config.json"))["id2label"]
    return [d[str(i)] for i in range(len(d))]


def text(letter, tags, two, groups):
    """tags: [(label, 0..1)] the surest of the whole, two: [(from, to, [(phrase, 0..1)])] of each two seconds, groups: {name: 0..1}."""
    L = ["What a listening machine says of side %s." % letter, "",
         "It is not an ear: three models that give tags and choose among fixed phrases. Nobody told it what the clip is, whose it is or which side it is. The numbers are how sure it is, 0 to 1.",
         "It is often wrong about small sounds and says nothing of how good a sound is. Use it to find out which kinds of sound are there, not to judge.", "",
         "1. What sounds are in it? (tags of the whole, the surest eight)"]
    L += ["   %-34s %.2f" % q for q in tags[:8]]
    L += ["", "2. What is heard in each two seconds? (the nearest two of some fifty fixed phrases)"]
    L += ["   %.1f to %.1f s:  %s" % (a, b, ";  ".join("%s (%.2f)" % q for q in w)) for a, b, w in two]
    L += ["", "3. How much of it is ...? (the surest tag of each group, whole clip)"]
    L += ["   %-22s %.2f" % q for q in groups.items()]
    return "\n".join(L) + "\n"


def hear(pairs, names):
    import listen
    ears = listen.Ears()
    for n in names:
        d = Path(pairs) / n
        for s in "AB":
            x = alib.load(d / (s + ".wav"))
            secs = len(x) / SR
            parts = [x[int(a * SR):int(min(a + 2.0, secs) * SR)] for a in np.arange(0, secs - 0.3, 2.0)]
            parts = [p for p in parts if len(p) >= 0.4 * SR]
            f = ears.embed([alib.condition(x)] + [alib.condition(p) for p in parts])
            t = f["tags"]
            lab = ears.tag.labels
            top = [(lab[i], float(t[0, i])) for i in np.argsort(-t[0])[:8]]
            cap = ears.captions({k: f[k][1:] for k in ("unf", "gen")}, k=2)
            two = [(2.0 * i, min(2.0 * (i + 1), secs), [(a, float(b)) for a, b in c]) for i, c in enumerate(cap)]
            groups = {g: float(max(t[0, ears.tag.ix[w]] for w in ws)) for g, ws in GROUPS.items()}
            (d / ("heard_%s.txt" % s)).write_text(text(s, top, two, groups))
        print(n, "heard", flush=True)


if __name__ == "__main__":
    os.environ.setdefault("LISTEN_DEV", "cpu")
    d = Path(sys.argv[1])
    hear(d, sys.argv[2:] or sorted(p.name for p in d.iterdir() if (p / "A.wav").exists()))
