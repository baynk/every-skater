#!/usr/bin/env python3
"""An audio-language model as a listener: one ten-second clip, one question, the answer read off the chances of its first word (Yes or No); of two clips the one with the higher chance. It is tested first on
pairs whose answer is known; only a question that passes is asked about ours.

  A model that needs more than 4 GB runs alone:   python3 tools/heavy.py run --slots 3 -- .venv/bin/python tools/gpu.py run -- timeout 1100 …
  .venv/bin/python -I tools/audio/ask_lm.py measure MODEL                   how much memory it takes, with one clip (first of all; under 7 GB or it is not used)
  .venv/bin/python -I tools/audio/ask_lm.py test1  MODEL [--secs S]         the known pairs (goes on where it was; --secs: at most so long; each clip's answer is written down at once)
  .venv/bin/python -I tools/audio/ask_lm.py pairs1 MODEL [--secs S]         the critic's ten pairs (only questions that passed)
  .venv/bin/python -I tools/audio/ask_lm.py report [MODEL ...] [--md OUT]   what came out
  MODEL: a name of get_lm.py (work/models/lm). Runs llama-server (Homebrew's llama.cpp) on this Mac, one model at a time; nothing leaves it.

Clips are 10 s, mono, at one loudness (-23 LUFS) unless the loudness is the question, low-passed and through one AAC round trip (alib.condition), so that a file's own traces do not answer.
(Two clips in one request, A or B in both orders, were tried until Nov 27 16:08; their results are in *_test.json. They want twice the context: not asked any more.)
"""
import argparse, base64, ctypes, hashlib, io, json, random, signal, socket, struct, subprocess, sys, time, urllib.request
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
from heavy import tight

SR = alib.SR
LM = alib.ROOT / "work/models/lm"
KEEP = alib.ROOT / "work/audio/lm"
QUESTIONS = {
    "being there": dict(one="Is this the sound of being there at a real skate spot, next to a real person riding a skateboard?", ask="Which recording sounds more like being there at a real skate spot, next to a real person riding a skateboard?", sets=["skating or kitchen", "dull", "imitation", "late hits", "video or game", "skating with music or game"], must=["skating or kitchen", "skating with music or game"]),
    "impacts": dict(one="Do the impacts in this recording (the board hitting the ground, the metal trucks on edges) sound like real ones?", ask="In which recording do the impacts (the board hitting the ground, the metal trucks on edges) sound more like real ones?", sets=["no hits", "dull", "imitation", "late hits", "imitation, both with music", "skating with music or game"], must=["no hits", "imitation", "imitation, both with music", "skating with music or game"]),
    "mix": dict(one="Is this a full and good sound mix?", ask="Which recording has the fuller and better sound mix?", sets=["dull", "quiet", "bad mix"], must=["bad mix", "dull"]),
    "skate video": dict(one="Would this be a good sound track for a skateboarding video?", ask="Which recording would be the better sound track for a skateboarding video?", sets=["skating or kitchen", "video or game", "skating with music or game", "with skating or music alone"], must=["skating with music or game", "with skating or music alone"]),
}
SETS = {"skating or kitchen": "real skating against household and office sounds", "no hits": "real skating against the same with its hits brought down to the rest", "dull": "real skating against the same without what is over 1 kHz",
        "imitation": "real skating against computer-made imitations of it", "late hits": "real skating against the same with its hits 150 ms late", "quiet": "real skating against the same 6 dB softer",
        "video or game": "skate videos with music against game films with music", "skating with music or game": "real skating with a song 3 dB under it against game films",
        "imitation, both with music": "real skating against computer-made imitations of it, the same song 3 dB under both",
        "bad mix": "a run of ours against the same badly mixed (music far too loud, skating dull, clipped, no hits, thin)", "with skating or music alone": "real skating with a song 3 dB under it against the song alone"}
LEAST = 8
MOST_GB = 4.0          # (Nov 27 16:20, decided: no audio-language model runs on this Mac beside the rest. Qwen2-Audio-7B as 4-bit numbers had a footprint of 9.9 GB and left 58 MB free; nothing this size is started again)


# ---- the answers

def chance(top, a, b):
    """The chance of answer `a` against `b` in the list of first words, or nothing if it says neither."""
    p = {a: 0.0, b: 0.0}
    for t in top:
        w = t["token"].strip().strip("*\"'.:()").lower()
        for k in p:
            if w == k.lower():
                p[k] += float(np.exp(t["logprob"]))
    s = p[a] + p[b]
    return p[a] / s if s > 1e-4 else None


def right(p_good_first, p_bad_first):
    """p: the chance it gives to the first clip, when the good one is first, and when the bad one is."""
    if p_good_first is None or p_bad_first is None:
        return "no answer"
    a, b = p_good_first > 0.5, p_bad_first < 0.5
    return "right" if a and b else "wrong" if not a and not b else "order"


def right_one(good, bad):
    """One clip at a time: the chance of Yes for the good clip and for the bad one."""
    if good is None or bad is None:
        return "no answer"
    return "right" if good > bad + 1e-4 else "wrong" if bad > good + 1e-4 else "order"


def lost(res, q):
    """It cannot pass any more: of a set it must get right it has got three or more not right."""
    return any(r["n"] - r["right"] > 10 - LEAST for k, r in res.get(q, {}).items() if k in QUESTIONS[q]["must"])


def passes(res, q):
    s = QUESTIONS[q]["sets"]
    got = {k: res.get(q, {}).get(k) for k in s}
    if any(v is None for v in got.values()):
        return False
    return all(got[k]["right"] >= LEAST * got[k]["n"] / 10 for k in QUESTIONS[q]["must"]) and sum(v["right"] for v in got.values()) >= 0.8 * sum(v["n"] for v in got.values())


# ---- the clips

def level(x, to=-23.0):
    return x * 10 ** ((to - alib.lufs(x)) / 20)


def ten(x, n=10 * SR):
    while len(x) < n:
        x = np.concatenate([x, np.zeros(int(0.15 * SR)), x])
    return x[:n]


def hits_of(x):
    """(what is under its hits, its hits): the sum is x."""
    h = int(0.002 * SR)
    e = np.sqrt(np.convolve(x ** 2, np.ones(2 * h) / (2 * h), "same")) + 1e-9
    m = np.sqrt(np.median(e ** 2))
    from scipy.ndimage import minimum_filter1d
    g = minimum_filter1d(np.minimum(1.0, 1.6 * m / e), 4 * h)
    g = np.convolve(g, np.ones(2 * h) / (2 * h), "same")
    return x * g, x * (1.0 - g)


def late(x, secs):
    under, hits = hits_of(x)
    k = int(secs * SR)
    return under + np.concatenate([np.zeros(k), hits])[:len(x)]


def known(which):
    """Ten pairs (the better first) of a set."""
    from pairs_sound import RAW, VIDEOS, GAMES, CLIPS, thin
    from fair_probe import over, song
    raw = lambda k: alib.load(CLIPS / RAW[k][0], start=RAW[k][1] or None, dur=10.0)
    game = lambda k: alib.load(CLIPS / GAMES[k][0], start=GAMES[k][1] or None, dur=10.0)
    out = []
    for k in range(10):
        if which == "skating or kitchen":
            r = [q for q in json.load(open(alib.ROOT / "work/audio/testneg.json")) if set(q["labels"]) & {"Dishes_and_pots_and_pans", "Typing", "Drawer_open_or_close", "Cutlery_and_silverware", "Zipper_(clothing)", "Writing", "Walk_and_footsteps", "Sliding_door", "Coin_(dropping)",
                                                                                                         "Keys_jangling", "Computer_keyboard", "Door", "Cupboard_open_or_close", "Water_tap_and_faucet", "Microwave_oven"} and "Vehicle" not in q["labels"]]
            random.Random(3).shuffle(r)
            out.append((level(raw(k)), level(ten(alib.load(alib.ROOT / r[k]["file"], dur=30.0)))))
        elif which == "no hits":
            x = level(raw(k))
            out.append((x, level(hits_of(x)[0])))
        elif which == "dull":
            x = level(raw(k))
            out.append((x, level(alib.lowpass(alib.lowpass(x, 1000), 1000))))
        elif which in ("imitation", "imitation, both with music"):
            f = sorted((alib.ROOT / "work/audio/synth_test").glob("*.wav"))
            random.Random(7 + k).shuffle(f)
            y = np.concatenate([np.concatenate([level(alib.load(p)[:3 * SR]) if len(alib.load(p)) > SR // 2 else alib.load(p), np.zeros(int(0.2 * SR))]) for p in f[:9]])
            pair = (level(raw(k)), level(ten(y)))
            out.append(pair if which == "imitation" else tuple(level(over(z, song(k), -3.0)) for z in pair))
        elif which == "late hits":
            x = level(raw(k))
            out.append((x, level(late(x, 0.15))))
        elif which == "quiet":
            x = level(raw(k))
            out.append((x, x * 10 ** (-6 / 20)))
        elif which == "video or game":
            out.append((level(alib.load(CLIPS / VIDEOS[k][0], start=VIDEOS[k][1], dur=10.0)), level(game(k))))
        elif which == "skating with music or game":
            out.append((level(over(raw(k), song(k), -3.0)), level(game(k))))
        elif which == "with skating or music alone":
            out.append((level(over(raw(k), song(k), -3.0)), level(song(k))))
        elif which == "bad mix":
            d = alib.ROOT / "work/audio/fair/stems"
            runs = sorted(d.glob("*_skate.wav"))
            p = runs[k % len(runs)]
            at = 3.0 + 1.5 * k if alib.duration(p) > 14.5 + 1.5 * k else 1.0
            sk, pl = (alib.load(Path(str(p).replace("_skate", "_" + s)), start=at, dur=10.0) for s in ("skate", "place"))
            m = song(k)
            n = min(len(sk), len(pl), len(m))
            sk, pl, m = sk[:n], pl[:n], m[:n]
            good = over(sk + pl, m, -5.0)
            bad = [lambda: over(sk + pl, m, 16.0), lambda: over(alib.lowpass(sk, 600) + pl, m, -5.0), lambda: np.clip(level(good) * 14.0, -0.5, 0.5), lambda: over(hits_of(sk)[0] * 0.5 + pl, m, 6.0), lambda: thin(good)][k % 5]()
            out.append((level(good), level(bad)))
        else:
            raise SystemExit("no such set: " + which)
    return out


def pairs_of_the_critic():
    """name -> (ours, theirs)"""
    from fair_probe import PAIRS
    key = json.load(open(alib.ROOT / "rounds/02/pairs_key/key.json"))["pairs"]
    kb = alib.ROOT / "rounds/02/pairs_key/key_p05b.json"
    if kb.exists():
        key.update(json.load(open(kb))["pairs"])
    out = {}
    for p, q in sorted(key.items()):
        o = q["ours"]
        out[p] = (level(alib.load(PAIRS / p / (o + ".wav"))), level(alib.load(PAIRS / p / (("B" if o == "A" else "A") + ".wav"))))
    return out


# ---- the model

def wav64(x, sr=16000):
    import soxr
    b = io.BytesIO()
    sf.write(b, soxr.resample(x, SR, sr, quality="VHQ"), sr, format="WAV", subtype="PCM_16")
    return base64.b64encode(b.getvalue()).decode()


def files_of(d):
    """(the model, its projector: the smallest there is), if both and half a gigabyte to think in are under what this Mac may hold."""
    g = sorted(Path(d).glob("*.gguf"), key=lambda p: p.stat().st_size)
    mm = [p for p in g if "mmproj" in p.name]
    m = [p for p in g if "mmproj" not in p.name]
    if not mm or not m:
        raise SystemExit("no model or no projector in %s" % d)
    gb = (m[0].stat().st_size + mm[0].stat().st_size) / 1e9 + 0.5
    if gb > MOST_GB:
        raise SystemExit("%.2f GB: more than %.1f" % (gb, MOST_GB))
    return m[0], mm[0]


def command(model, mm, port):
    """One clip a request (800 tokens), and nothing kept. (Nov 27 16:12: the server's own settings keep up to 8 GB of old requests and 32 states in memory; the Mac had 17 % free and swapped out 8.7 GB.)"""
    return ["llama-server", "-m", str(model), "--mmproj", str(mm), "--port", str(port), "--host", "127.0.0.1", "-c", "1024", "-b", "256", "-ub", "256", "--parallel", "1", "-ngl", "99", "--cache-ram", "0", "--ctx-checkpoints", "0",
            "--no-cache-idle-slots", "--no-warmup", "-fa", "on", "-ctk", "q8_0", "-ctv", "q8_0", "--fit", "off", "--no-webui", "--jinja"]


def memory(pid):
    """(GB of a process that are in memory, with what it reads from files; GB that are its own, with the card's), as the system counts them."""
    b = ctypes.create_string_buffer(96)
    if ctypes.CDLL("/usr/lib/libproc.dylib").proc_pid_rusage(pid, 0, b):
        return 0.0, 0.0
    res, foot = struct.unpack_from("<QQ", b.raw, 64)
    return res / 1e9, foot / 1e9


class Server:
    MOST = 7.0                        # GB in all

    def __init__(self, name):
        self.model, self.mm = files_of(LM / name)
        self.name, self.p, self.peak = name, None, (0.0, 0.0)

    def up(self):
        t = time.time()
        while time.time() - t < 180:
            try:
                if b"ok" in urllib.request.urlopen("http://127.0.0.1:%d/health" % self.port, timeout=2).read():
                    return True
            except Exception:
                if self.p.poll() is not None:
                    return False
                time.sleep(0.5)
        return False

    def __enter__(self):
        s = socket.socket()
        s.bind(("127.0.0.1", 0))
        self.port = s.getsockname()[1]
        s.close()
        KEEP.mkdir(parents=True, exist_ok=True)
        self.log = open(KEEP / (self.name + ".log"), "w")
        signal.signal(signal.SIGTERM, lambda *a: sys.exit(143))          # (`timeout` and the gate end us with it: the server must go as well)
        self.p = subprocess.Popen(command(self.model, self.mm, self.port), stdout=self.log, stderr=subprocess.STDOUT)
        try:
            if self.up():
                return self
        except BaseException:
            self.__exit__()
            raise
        self.__exit__()
        raise SystemExit("the server did not come up: " + str(KEEP / (self.name + ".log")))

    def __exit__(self, *a):
        self.p.terminate()
        try:
            self.p.wait(20)
        except subprocess.TimeoutExpired:
            self.p.kill()
        self.log.close()

    def check(self):
        """Ends everything when it has grown over what it may have."""
        m = memory(self.p.pid)
        self.peak = tuple(max(x, y) for x, y in zip(self.peak, m))
        if max(m) > self.MOST:
            raise SystemExit("the server has %.1f GB in memory, %.1f of its own: more than %.1f, ended" % (*m, self.MOST))

    def say(self, content, n=1):
        body = dict(messages=[dict(role="user", content=content)], temperature=0.0, max_tokens=n, logprobs=True, top_logprobs=20, cache_prompt=False, chat_template_kwargs={"enable_thinking": False})
        r = urllib.request.Request("http://127.0.0.1:%d/v1/chat/completions" % self.port, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
        c = json.load(urllib.request.urlopen(r, timeout=120))["choices"][0]
        return c["message"].get("content") or "", (c.get("logprobs") or {}).get("content") or []

    def two(self, x, y, ask):
        """The chance it gives to the first of two clips, and its first word."""
        a = lambda z: {"type": "input_audio", "input_audio": {"data": wav64(z), "format": "wav"}}
        txt, lp = self.say([{"type": "text", "text": "Recording A:"}, a(x), {"type": "text", "text": "Recording B:"}, a(y), {"type": "text", "text": ask + " Answer with one letter, A or B, and nothing else."}], 3)
        for q in lp:
            c = chance(q["top_logprobs"], "A", "B")
            if c is not None:
                return c, txt
        return None, txt


    def one(self, x, ask):
        """The chance of Yes against No for one clip, and its first word."""
        txt, lp = self.say([{"type": "input_audio", "input_audio": {"data": wav64(x), "format": "wav"}}, {"type": "text", "text": ask + " Answer with one word, Yes or No, and nothing else."}], 3)
        for q in lp:
            c = chance(q["top_logprobs"], "Yes", "No")
            if c is not None:
                return c, txt
        return None, txt


def ready(x):
    """As every clip of the validation was made (alib.condition sets the peak), and then at one loudness again: what has no hits is not louder for it."""
    return np.clip(level(alib.condition(x)), -0.99, 0.99)


def run(name, what, secs):
    """The known pairs (test1) or the critic's (pairs1), one clip a request; each answer is written down before the next is asked."""
    f = KEEP / (name + "_" + what + ".json")
    KEEP.mkdir(parents=True, exist_ok=True)
    done = json.load(open(f)) if f.exists() else {}
    whole = lambda k: {"good", "bad"} <= set(done.get(k, {}))
    t0, test = time.time(), what == "test1"
    todo = []
    if test:
        for q in QUESTIONS:
            for s in QUESTIONS[q]["sets"]:
                todo += [(q, s, k) for k in range(10) if not whole("%s|%s|%d" % (q, s, k))]
        todo = [v for v in todo if v[1] != "bad mix" or len(list((alib.ROOT / "work/audio/fair/stems").glob("*_skate.wav"))) >= 6]
        todo.sort(key=lambda v: list(SETS).index(v[1]))
        todo = [v for v in todo if not lost(table(done), v[0])]
    else:
        res = table(json.load(open(KEEP / (name + "_test1.json"))))
        ok = [q for q in QUESTIONS if passes(res, q)]
        print("passed:", ok)
        todo = [(q, p, 0) for q in ok for p in pairs_of_the_critic() if not whole("%s|%s|0" % (q, p))]
    if not todo:
        print("done")
        return
    if why := tight():
        print("not started:", why)
        return
    cache, crit = {}, None if test else pairs_of_the_critic()
    with Server(name) as m:
        for q, s, k in todo:
            if test:
                if lost(table(done), q):
                    continue
                if s not in cache:
                    cache = {s: [(ready(a), ready(b) if s != "quiet" else ready(a) * 10 ** (-6 / 20)) for a, b in known(s)]}
                good, bad = cache[s][k]
            else:
                good, bad = (ready(v) for v in crit[s])
            v = done.setdefault("%s|%s|%d" % (q, s, k), {})
            for part, clip in (("good", good), ("bad", bad)):
                if part in v:
                    continue
                if why := (tight() or (time.time() - t0 > secs and "time is up")):
                    print("not done (%s)" % why)
                    return
                v[part], v.setdefault("words", {})[part] = (lambda a: (a[0], a[1][:20]))(m.one(clip, QUESTIONS[q]["one"]))
                json.dump(done, open(f, "w"), indent=1)
                m.check()
    print("done")


def measure(name):
    """What the server has in memory with one clip (the first of the known ones): (in memory, its own) when it is up, and the most while it answers."""
    import threading
    x = ready(known("no hits")[0][0])
    with Server(name) as m:
        m.check()
        print("up: %.2f GB in memory, %.2f its own" % memory(m.p.pid), flush=True)
        on = [True]
        most = [(0.0, 0.0)]
        def look():
            while on[0]:
                most[0] = tuple(max(a, b) for a, b in zip(most[0], memory(m.p.pid)))
                time.sleep(0.05)
        t = threading.Thread(target=look)
        t.start()
        try:
            for i in range(3):
                print("clip %d: %s; most so far %.2f GB in memory, %.2f its own" % (i + 1, m.one(x, QUESTIONS["impacts"]["one"]), *most[0]), flush=True)
        finally:
            on[0] = False
            t.join()
        try:
            o = subprocess.run(["footprint", str(m.p.pid)], capture_output=True, text=True, timeout=20).stdout
            print("\n".join(l for l in o.splitlines() if "Footprint" in l or "peak" in l or "TOTAL" in l), flush=True)
        except (OSError, subprocess.TimeoutExpired) as e:
            print("footprint:", e)


def verdict(v):
    return right_one(v["good"], v["bad"]) if "good" in v else right(v["good_first"], v["bad_first"])


def table(done):
    res = {}
    for key, v in done.items():
        q, s, _ = key.split("|")
        if not ({"good", "bad"} <= set(v) or {"good_first", "bad_first"} <= set(v)):
            continue
        r = res.setdefault(q, {}).setdefault(s, dict(right=0, order=0, wrong=0, none=0, n=0))
        r["n"] += 1
        r[{"right": "right", "order": "order", "wrong": "wrong", "no answer": "none"}[verdict(v)]] += 1
    return res


def report(names):
    L = []
    for n in names:
        if not (LM / n / "source.json").exists():
            continue
        src = json.load(open(LM / n / "source.json"))
        for t, g, how in (("_test.json", "_pairs.json", "two clips, A or B, in both orders"), ("_test1.json", "_pairs1.json", "one clip at a time, the chance of Yes")):
            f, g = KEEP / (n + t), KEEP / (n + g)
            if not f.exists():
                continue
            res = table(json.load(open(f)))
            L += ["## %s, %s (%s, %s, %s)" % (n, how, src["base_model"], src["repository"], src["licence"]), "", "Known pairs: right / undecided (two clips: the order decided) / wrong / no answer, of so many. Bold: the sets a question must get 8 of 10 in (and 80% over all of its sets).", "",
                  "| question | " + " | ".join(SETS) + " | passes |", "|---|" + "---|" * (len(SETS) + 1)]
            for q in QUESTIONS:
                c = []
                for s in SETS:
                    r = res.get(q, {}).get(s)
                    b = "**" if s in QUESTIONS[q]["must"] else ""
                    c.append("" if r is None else b + "%d/%d/%d/%d of %d" % (r["right"], r["order"], r["wrong"], r["none"], r["n"]) + b)
                L.append("| %s | %s | %s |" % (q, " | ".join(c), "YES" if passes(res, q) else "no (left off: it cannot pass any more)" if lost(res, q) and any(s not in res.get(q, {}) for s in QUESTIONS[q]["sets"]) else "no"))
            if g.exists():
                L += ["", "The critic's ten pairs (p05b for p05): ours / undecided / theirs / no answer:"]
                by = {}
                for key, v in json.load(open(g)).items():
                    q, p, _ = key.split("|")
                    if p != "p05":
                        by.setdefault(q, []).append((p, verdict(v)))
                for q, v in by.items():
                    L.append("- %s: %d / %d / %d / %d of %d (theirs: %s)" % (q, *(sum(x == w for _, x in v) for w in ("right", "order", "wrong", "no answer")), len(v), ", ".join(p for p, x in v if x == "wrong") or "none"))
            L.append("")
    return "\n".join(L)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", choices=["test1", "pairs1", "measure", "report"])
    a.add_argument("names", nargs="*")
    a.add_argument("--secs", type=float, default=100000)
    a.add_argument("--md")
    a = a.parse_args()
    if a.what == "report":
        o = report(a.names or sorted(p.name for p in LM.iterdir() if p.is_dir()))
        print(o)
        if a.md:
            Path(a.md).write_text(o + "\n")
    elif a.what == "measure":
        measure(a.names[0])
    else:
        run(a.names[0], a.what, a.secs)
