#!/usr/bin/env python3
"""How hard each kind of hit stands over the rolling: films of real skating beside runs of ours.

  .venv/bin/python -I tools/audio/hit_levels.py films [--json OUT.json] [--list]
      the films, at the moments of tools/audio/film_hits.txt (read off the pictures)
  .venv/bin/python -I tools/audio/hit_levels.py ours DIR [DIR ...] [--names A B] [--bare] [--json OUT.json] [--list]
      runs of ours rendered by tools/audio/render_sound.py (NAME.flac or .wav: what is heard; NAME.json: the events; exact films, not --live)
      --bare: the stems of skating and place with the volumes of the settings, no music, no limiter;   --stem skate: the bus of skating alone
  .venv/bin/python -I tools/audio/hit_levels.py table FILMS.json OURS.json [BEFORE.json] [--md OUT.md]
  .venv/bin/python -I tools/audio/hit_levels.py limiter DIR [--json OUT.json]      how many dB the last limiter takes off at every hit (sound_only.sh --master)

The level is K-weighted, 10 ms windows every 5 ms. The moment is where the level rises most steeply within 0.10 s of the time given (a picture is 0.03 to
0.1 s; a film's own delay is taken off first). Then, over the middle of the rolling before it (`roll`; the wheels before he jumped, not the air):
  peak   the loudest 10 ms within 20 ms before to 120 ms after          body   the middle power of the 100 ms that begin there
  peak_after / body_after: the same over the wheels 0.30 to 0.80 s after a landing;   peak_air: over the 0.25 to 0.06 s just before it
  level  (what lasts: a grind, a slide) the middle of the level while it lasts over the rolling before it
  vs_pop  the hit's loudest 10 ms against the pop of the same trick;   vs_lock: the grind's level against its lock: these two do not depend on the ground,
          on the speed or on the camera's own gain
and the same by bands (low 80-300, mid 300-1200, high 1.2-4 kHz, top 4-11 kHz). A catch is measured over the air just before it and against the pop of
the same trick. Films: only those whose sound is the camera's own; `far` (more than 10 m), `noisy` and the squashed film are shown, not judged.
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from mix_check import BANDS, HOP, WIN, band_env, envelope, part

ROOT = alib.ROOT
R, T, O = "refs/clips/real/", "refs/clips/tricks/", "refs/clips/open/"
FILMS = {"spain": R + "raw-element-spain-2008.mp4", "mayhem": R + "raw-mayhem-2021.mp4", "hi8a": R + "raw-hi8-late90s-a.mp4", "hi8b": R + "raw-hi8-late90s-b.mp4",
         "kickflip": T + "commons-kickflip.ogv", "ollie1": T + "commons-ollie-1.ogv", "ollie2": T + "commons-ollie-2.ogv", "kenya": R + "commons-kenya.webm",
         "man33": O + "maner76-school/maner76-school-MOV-0033.mp4", "man34": O + "maner76-school/maner76-school-MOV-0034.mp4",
         "man36": O + "maner76-school/maner76-school-MOV-0036-1-.mp4", "man37": O + "maner76-school/maner76-school-MOV-0037-1-.mp4",
         "man38": O + "maner76-school/maner76-school-MOV-0038.mp4", "ilo": R + "commons-ilosaarirock-best-trick.webm", "gos": O + "game-of-skate/game-of-skate.mpg"}
SQUASHED = ("gos", "hi8a", "hi8b")                # their level is held (a camcorder's own gain, a compressor)
OFFSET = {"spain": 0.09, "mayhem": 0.11, "hi8a": 0.10, "hi8b": 0.10, "kenya": 0.15}       # s that the sound of a film comes after its picture (middle of the hits found)
KINDS = ("pop", "land", "lock", "grind", "catch", "bail", "slide")
LANDS = ("flat", "half", "big", "bank", "vert", "up", "off", "offbig", "small")
ONTO = ("steel", "pipe", "stone", "brick", "wood", "coping")
KEYS = {"pop": ["peak", "body"], "land": ["peak", "body", "peak_after", "body_after", "vs_pop"], "lock": ["peak", "body", "vs_pop"], "grind": ["level", "vs_lock"],
        "slide": ["level"], "catch": ["peak_air", "vs_pop"], "bail": ["peak", "body"]}
ROLLS = 2.0                                     # m/s: slower than that is no rolling to measure over
AIRS = (0.2, 1.3)                               # s from a pop to the landing or the lock of the same trick
SETTINGS = {"skate": -1.8, "place": -1.8}       # dB (render_sound.py)
NEED = 5                                        # examples in films before a kind is judged
NEAR = 2.0                                      # dB


def power(db):
    return float(10 * np.log10(np.mean(10 ** (np.asarray(db) / 10)))) if len(db) else float("nan")


def mid(v):
    return float(np.median(v)) if len(v) else float("nan")


class Sound:
    def __init__(self, x):
        self.e = envelope(x)
        self.be = band_env(x)
        self.T = len(self.e) * HOP

    def near(self, t, half=0.10):
        i0, i1 = max(2, int((t - half) / HOP)), min(len(self.e) - 3, int((t + half) / HOP))
        if i1 <= i0:
            return t
        d = self.e[i0 + 2:i1 + 2] - self.e[i0 - 2:i1 - 2]
        return (i0 + int(np.argmax(d))) * HOP + WIN / 2

    def hit(self, t, roll=None, after=False, half=0.10, long=0.12):
        t = self.near(t, half)
        a, b = roll if roll else (t - 0.60, t - 0.12)
        out = {"t": round(t, 3)}
        for name, e in [("", self.e)] + [("_" + k, v) for k, v in self.be.items()]:
            p = part(e, t - 0.02, t + long)
            if not len(p):
                return {}
            bed, loud, body = mid(part(e, a, b)), float(p.max()), power(part(e, t - 0.005, t + 0.09))
            out["peak" + name], out["body" + name] = loud - bed, body - bed
            air = part(e, t - 0.25, t - 0.06)
            out["peak_air" + name] = loud - mid(air)
            if after:
                q = mid(part(e, t + 0.30, t + 0.80))
                out["peak_after" + name], out["body_after" + name] = loud - q, body - q
            if not name:
                out["loud"], out["bed"] = loud, bed
            else:
                out["is" + name], out["bedis" + name] = loud - out["loud"], bed - out["bed"]
        return out

    def lasting(self, a, z, roll):
        out = {"t": a}
        for name, e in [("", self.e)] + [("_" + k, v) for k, v in self.be.items()]:
            is_ = mid(part(e, a + 0.08, z - 0.04))
            out["level" + name] = is_ - mid(part(e, *roll))
            if not name:
                out["is_at"] = is_
        return out


# ---- films

def labels(path=None):
    out = []
    for line in Path(path or Path(__file__).with_name("film_hits.txt")).read_text().splitlines():
        w = line.split()
        if not w or w[0].startswith("#"):
            continue
        q = {"film": w[0], "kind": w[1], "t": float(w[2])}
        for x in w[3:]:
            if "=" in x:
                k, v = x.split("=")
                q[k] = tuple(float(y) for y in v.split("-")) if k == "roll" else v
            elif x[0].isdigit():
                q["end"] = float(x)
            else:
                q[x] = True
        out.append(q)
    return out


def film_class(L, i):
    """cls of a landing, but off a ledge at the end of a grind, or off a pad with no pop, it is `off` (less than a metre) or `offbig`."""
    q = L[i]
    if q["cls"] not in ("half", "big"):
        return q["cls"]
    before = [x for x in L[:i] if x["film"] == q["film"] and x["kind"] in ("pop", "lock") and 0 < q["t"] - x["t"] < 2.5]
    last = max(before, key=lambda x: x["t"]) if before else None
    if last is not None and last["kind"] == "lock":
        return "off" if q["cls"] == "half" else "offbig"
    if last is not None and q["t"] - last["t"] < AIRS[1]:
        return q["cls"]
    return "off" if q["cls"] == "half" else "big"


def film_rows():
    cache, rows, last_pop, last_lock = {}, [], {}, {}
    L = labels()
    for i, q in enumerate(L):
        if q["kind"] == "land":
            q = dict(q, cls=film_class(L, i))
        f = ROOT / FILMS[q["film"]]
        if q["film"] not in cache:
            cache[q["film"]] = Sound(alib.load(f)) if f.exists() and alib.has_audio(f) else None
        s = cache[q["film"]]
        if s is None:
            continue
        o = OFFSET.get(q["film"], 0.02)
        roll = tuple(x + o for x in q["roll"]) if q.get("roll") else None
        t = q["t"] + o
        if q["kind"] in ("grind", "slide"):
            if not roll:
                continue
            row = s.lasting(t, q["end"] + o, roll)
            k = last_lock.get(q["film"])
            if k and abs(k["label"] - q["t"]) < 0.15:
                row["vs_lock"] = row["is_at"] - k["loud"]
        elif q["kind"] == "catch":
            row = s.hit(t, None, half=0.06, long=0.05)
            p = last_pop.get(q["film"])
            if p and 0.15 < q["t"] - p["t"] < 0.9:
                row["vs_pop"] = row["loud"] - p["loud"]
        else:
            row = s.hit(t, roll, bool(q.get("after")))
            if q["kind"] == "land" and not roll:           # (only over what comes after: what went before is the air)
                for k in list(row):
                    if k in ("peak", "body") or (k.startswith(("peak_", "body_")) and not k.startswith(("peak_after", "body_after", "peak_air"))):
                        row.pop(k)
        row.update({k: v for k, v in q.items() if k != "t"}, label=q["t"])
        if q["kind"] in ("land", "lock") and row.get("loud") is not None:
            p = last_pop.get(q["film"])
            if p and AIRS[0] < q["t"] - p["label"] < AIRS[1]:
                row["vs_pop"] = row["loud"] - p["loud"]
            if q["kind"] == "land":
                last_pop.pop(q["film"], None)
            else:
                last_lock[q["film"]] = row
                last_pop.pop(q["film"], None)            # (what lands after a lock came off it, not from that pop)
        if q["kind"] == "pop":
            last_pop[q["film"]] = row
        row["judged"] = not (q.get("far") or q.get("noisy") or q["film"] in SQUASHED)
        rows.append(row)
    return rows


# ---- ours

def land_class(e):
    if e.get("vert"):
        return "vert"
    up = e.get("up", [0, 1, 0])
    if float(up[1]) < 0.97:
        return "bank"
    d = float(e.get("drop", 0.0))
    if d < -0.2:
        return "up"
    if e.get("kind", "pop") != "pop":              # rolled or slid off it
        return "offbig" if d >= 0.85 else "off" if d >= 0.25 else "small"
    if d >= 0.85:
        return "big"
    return "half" if d >= 0.25 else "flat"


def on_what(e):
    surf, kind = e.get("surf", "concrete"), e.get("kind", "")
    if kind == "pipe":
        return "pipe"
    if kind == "coping":
        return "coping"
    if surf == "steel":
        return "steel"
    return surf if surf in ("brick", "wood") else "stone"


LOUD = ("pop", "land", "lock", "grind_end", "bump", "hop", "clip", "stumble", "step", "bail", "catch", "respawn", "wall", "slide", "revert", "push")


def rows_of_run(s, ev, played=()):
    """The same from one run of ours; ev: [{e, frame, ..}]."""
    t_of = lambda d: d["frame"] / 60.0
    loud = [(t_of(d), d["e"]) for d in ev if d["e"] in LOUD]
    calm = lambda a, b: not any(a < x < b for x, _ in loud)
    rows, off, last_pop, trick = [], None, None, None
    way = [(t_of(d), float(d["v"])) for d in ev if d["e"] == "_"]
    ev = [d for d in ev if d["e"] != "_"]
    speed = lambda x: min(way, key=lambda q: abs(q[0] - x))[1] if way else 9.0
    rolls = lambda x: speed(x) >= ROLLS
    for i, d in enumerate(ev):
        t = t_of(d)
        inside = 1.0 < t < s.T - 1.0
        k = d["e"]
        if k in ("pop", "air") and off is None:
            off = t
        if k == "pop":
            trick = dict(s.hit(t, (t - 0.6, t - 0.06), half=0.06), label=t) if inside else None
        against = trick["loud"] if trick and trick.get("loud") is not None and AIRS[0] < t - trick["label"] < AIRS[1] else None
        if k in ("bail", "respawn"):
            off = None if k == "respawn" else off
        roll = (off - 0.6, off - 0.06) if off is not None and calm(off - 0.62, off - 0.03) and off > 0.8 and rolls(off - 0.3) else None
        row = None
        if not inside:
            pass
        elif k == "pop" and not d.get("grind"):
            if calm(t - 0.62, t - 0.03) and rolls(t - 0.3):
                row = s.hit(t, (t - 0.6, t - 0.06), half=0.06)
                row.update(kind="pop", surf=d.get("surf", ""))
                last_pop = row
            else:
                last_pop = None
        elif k == "land" and float(d.get("air", 1.0) or 0.0) < AIRS[0]:
            pass                                     # (a lip or a kerb touched; the films' landings are from the air)
        elif k == "land":
            row = s.hit(t, roll, calm(t + 0.02, t + 0.85) and rolls(t + 0.5), half=0.06)
            row.update(kind="land", cls=land_class(d), surf=d.get("surf", ""), impact=d.get("impact"), drop=d.get("drop"), height=d.get("height"), air=d.get("air"))
            if roll is None:
                for x in list(row):
                    if x in ("peak", "body") or (isinstance(x, str) and x.startswith(("peak_", "body_")) and not x.startswith(("peak_after", "body_after", "peak_air"))):
                        row.pop(x)
            if against is not None:
                row["vs_pop"] = row["loud"] - against
            trick = None
        elif k == "catch":
            row = s.hit(t, None, half=0.05, long=0.05)
            row["kind"] = "catch"
            if last_pop and 0.15 < t - last_pop["t"] < 0.9:
                row["vs_pop"] = row["loud"] - last_pop["loud"]
        elif k == "lock" and not d.get("stall"):
            lock = s.hit(t, roll, half=0.06)
            if roll or against is not None:
                row = lock
                if not roll:
                    for x in list(row):
                        if x in ("peak", "body") or x.startswith(("peak_", "body_")):
                            row.pop(x)
                row.update(kind="lock", on=on_what(d), speed=d.get("speed"), type=d.get("type"))
                if against is not None:
                    row["vs_pop"] = row["loud"] - against
            trick = None
            end = next((x for x in ev[i + 1:] if x["e"] in ("grind_end", "bail")), None)
            if end is not None and t_of(end) - t > 0.25:
                g = s.lasting(t, t_of(end), roll or (t - 0.2, t - 0.1))
                g["vs_lock"] = g["is_at"] - lock["loud"]
                if not roll:
                    for x in [x for x in g if x.startswith("level")]:
                        g.pop(x)
                g.update(kind="grind", on=on_what(d), type=d.get("type"), speed=d.get("speed"), judged=True, label=t)
                rows.append(g)
        elif k in ("slide", "revert"):
            end = next((x for x in ev[i + 1:] if x["e"] in (k + "_end", "bail")), None)
            if end is not None and t_of(end) - t > 0.25 and calm(t - 0.62, t - 0.03):
                row = s.lasting(t, t_of(end), (t - 0.6, t - 0.06))
                row.update(kind="slide", on=d.get("surf", ""))
        elif k == "bail":
            hits = [float(p["t"]) for p in played if p.get("cat") == "bail" and t - 0.1 < float(p["t"]) < t + 2.5]
            if hits:
                r = (t - 1.0, t - 0.4)
                if roll and calm(*roll):
                    r = roll
                row = s.hit(hits[0], r, half=0.10)
                row.update(kind="bail", why=d.get("why"))
        if row:
            row["label"] = t
            row["judged"] = True
            rows.append(row)
        if k in ("bail", "respawn"):
            trick = None
        if k == "land" or k == "respawn":
            off = None
    return rows


def ours_rows(dirs, names=(), bare=False, stem=""):
    rows = []
    for d in map(Path, dirs):
        for j in sorted(d.glob("*.json")):
            n = j.stem
            if n.endswith("_played") or (names and n not in names):
                continue
            end = "_" + stem if stem else ""
            wav = next((f for f in (d / (n + end + ".flac"), d / (n + end + ".wav")) if f.exists()), None)
            if wav is None:
                continue
            if bare:
                x = None
                for st, db in SETTINGS.items():
                    f = next((f for f in (d / ("%s_%s.flac" % (n, st)), d / ("%s_%s.wav" % (n, st))) if f.exists()), None)
                    y = alib.load(f) * 10 ** (db / 20)
                    x = y if x is None else x[:min(len(x), len(y))] + y[:min(len(x), len(y))]
            else:
                x = alib.load(wav)
            pl = d / (n + "_played.json")
            played = json.load(open(pl)) if pl.exists() else []
            played = played.get("played", []) if isinstance(played, dict) else played
            for r in rows_of_run(Sound(x), json.load(open(j))["events"], played):
                r["run"] = n
                rows.append(r)
    return rows


# ---- how hard the last limiter works on a hit (tools/audio/sound_only.sh --master)

PRE = 1.0                                       # dB it is fed with (game/audio/bus_layout.tres)


def limiter_work(x, y, pre=PRE, win=0.002):
    """dB it takes off, every `win` s: what goes in (x) against what comes out (y, which is a little later)."""
    n = min(len(x), len(y))
    x, y = np.asarray(x[:n], float) * 10 ** (pre / 20), np.asarray(y[:n], float)
    # how much later: where the two are most alike, over a piece with sound in it
    mids = np.argsort(-np.convolve(x ** 2, np.ones(4800), "same")[4800:max(4801, n - 4800)][::2400])[:3] * 2400 + 4800
    best, lag = None, 0
    for d in range(0, 480):
        e = sum(float(np.dot(x[m - 2400:m + 2400], y[m - 2400 + d:m + 2400 + d])) for m in mids if m + 2400 + d <= n and m >= 2400)
        if best is None or e > best:
            best, lag = e, d
    y = np.concatenate([y[lag:], np.zeros(lag)])
    w = int(win * alib.SR)
    k = n // w
    px, py = (x[:k * w].reshape(k, w) ** 2).mean(axis=1), (y[:k * w].reshape(k, w) ** 2).mean(axis=1)
    loud = px > 10 ** (-38 / 10)
    out = np.zeros(k)
    out[loud] = 10 * np.log10(px[loud] / np.maximum(py[loud], 1e-12))
    return (np.arange(k) + 0.5) * win, np.maximum(out, 0.0)


def work_at(t, work, times, before=0.02, after=0.12):
    return [float(work[(t >= x - before) & (t < x + after)].max()) if ((t >= x - before) & (t < x + after)).any() else 0.0 for x in times]


def limiter_rows(dirs, names=()):
    rows = []
    for d in map(Path, dirs):
        for j in sorted(d.glob("*.json")):
            n = j.stem
            a = next((f for f in (d / (n + "_in.flac"), d / (n + "_in.wav")) if f.exists()), None)
            b = next((f for f in (d / (n + "_out.flac"), d / (n + "_out.wav")) if f.exists()), None)
            if n.endswith("_played") or (names and n not in names) or a is None or b is None:
                continue
            t, work = limiter_work(alib.load(a), alib.load(b))
            for e in json.load(open(j))["events"]:
                if e["e"] in ("pop", "land", "lock", "grind_end", "bump", "stumble", "step", "wall", "catch", "slide"):
                    s = e["frame"] / 60.0
                    rows.append(dict(run=n, kind=e["e"] + (" " + land_class(e) if e["e"] == "land" else ""), label=s, work=work_at(t, work, [s])[0]))
            rows.append(dict(run=n, kind="anything", label=float(t[int(np.argmax(work))]), work=float(work.max())))
    return rows


# ---- what comes out

def name_of(r):
    return r["kind"] + (" " + r["cls"] if r.get("cls") else "") + (" " + r["on"] if r["kind"] in ("lock", "grind") and r.get("on") else "")


def spread(v):
    v = np.array([x for x in v if x is not None and np.isfinite(x)], dtype=float)
    if not len(v):
        return {"n": 0}
    return {"n": int(len(v)), "mid": round(float(np.median(v)), 2), "lo": round(float(np.percentile(v, 20)), 2), "hi": round(float(np.percentile(v, 80)), 2)}


def summary(rows, judged=True):
    out = {}
    for r in rows:
        if judged and not r.get("judged"):
            continue
        out.setdefault(name_of(r), []).append(r)
    keys = lambda k: [w + b for w in KEYS[k.split()[0]] for b in [""] + ["_" + x for x in BANDS]] + ["loud", "bed"] + [w + "_" + b for w in ("is", "bedis") for b in BANDS]
    return {k: {w: spread([r.get(w) for r in v]) for w in keys(k)} for k, v in sorted(out.items())}


def beside(films, ours, what):
    rows = []
    for k in sorted(set(films) | set(ours)):
        for w in what:
            f, o = films.get(k, {}).get(w, {"n": 0}), ours.get(k, {}).get(w, {"n": 0})
            if not f["n"] and not o["n"]:
                continue
            off = round(o["mid"] - f["mid"], 2) if f["n"] and o["n"] else None
            judged = f["n"] >= NEED and off is not None
            rows.append({"kind": k, "what": w, "films": f, "ours": o, "off": off, "judged": judged, "ok": bool(judged and abs(off) <= NEAR)})
    return rows


def show(s):
    return "%5.1f (%5.1f..%5.1f) n %d" % (s["mid"], s["lo"], s["hi"], s["n"]) if s.get("n") else "-"


def table(films, ours, before=None, bands=False):
    what = ["peak", "body", "peak_after", "body_after", "vs_pop", "level", "vs_lock", "peak_air"]
    if bands:
        what = [w + b for w in what for b in [""] + ["_" + x for x in BANDS]]
    lines = ["| kind | what | films: middle (20..80 %%) | %sours | off by | within 2 dB |" % ("before | " if before else ""), "|---|---|---|%s---|---|---|" % ("---|" if before else "")]
    for r in beside(films, ours, what):
        kind = r["kind"].split()[0]
        if r["what"].split("_low")[0].split("_mid")[0].split("_high")[0].split("_top")[0] not in KEYS[kind]:
            continue
        b = "%s | " % show(before.get(r["kind"], {}).get(r["what"], {})) if before else ""
        lines.append("| %s | %s | %s | %s%s | %s | %s |" % (r["kind"], r["what"], show(r["films"]), b, show(r["ours"]), "%+.1f" % r["off"] if r["off"] is not None else "-",
                                                           ("yes" if r["ok"] else "NO") if r["judged"] else "(%d in films)" % r["films"]["n"]))
    return "\n".join(lines)


def clean(o):
    if isinstance(o, dict):
        return {k: clean(v) for k, v in o.items()}
    if isinstance(o, (list, tuple)):
        return [clean(v) for v in o]
    if isinstance(o, float):
        return None if not np.isfinite(o) else round(o, 3)
    return o


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="what", required=True)
    f = sub.add_parser("films")
    o = sub.add_parser("ours")
    o.add_argument("dirs", nargs="+")
    o.add_argument("--names", nargs="*", default=[])
    o.add_argument("--bare", action="store_true")
    o.add_argument("--stem", default="", help="skate: only the bus of skating (tools/audio/sound_only.sh)")
    for p in (f, o):
        p.add_argument("--json")
        p.add_argument("--list", action="store_true")
    li = sub.add_parser("limiter")
    li.add_argument("dirs", nargs="+")
    li.add_argument("--names", nargs="*", default=[])
    li.add_argument("--json")
    t = sub.add_parser("table")
    t.add_argument("films")
    t.add_argument("ours")
    t.add_argument("before", nargs="?")
    t.add_argument("--md")
    t.add_argument("--bands", action="store_true")
    a = ap.parse_args()
    if a.what == "limiter":
        rows = limiter_rows(a.dirs, a.names)
        by = {}
        for r in rows:
            by.setdefault(r["kind"], []).append(r["work"])
        for k, v in sorted(by.items()):
            print("%-12s middle %.1f  90 %% %.1f  most %.1f dB   over 3 dB: %d of %d" % (k, np.median(v), np.percentile(v, 90), max(v), sum(x > 3.0 for x in v), len(v)))
        if a.json:
            json.dump(clean(rows), open(a.json, "w"), indent=1)
        return
    if a.what == "table":
        j = [json.load(open(x))["summary"] for x in (a.films, a.ours, a.before) if x]
        s = table(j[0], j[1], j[2] if len(j) > 2 else None, a.bands)
        print(s)
        if a.md:
            Path(a.md).write_text(s + "\n")
        return
    rows = film_rows() if a.what == "films" else ours_rows(a.dirs, a.names, a.bare, a.stem)
    if a.list:
        for r in rows:
            print({k: (round(v, 1) if isinstance(v, float) else v) for k, v in r.items() if not any(k.endswith("_" + b) for b in BANDS)})
    out = {"rows": rows, "summary": summary(rows), "all": summary(rows, judged=False)}
    if a.json:
        Path(a.json).parent.mkdir(parents=True, exist_ok=True)
        json.dump(clean(out), open(a.json, "w"), indent=1)
    for k, v in out["summary"].items():
        print("%-14s" % k, "   ".join("%s %s" % (w, show(v[w])) for w in KEYS[k.split()[0]]))


if __name__ == "__main__":
    main()
