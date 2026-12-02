#!/usr/bin/env python3
"""Build the blind test set for the listening model.

Usage: .venv/bin/python -I tools/audio/testset.py                  (only where there is no truth yet)
       .venv/bin/python -I tools/audio/testset.py again [NOTE]    the wavs of the truth that is there once more (NOTE: only those whose note begins so)
Writes work/audio/testset/blind/<hex>.wav (48 kHz mono, peak -3 dBFS, 14 kHz low-pass, one AAC
round trip so that codec traces and level cannot give the answer away) and, in a separate file the
scorer is never given, work/audio/testset/truth.json.

Truth never comes from a listening model:
  real   raw-* study clips: 5 s windows where a rider is on screen (labelled by the agent from contact sheets, without the sound);
         FSD50K clips whose human-checked label is Skateboard; Freesound one-shots named by their recordist
  other  FSD50K clips with human-checked non-skateboard labels (hammers, doors, bikes, trains, trolleys ...)
         and the talking-only windows of the same raw-* tapes
  synth  imitations made with numpy (tools/audio/synth_imitations.py)
  game   5 s windows of skateboarding games in stretches without music (AST Music score below 0.22, then checked on contact sheets for play)
"""
import csv, hashlib, json, random, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from sources import all_sources

ROOT = alib.ROOT
OUT = ROOT / "work/audio/testset"
REAL = ROOT / "refs/clips/real"
GAMES = ROOT / "refs/clips/games"

RAW = {
    "raw-element-spain-2008.mp4": [0, 5, 10, 15, 20, 75, 90, 100, 125, 130, 135, 140, 145, 150, 155, 160, 165, 175, 180, 185, 190, 195],
    "raw-mayhem-2021.mp4": [5, 15, 30, 40, 45, 50, 55, 60, 65, 70, 90, 95, 100, 115, 120, 125, 130, 140, 150, 155, 175, 180, 185, 195],
    "raw-hi8-late90s-a.mp4": [0, 5, 10, 40, 90, 95, 100, 105, 110, 115, 120, 125, 140, 145, 155, 160, 165, 170, 175, 180, 185, 200, 205, 210],
    "raw-hi8-late90s-b.mp4": [0, 5, 10, 15, 20, 30, 35, 40, 45, 50, 65, 70, 75, 85, 105, 140, 150],
}
RAW_OTHER = {  # people standing and talking, no board moving in frame
    "raw-element-spain-2008.mp4": [35, 40, 45, 50, 55, 60, 115],
    "raw-hi8-late90s-b.mp4": [155, 160, 165, 170, 175, 180, 185, 190, 195, 200, 205, 210, 215, 220, 225, 230],
}
GAME = {
    "skate3-x360-360p.mp4": [0, 5, 10, 15, 20, 25, 30, 130, 135, 140, 145, 155, 160, 165],
    "skater-xl-clip.mp4": [0, 3.3],
    "skater-xl-trailer.mp4": [4.5],
    "thps34-pc-a.mp4": [40, 45],
    "thps2-ps1.mp4": [83.5],
    "thrasher-ps1.mp4": [0, 5],
}
SHOTS = ["105050", "105052", "105054", "105055", "105060", "105062", "105064", "105067", "105068", "105071", "105073", "105074", "105075",
         "105076", "105077", "105078", "105079", "105082", "515225", "515227", "515229", "515230", "515231", "515226", "515233",
         "568404", "568405", "568406", "568428", "568429", "568430", "196703", "196705", "262078", "262081", "238973", "630645",
         "348326", "655371", "262085", "478164", "478166", "746602", "81178", "168732", "156106", "153285"]


def prep(x):
    return alib.condition(x)


def loud_window(x, dur=5.0):
    n = int(dur * 48000)
    if len(x) <= n:
        return x
    c = np.cumsum(np.concatenate([[0], x ** 2]))
    e = c[n:] - c[:-n]
    i = int(np.argmax(e))
    return x[i:i + n]


def event(x, pre=0.05, dur=0.9):
    """The strongest transient with a little around it: how a single cut one-shot looks to the model."""
    h = alib.highpass(x, 120)
    e = np.convolve(h ** 2, np.ones(480) / 480, "same")
    i = int(np.argmax(e))
    a = max(0, i - int(pre * 48000) - 240)
    return x[a:a + int(dur * 48000)]


def items(want=None):
    """(sound, truth, kind, group, note) of everything, in the order of the sources; `want`: only what has a note that begins so (the others are not loaded)."""
    out = []
    ok = lambda note: want is None or note.startswith(want)
    def add(make, truth, kind, group, note):
        if ok(note):
            out.append((make(), truth, kind, group, note))
    for f, ts in RAW.items():
        for t in ts:
            add(lambda: alib.load(REAL / f, start=t or None, dur=5), "real", "long", f, f"{f}@{t}")
    for f, ts in RAW_OTHER.items():
        for t in ts:
            add(lambda: alib.load(REAL / f, start=t, dur=5), "other", "long", f, f"{f}@{t} talking")
    for f, ts in GAME.items():
        for t in ts:
            add(lambda: alib.load(GAMES / f, start=t or None, dur=5), "game", "long", f, f"{f}@{t}")
            add(lambda: event(alib.load(GAMES / f, start=t or None, dur=5)), "game", "short", f, f"{f}@{t} event")
    if want is not None and want.startswith(("raw-", "skate3", "skater", "thps", "thrasher")):
        return out                                  # (nothing else begins like that)
    S = all_sources()
    lab = {}
    for s in ("dev", "eval"):
        for r in csv.DictReader(open(ROOT / f"assets_src/audio/_index_fsd50k/gt_{s}.csv")):
            lab[r["fname"]] = r["labels"].split(",")
    sk = sorted(k[3:] for k in S if k.startswith("fs_") and "Skateboard" in lab.get(k[3:], []))
    for k in sk:
        v = S["fs_" + k]
        x = alib.load(v["path"], dur=40)
        g = "fs:" + v["author"]
        if len(x) > 48000 * 1.6:
            add(lambda: loud_window(x), "real", "long", g, f"fs_{k} {v['title']}")
        add(lambda: event(x), "real", "short", g, f"fs_{k} event {v['title']}")
    for k in SHOTS:
        if k in sk or "fs_" + k not in S:
            continue
        v = S["fs_" + k]
        x = alib.load(v["path"], dur=30)
        add(lambda: event(x), "real", "short", "fs:" + v["author"], f"fs_{k} event {v['title']}")
        if len(x) > 48000 * 1.6:
            add(lambda: loud_window(x), "real", "long", "fs:" + v["author"], f"fs_{k} {v['title']}")
    for r in json.load(open(ROOT / "work/audio/testneg.json")):
        x = alib.load(ROOT / r["file"], dur=30)
        g = "fs:" + str(r["user"])
        if len(x) > 48000 * 1.6:
            add(lambda: loud_window(x), "other", "long", g, f"neg {r['id']} {r['title']} {r['labels'][:3]}")
        add(lambda: event(x), "other", "short", g, f"neg {r['id']} event {r['title']} {r['labels'][:3]}")
    for p in sorted((ROOT / "work/audio/synth_test").glob("*.wav")):
        x = alib.load(p)
        fam = p.stem.split("_", 2)[2]
        n = int(p.stem.split("_")[1])
        if len(x) > 48000 * 1.6:
            add(lambda: x[: 5 * 48000], "synth", "long", f"synth{n % 12}", p.stem)
        add(lambda: event(x), "synth", "short", f"synth{n % 12}", p.stem + " event")
    return out


def again(want=None):
    """The wavs of the truth that is there, under their own names; the truth is not touched. (how many were made, notes of the truth whose sound cannot be found any more)"""
    truth = json.load(open(OUT / "truth.json"))
    names = {}
    for h, v in truth.items():
        names.setdefault(v["note"], []).append(h)
    (OUT / "blind").mkdir(parents=True, exist_ok=True)
    need = {n: hs for n, hs in names.items() if (want is None or n.startswith(want)) and not all((OUT / "blind" / f"{h}.wav").exists() for h in hs)}
    made = 0
    for x, _, _, _, note in (items(want) if need else []):
        for h in need.pop(note, []):
            sf.write(OUT / "blind" / f"{h}.wav", prep(x), 48000, subtype="PCM_16")
            made += 1
    return made, sorted(need)


def main():
    if (OUT / "truth.json").exists():
        raise SystemExit("there is a truth already, and the saved features (feats.npz, the probes) belong to it: `testset.py again` makes its wavs; a new one goes somewhere else")
    all_ = items()
    rng = random.Random(77)
    rng.shuffle(all_)
    (OUT / "blind").mkdir(parents=True, exist_ok=True)
    truth = {}
    for i, (x, t, kind, g, note) in enumerate(all_):
        if len(x) < 4000 or alib.rms_db(x) < -70:
            continue
        h = hashlib.sha256(f"{i}-{note}-blind".encode()).hexdigest()[:12]
        sf.write(OUT / "blind" / f"{h}.wav", prep(x), 48000, subtype="PCM_16")
        truth[h] = dict(truth=t, kind=kind, group=g, note=note)
        if i % 100 == 0:
            print(i, len(all_), flush=True)
    json.dump(truth, open(OUT / "truth.json", "w"), indent=1, ensure_ascii=False)
    import collections
    print(collections.Counter((v["truth"], v["kind"]) for v in truth.values()))


if __name__ == "__main__":
    if sys.argv[1:2] == ["again"]:
        m, gone = again(sys.argv[2] if len(sys.argv) > 2 else None)
        print("made", m, "not found any more:", len(gone), gone[:5])
    else:
        main()
