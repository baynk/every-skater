#!/usr/bin/env python3
"""What is heard that he did not do on purpose: is it there, from which recordings, and how loud beside the landing of an ollie on the flat (odd_only.sh's runs).

  .venv/bin/python -I tools/audio/odd_report.py DIR [--md OUT] [--lib game/audio/sfx_manifest.json]
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import hit_levels as H

SR = alib.SR
HEARD, OVER = 4.0, 0.5               # dB over what was before it that it must stand; dB it may be over a landing
WANT = {"knock": ("knock", {}), "knock_hard": ("knock", {}), "stumble": ("stumble", {}), "no_pop_edge": ("no_pop", {}), "no_pop_stumble": ("no_pop", {}), "stall": ("lock", {"stall": True}), "drop_in": ("drop_in", {}), "brush": ("brush", {}),
        "stall_long": ("drop_in", {})}


def level(x, t, before=0.35):
    """Peak of the loudest 10 ms around t (20 ms before to 60 ms after), K-weighted dB, and how far it is over the middle of what was before it."""
    e = H.Sound(x).e
    n = lambda s: int(s / H.HOP)
    a = e[max(0, n(t - 0.02)):n(t + 0.06)]                  # (what comes of it later is another sound)
    b = e[max(0, n(t - before)):n(t - 0.06)]
    return dict(peak=round(float(a.max()), 1), over=round(float(a.max() - (np.median(b) if len(b) else a.min())), 1))


def verdict(v, land, played):
    if not played:
        return "NOTHING PLAYED"
    if v["over"] < HEARD:
        return "NOT HEARD"
    return "LOUDER than the landing" if v["peak"] > land["peak"] + OVER else "ok"


def report(d, lib):
    files = {f["file"].split("/")[-1]: f for f in json.load(open(lib))["files"]}
    d = Path(d)
    run = lambda n: (alib.load(d / (n + ".wav")), json.load(open(d / (n + ".json"))))
    x, j = run("ollie_concrete")
    lt = next(e for e in j["events"] if e["e"] == "land")
    land = level(x, lt["frame"] / 60.0)
    L = ["Reference: an ollie's landing on flat concrete (%s), %.1f dB (K-weighted, loudest 10 ms, of the bus)." % ("%.2f m/s down" % lt["impact"], land["peak"]), "", "| what | happened | peak, dB | over what was before | against the landing | recordings (category: file) | is it skating | verdict |", "|---|---|---|---|---|---|---|---|"]
    out = []
    for n in sorted(p.stem for p in d.glob("*.json")):
        if n not in WANT:
            continue
        k, more = WANT[n]
        x, j = run(n)
        for e in [e for e in j["events"] if e["e"] == k and all(bool(e.get(a, False)) == b for a, b in more.items())][:1]:
            t = e["frame"] / 60.0
            v = level(x, t)
            pl = [p for p in j["played"] if t - 0.05 <= float(p["t"]) <= t + 0.25]
            src = "; ".join("%s: %s" % (p["cat"], p["file"]) for p in pl)
            sk = {p["file"]: files.get(p["file"], {}).get("skating") for p in pl}
            vd = verdict(v, land, pl)
            out.append((n, vd))
            L.append("| %s | %s at %.2f s | %.1f | %.1f | %+.1f | %s | %s | %s |" % (n, e["e"], t, v["peak"], v["over"], v["peak"] - land["peak"], src or "-", "all" if sk and all(sk.values()) else "?" if not sk else "NO: " + ", ".join(f for f, s in sk.items() if not s), vd))
    roll = {}
    for n in ("roll_concrete", "roll_smooth", "roll_brick"):
        if (d / (n + ".wav")).exists():
            x, j = run(n)
            e = H.Sound(x).e
            roll[n] = round(float(np.median(e[int(1.2 / H.HOP):int(2.2 / H.HOP)])), 1)
    if roll:
        L += ["", "Wheels at 5 m/s, middle level (dB): " + ", ".join("%s %.1f" % (k[5:], v) for k, v in roll.items()) + "; the landing is %.1f over concrete's." % (land["peak"] - roll["roll_concrete"])]
    return "\n".join(L), out, roll, land


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("dir")
    a.add_argument("--md")
    a.add_argument("--lib", default=str(alib.ROOT / "game/audio/sfx_manifest.json"))
    a = a.parse_args()
    o = report(a.dir, a.lib)[0]
    print(o)
    if a.md:
        Path(a.md).write_text(o + "\n")
