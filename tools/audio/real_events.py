#!/usr/bin/env python3
"""How far pops, landings, locks and grinds stand over the wheels in films of real skating (their own sound, no music).

  .venv/bin/python -I tools/audio/real_events.py [--json OUT.json] [--list]

The moments come from research/track/*.json: pop, touchdown, lock_in, off, push, slide, read off the picture by the tracking agents (not from
the sound), so the sound cannot decide where an event is. Only the numbers leave the films; some of them may only be studied
(refs/clips/README.md). Films with music, crowd or a commentator under the skating are left out; CLEAN are those whose sound is the camera's
own microphone, SQUASHED those whose sound has been squeezed (level held, or cut off at 5 kHz): those are reported by themselves.

For each event: the loudest 10 ms (K-weighted) within 120 ms after the moment, looked for from 0.15 s before to 0.15 s after the time read
from the picture (24-30 pictures a second), over the middle of the level 0.6 to 0.12 s before it, or (pop) the level just before. For
a grind: the middle of the level while it lasts against the rolling before the pop. For an air: the quietest fifth of it against the rolling.
The same by bands (low 80-300, mid 300-1200, high 1.2-4 kHz, top 4-11 kHz): what the hit adds over the rolling in each.
"""
import argparse, glob, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from mix_check import BANDS, FILM_KEYS as KEYS, HOP, WIN, band_env, envelope, part, summary

ROOT = alib.ROOT
CLEAN = ("raw-element-spain-2008.mp4", "raw-mayhem-2021.mp4", "raw-hi8-late90s-a.mp4", "raw-hi8-late90s-b.mp4", "commons-kenya.webm", "commons-kickflip.ogv", "commons-ollie-1.ogv",
         "commons-ollie-2.ogv", "maner76-school-MOV-0033.mp4", "maner76-school-MOV-0034.mp4", "maner76-school-MOV-0036-1-.mp4",
         "maner76-school-MOV-0037-1-.mp4", "maner76-school-MOV-0038.mp4", "commons-ilosaarirock-best-trick.webm")
SQUASHED = ("game-of-skate.mpg", "da-phat.mpeg")


def near(e, t, half=0.15):
    """Time of the steepest rise (2 x 10 ms) within +-half s of t: pictures are 33 to 42 ms apart."""
    i0, i1 = max(2, int((t - half) / HOP)), min(len(e) - 3, int((t + half) / HOP))
    if i1 <= i0:
        return t
    d = e[i0 + 2:i1 + 2] - e[i0 - 2:i1 - 2]
    return (i0 + int(np.argmax(d))) * HOP + WIN / 2


def peak_over(e, t, lo=-0.60, hi=-0.12):
    p, b = part(e, t - 0.02, t + 0.12), part(e, t + lo, t + hi)
    return float(p.max() - np.median(b)) if len(p) and len(b) else float("nan")


def measure():
    rows = []
    cache = {}
    for f in sorted(glob.glob(str(ROOT / "research/track/*.json"))):
        try:
            d = json.load(open(f))
        except Exception:
            continue
        if not isinstance(d, dict) or "events" not in d or "source" not in d or d["source"].get("start") is None:
            continue
        src = d["source"]["file"]
        name = Path(src).name
        if name not in CLEAN + SQUASHED:
            continue
        path = ROOT / src
        if not path.exists():
            continue
        if path not in cache:
            x = alib.load(path) if alib.has_audio(path) else None
            cache[path] = None if x is None else (envelope(x), band_env(x), float(alib.lufs(x)))
        if cache[path] is None:
            continue
        e, be, lufs = cache[path]
        s = float(d["source"]["start"])
        ev = {k: s + float(v["t"] if isinstance(v, dict) else v) for k, v in d["events"].items()}
        row = {"seg": d["name"], "film": name, "clean": name in CLEAN, "film_lufs": round(lufs, 1)}
        pop = ev.get("pop")
        roll = None
        if pop is not None:
            t = near(e, pop)
            row["pop_over"] = peak_over(e, t)
            row["pop_off"] = round(t - pop, 3)
            roll = part(e, pop - 0.6, pop - 0.06)
            row["roll_db"] = float(np.median(roll)) if len(roll) else float("nan")
            for b in BANDS:
                row["pop_" + b] = peak_over(be[b], t)
                if len(roll):
                    row["rollis_" + b] = float(np.median(part(be[b], pop - 0.6, pop - 0.06)) - np.median(roll))
                row["popis_" + b] = float(part(be[b], t - 0.02, t + 0.12).max() - part(e, t - 0.02, t + 0.12).max())
        land = ev.get("touchdown")
        if land is not None:
            t = near(e, land)
            row["land_over_bed"] = peak_over(e, t)
            row["land_off"] = round(t - land, 3)
            for b in BANDS:
                row["landis_" + b] = float(part(be[b], t - 0.02, t + 0.12).max() - part(e, t - 0.02, t + 0.12).max())
            if pop is not None and land - pop > 0.2:
                air = part(e, pop + 0.12, land - 0.06)
                if len(air) > 4 and len(roll):
                    row["air_drop"] = float(np.median(roll) - np.percentile(air, 20))
                    row["land_over_roll"] = float(part(e, t - 0.02, t + 0.12).max() - np.median(roll))
                    for b in BANDS:
                        r = part(be[b], pop - 0.6, pop - 0.06)
                        row["land_" + b] = float(part(be[b], t - 0.02, t + 0.12).max() - np.median(r))
                        row["air_" + b] = float(np.median(r) - np.percentile(part(be[b], pop + 0.12, land - 0.06), 20))
            after = part(e, land + 0.35, land + 0.9)
            if len(after):
                row["land_over_after"] = float(part(e, t - 0.02, t + 0.12).max() - np.median(after))
        if "lock_in" in ev and "off" in ev and ev["off"] - ev["lock_in"] > 0.2:
            t = near(e, ev["lock_in"])
            at = pop if pop is not None else ev["lock_in"]
            g = part(e, ev["lock_in"] + 0.08, ev["off"] - 0.04)
            r = part(e, at - 0.7, at - 0.06)
            row["lock_over"] = float(part(e, t - 0.02, t + 0.12).max() - np.median(r)) if len(r) else float("nan")
            row["grind_over_roll"] = float(np.median(g) - np.median(r)) if len(g) and len(r) else float("nan")
            for b in BANDS:
                row["grindis_" + b] = float(np.median(part(be[b], ev["lock_in"] + 0.08, ev["off"] - 0.04)) - np.median(g)) if len(g) else float("nan")
                row["grind_" + b] = float(np.median(part(be[b], ev["lock_in"] + 0.08, ev["off"] - 0.04)) - np.median(part(be[b], at - 0.7, at - 0.06)))
        if "push_plant" in ev:
            t = near(e, ev["push_plant"])
            row["push_over"] = peak_over(e, t)
        rows.append(row)
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    rows = [r for r in measure() if np.isfinite(r.get("roll_db", 0.0)) and r.get("roll_db", 0.0) > -95]
    if a.list:
        for r in rows:
            print({k: (round(v, 1) if isinstance(v, float) else v) for k, v in r.items()})
    out = {}
    for what in (True, False):
        sel = [r for r in rows if r["clean"] == what]
        keys = KEYS + sorted({k for r in sel for k in r if k.rsplit("_", 1)[-1] in BANDS})
        out["clean" if what else "squashed"] = {k: summary([r[k] for r in sel if k in r]) for k in keys}
    print(json.dumps(out, indent=1))
    if a.json:
        Path(a.json).parent.mkdir(parents=True, exist_ok=True)
        json.dump({"rows": rows, "summary": out}, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
