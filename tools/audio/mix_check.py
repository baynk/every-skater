#!/usr/bin/env python3
"""How our skating sits in what is heard, beside real recordings of skating.

  .venv/bin/python -I tools/audio/mix_check.py run FILM_OR_WAV LOG.json [--stems DIR] [--json OUT.json]
      FILM_OR_WAV   the film of a run (tools/video/render_tape.sh ... -- --log=LOG.json --stems=DIR)
      LOG.json      the events of that run with their picture numbers (60 a second)
  .venv/bin/python -I tools/audio/mix_check.py real [--json OUT.json]
      the same numbers read from the recordings our effects were cut from (game/audio/sfx_manifest.json: source_span)
  .venv/bin/python -I tools/audio/mix_check.py films DIR [NAME ...] [--films work/audio/r2/real_events.json] [--json OUT.json]
      what tools/audio/real_events.py reads from films of real skating, read from runs of ours rendered into DIR by
      tools/audio/render_sound.py (NAME.wav, NAME_skate.wav, NAME.json; all that are there when none is named), side by side

For every event (pop, landing, lock, ...): how far it stands over what went before it (K-weighted, 10 ms windows: the loudest
in -20..+120 ms against the middle of -600..-120 ms), how late it is heard (where the steepest rise is), and for every air how far
the wheels drop away when they leave the ground. With --stems also how loud skating, place and music are by themselves.
Nothing here makes or changes a sound.
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
HOP = 0.005
WIN = 0.010
BANDS = {"low": (80, 300), "mid": (300, 1200), "high": (1200, 4000), "top": (4000, 11000)}
FILM_KEYS = ["pop_over", "land_over_bed", "land_over_roll", "land_over_after", "lock_over", "grind_over_roll", "air_drop", "push_over"]
SHOW = ["pop", "land", "lock", "catch", "flip", "push", "slide", "revert", "bump", "hop", "clip", "stumble", "wall", "respawn", "bail", "set_down"]


def k_weight(x):
    """ITU-R BS.1770 K weighting at 48 kHz."""
    b1, a1 = [1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585]
    b2, a2 = [1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621]
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))


def envelope(x):
    """Level in dB every 5 ms, 10 ms windows, K-weighted."""
    y = k_weight(np.asarray(x, dtype=np.float64)) ** 2
    n, h = int(WIN * SR), int(HOP * SR)
    c = np.concatenate([[0.0], np.cumsum(y)])
    starts = np.arange(0, len(y) - n + 1, h)
    return 10 * np.log10((c[starts + n] - c[starts]) / n + 1e-10)


def band_env(x):
    """Level in dB of each band every 5 ms (10 ms windows)."""
    out = {}
    n, h = int(WIN * SR), int(HOP * SR)
    for b, (lo, hi) in BANDS.items():
        y = signal.sosfilt(signal.butter(4, [lo, hi], "bandpass", fs=SR, output="sos"), x) ** 2
        c = np.concatenate([[0.0], np.cumsum(y)])
        s = np.arange(0, len(y) - n + 1, h)
        out[b] = 10 * np.log10((c[s + n] - c[s]) / n + 1e-11)
    return out


def colour(x):
    """A steady sound by bands, dB against its K-weighted level (as `rollis_*` of films is)."""
    m, be = np.median(envelope(x)), band_env(x)
    return {b: float(np.median(be[b]) - m) for b in BANDS}


def at(e, t):
    return int(round((t - WIN / 2) / HOP))


def part(e, a, b):
    i, j = max(0, at(e, a)), min(len(e), at(e, b) + 1)
    return e[i:j] if j > i else np.array([])


def over_bed(e, t):
    """dB of the loudest moment just after t over the middle of what went before."""
    p, b = part(e, t - 0.02, t + 0.12), part(e, t - 0.60, t - 0.12)
    if len(p) == 0 or len(b) == 0:
        return float("nan")
    return float(p.max() - np.median(b))


def lag(e, t):
    """Seconds from t to where the level rises the most within -60..+140 ms."""
    p = part(e, t - 0.06, t + 0.14)
    if len(p) < 4:
        return float("nan")
    d = p[2:] - p[:-2]
    i = int(np.argmax(d)) + 1
    return float((max(0, at(e, t - 0.06)) + i) * HOP + WIN / 2 - t)


def air_drop(e, t0, t1):
    """dB the sound falls from rolling just before t0 to the quietest tenth of the time in the air."""
    r, a = part(e, t0 - 0.5, t0 - 0.06), part(e, t0 + 0.12, t1 - 0.03)
    if len(r) == 0 or len(a) < 4:
        return float("nan")
    return float(np.median(r) - np.percentile(a, 10))


def summary(v):
    v = np.array([x for x in v if np.isfinite(x)])
    if len(v) == 0:
        return {"n": 0}
    return {"n": int(len(v)), "median": round(float(np.median(v)), 2), "p10": round(float(np.percentile(v, 10)), 2), "p90": round(float(np.percentile(v, 90)), 2)}


def run(a):
    x = alib.load(a.film)
    e = envelope(x)
    log = json.load(open(a.log))
    ev = log["events"]
    out = {"film": a.film, "log": a.log, "seconds": round(len(x) / SR, 1), "lufs": round(float(alib.lufs(x)), 1), "peak_dbfs": round(float(alib.dbfs_peak(x)), 1), "events": {}, "air": {}}
    for kind in SHOW:
        ts = [d["frame"] / 60.0 for d in ev if d["e"] == kind]
        ts = [t for t in ts if 1.0 < t < len(x) / SR - 0.3]
        if ts:
            out["events"][kind] = {"over_db": summary([over_bed(e, t) for t in ts]), "late_s": summary([lag(e, t) for t in ts])}
    drops = []
    pops = [d["frame"] / 60.0 for d in ev if d["e"] == "pop"]
    lands = [d["frame"] / 60.0 for d in ev if d["e"] == "land"]
    for p in pops:
        l = [t for t in lands if p + 0.25 < t < p + 2.5]
        if l:
            drops.append(air_drop(e, p, l[0]))
    out["air"] = {"drop_db": summary(drops)}
    if a.stems:
        out["stems"] = {}
        for n in ("skate", "place", "music"):
            f = Path(a.stems) / (n + ".wav")
            if f.exists():
                y = alib.load(f)
                out["stems"][n] = {"lufs": round(float(alib.lufs(y)), 1), "peak_dbfs": round(float(alib.dbfs_peak(y)), 1)}
        f = Path(a.stems) / "skate.wav"
        if f.exists():
            es = envelope(alib.load(f))
            out["skate_alone"] = {}
            for kind in SHOW:
                ts = [d["frame"] / 60.0 for d in ev if d["e"] == kind]
                ts = [t for t in ts if 1.0 < t < len(es) * HOP - 0.3]
                if ts:
                    out["skate_alone"][kind] = {"over_db": summary([over_bed(es, t) for t in ts]), "late_s": summary([lag(es, t) for t in ts])}
            out["skate_alone"]["air_drop_db"] = summary([air_drop(es, p, next(t for t in lands if p + 0.25 < t < p + 2.5)) for p in pops if any(p + 0.25 < t < p + 2.5 for t in lands)])
    return out


def real(a):
    """Cut effects in the recordings they came from."""
    m = json.load(open(alib.ROOT / "game/audio/sfx_manifest.json"))
    idx = {}
    for d in [alib.ROOT / "assets_src" / "audio", alib.ROOT / "assets_src"]:
        if d.exists():
            for f in d.rglob("*"):
                if f.suffix.lower() in (".wav", ".flac", ".mp3", ".ogg", ".aif", ".aiff", ".m4a", ".webm", ".opus"):
                    idx.setdefault(f.stem, f)
                    idx.setdefault(f.parent.name, f)
    by = {}
    miss = 0
    cache = {}
    for f in m["files"]:
        if f["kind"] != "oneshot" or not f.get("skating"):
            continue
        sid = f["source_id"]
        src = None
        for k, v in idx.items():
            if sid == k or sid in k or sid.replace("fs_", "") == k.split("_")[0] or sid in str(v.parent):
                src = v
                break
        if src is None:
            miss += 1
            continue
        if src not in cache:
            try:
                cache[src] = envelope(alib.load(src))
            except Exception as ex:
                print("cannot read", src, ex, file=sys.stderr)
                cache[src] = None
            if len(cache) > 12:
                cache.pop(next(iter(cache)))
        e = cache.get(src)
        if e is None:
            continue
        t = float(f["source_span"][0]) + 0.01
        if t < 0.75:
            continue
        by.setdefault(f["category"], []).append(over_bed(e, t))
    return {"missing": miss, "over_db": {k: summary(v) for k, v in sorted(by.items())}}


def film_rows(e, be, ev, rolling=None):
    """Events of one run of ours, measured as tools/audio/real_events.py measures films. ev: [{e, frame, ..}]."""
    rows = []
    T = len(e) * HOP
    t_of = lambda d: d["frame"] / 60.0
    peak = lambda env, t: float(part(env, t - 0.02, t + 0.12).max())
    med = lambda env, a, b: float(np.median(part(env, a, b)))
    # what else is heard just before would not be rolling: only pops with a quiet half second before them
    loud = [t_of(d) for d in ev if d["e"] in ("pop", "land", "lock", "grind_end", "bump", "hop", "clip", "stumble", "step", "bail", "catch", "respawn", "wall")]
    calm = lambda a, b: not any(a < x < b for x in loud)
    for i, d in enumerate(ev):
        t = t_of(d)
        if t < 1.0 or t > T - 1.2:
            continue
        if d["e"] == "pop":
            row = {"kind": "pop", "t": t, "surf": d.get("surf", ""), "pop_over": peak(e, t) - med(e, t - 0.6, t - 0.12)}
            if calm(t - 0.62, t - 0.06):
                row["roll_db"] = med(e, t - 0.6, t - 0.06)
                for b in be:
                    row["pop_" + b] = peak(be[b], t) - med(be[b], t - 0.6, t - 0.12)
                    row["rollis_" + b] = med(be[b], t - 0.6, t - 0.06) - row["roll_db"]
                    row["popis_" + b] = peak(be[b], t) - peak(e, t)
                nxt = next((x for x in ev[i + 1:] if x["e"] in ("land", "lock", "wall", "bail") and t_of(x) > t), None)
                if nxt is not None and nxt["e"] == "land" and 0.2 < t_of(nxt) - t < 2.5 and t_of(nxt) < T - 1.0:
                    l = t_of(nxt)
                    row["impact"] = nxt.get("impact")
                    row["land_over_roll"] = peak(e, l) - row["roll_db"]
                    if len(part(e, t + 0.12, l - 0.06)) > 4:
                        row["air_drop"] = row["roll_db"] - float(np.percentile(part(e, t + 0.12, l - 0.06), 20))
                        for b in be:
                            r = med(be[b], t - 0.6, t - 0.06)
                            row["land_" + b] = peak(be[b], l) - r
                            row["air_" + b] = r - float(np.percentile(part(be[b], t + 0.12, l - 0.06), 20))
                if nxt is not None and nxt["e"] == "lock" and not nxt.get("stall"):
                    off = next((x for x in ev if x["e"] == "grind_end" and t_of(x) > t_of(nxt)), None)
                    a, z = t_of(nxt), t_of(off) if off is not None else 0.0
                    if z - a > 0.2:
                        row["grind_kind"] = "%s/%s" % (nxt.get("surf", ""), nxt.get("kind", ""))
                        row["lock_over"] = peak(e, a) - row["roll_db"]
                        row["grind_over_roll"] = med(e, a + 0.08, z - 0.04) - row["roll_db"]
                        for b in be:
                            row["grind_" + b] = med(be[b], a + 0.08, z - 0.04) - med(be[b], t - 0.6, t - 0.06)
                            row["grindis_" + b] = med(be[b], a + 0.08, z - 0.04) - med(e, a + 0.08, z - 0.04)
            rows.append(row)
        elif d["e"] == "land":
            row = {"kind": "land", "t": t, "surf": d.get("surf", ""), "impact": d.get("impact"), "land_over_bed": peak(e, t) - med(e, t - 0.6, t - 0.12)}
            for b in be:
                row["landis_" + b] = peak(be[b], t) - peak(e, t)
            if calm(t + 0.02, t + 0.9) and len(part(e, t + 0.35, t + 0.9)):
                row["land_over_after"] = peak(e, t) - med(e, t + 0.35, t + 0.9)
            rows.append(row)
        elif d["e"] == "push":
            p = t + 0.20
            if calm(t - 0.4, p + 0.14):
                rows.append({"kind": "push", "t": t, "push_over": peak(e, p) - med(e, p - 0.6, p - 0.12)})
    return rows


def films(a):
    """Runs of ours (render_sound.py) against films of real skating, side by side."""
    d = Path(a.dir)
    of = lambda name: next((f for f in (d / (name + ".wav"), d / (name + ".flac")) if f.exists()), d / (name + ".wav"))
    names = a.names or sorted(p.stem for p in d.glob("*.json") if of(p.stem).exists())
    got = {"heard": [], "skate": []}
    loud = {"heard": [], "skate": [], "place": [], "music": []}
    for n in names:
        ev = json.load(open(d / (n + ".json")))["events"]
        for what, f in (("heard", of(n)), ("skate", of(n + "_skate")), ("place", of(n + "_place")), ("music", of(n + "_music"))):
            if not f.exists():
                continue
            x = alib.load(f)
            loud[what].append((float(alib.lufs(x)), float(alib.dbfs_peak(x))))
            if what in got:
                got[what] += film_rows(envelope(x), band_env(x), ev)
    out = {"runs": names, "loud": {k: {"lufs": round(float(np.median([x[0] for x in v])), 1), "peak_dbfs": round(float(max(x[1] for x in v)), 1)} for k, v in loud.items() if v}}
    for what, rows in got.items():
        keys = FILM_KEYS + ["%s_%s" % (k, b) for k in ("pop", "land", "grind", "air", "rollis", "popis", "landis", "grindis") for b in BANDS]
        out[what] = {k: summary([r[k] for r in rows if k in r]) for k in keys}
    out["rows"] = got
    real_ = json.load(open(a.films))["summary"]["clean"] if a.films and Path(a.films).exists() else {}
    print("loudness:", "  ".join("%s %.1f LUFS (peak %.1f)" % (k, v["lufs"], v["peak_dbfs"]) for k, v in out["loud"].items()))
    print("%-18s %-26s %-26s %-26s" % ("dB", "real films  (p10..p90, n)", "ours as heard", "ours, skating alone"))
    show = lambda s: "%6.1f  (%5.1f..%5.1f, %d)" % (s["median"], s["p10"], s["p90"], s["n"]) if s.get("n") else "   -"
    for k in out["heard"]:
        print("%-18s %-26s %-26s %-26s" % (k, show(real_.get(k, {})), show(out["heard"][k]), show(out["skate"].get(k, {}))))
    if a.json:
        Path(a.json).write_text(json.dumps(out, indent=1) + "\n")
    return out


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="what", required=True)
    r = sub.add_parser("run")
    r.add_argument("film")
    r.add_argument("log")
    r.add_argument("--stems")
    r.add_argument("--json")
    q = sub.add_parser("real")
    q.add_argument("--json")
    f = sub.add_parser("films")
    f.add_argument("dir")
    f.add_argument("names", nargs="*")
    f.add_argument("--films", default=str(alib.ROOT / "work/audio/r2/real_events.json"))
    f.add_argument("--json")
    a = ap.parse_args()
    if a.what == "films":
        films(a)
        return
    out = run(a) if a.what == "run" else real(a)
    s = json.dumps(out, indent=1)
    if a.json:
        Path(a.json).write_text(s + "\n")
    print(s)


if __name__ == "__main__":
    main()
