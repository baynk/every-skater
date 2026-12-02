#!/usr/bin/env python3
"""The ten sound pairs of round 4 (rounds/04/sound/final_ten: the same ten stretches of theirs, the same moments of ours, nothing tuned on them) again on another frozen game, made for judges who
may make no files: one command.

   .venv/bin/python -I tools/audio/ten_again.py all --round 5 --snap final5 --blind snd8 [--no-heard]
   ... check | renders | make | pictures | heard | blind                                          one step of it (it goes on where it stood)

 check     the frozen copy is there; is its sound code and library round 4's (final4)? a clone of it (work/snap/sound_base) is made, from which it renders (render_sound.py puts an override.cfg
           with tiny pictures into the game it renders from: never into the frozen copy itself)
 renders   ten rides of the tapes from their beginning, music on where theirs has it. The songs are not left to chance: they are round 4's (SONGS). Through the gate; the card in turns; it tries
           again until all ten are there. About 8 minutes of the card
 make      where each begins in its render (the landings of the index: the same ride, or it ends), the sides newly shuffled (balanced), sheets and tables; key to work/arms_key/sound_final<R>
 pictures  pair_pictures.py      heard   heard.py (the listening models on the processor, not while anything is measured)      blind   the copies for the judges in work/blind/<blind>
Through the gate by itself (tools/heavy.py): start it outside the gate.
"""
import argparse, hashlib, importlib.util, json, os, random, re, shutil, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PY = ROOT / ".venv/bin/python"
spec = importlib.util.spec_from_file_location("final_ten", ROOT / "rounds/04/sound/final_ten/final_ten.py")
F = importlib.util.module_from_spec(spec)
spec.loader.exec_module(F)
# the songs of the pairs with music: those the game had picked by chance in round 4 (rounds/04/sound/final_ten/songs.txt), taken again so that nothing but the game differs
SONGS = {"s02": "square-people-write-it-down", "s03": "quantum-jazz-orbiting-a-distant-planet", "s04": "yellow-cop-run-run", "s05": "quantum-jazz-orbiting-a-distant-planet",
         "s08": "angstbreaker-two-thirds-straight-edge", "s09": "angstbreaker-two-thirds-straight-edge", "s10": "yellow-cop-run-run"}
IDS = [q[0] for q in F.TEN]
MUSIC = [q[0] for q in F.TEN if q[4]]
BLIND = ["A.wav", "B.wav", "sheet.jpg", "table.md", "what.txt"]
WORST = 0.05                                      # s a landing may lie off the index's: else it is another ride


def dirs(a):
    m = re.fullmatch(r"(\d+)(\w*)", str(a.round))
    if not m:
        raise SystemExit("a round is a number, or a number and a letter: %s" % a.round)
    label = "%02d%s" % (int(m.group(1)), m.group(2))
    return dict(out=ROOT / ("work/sound2/ten%s" % a.round), pairs=ROOT / ("work/sound2/sp_final%s" % a.round), round=ROOT / ("rounds/%s/sound_final" % label),
                key=ROOT / "work/arms_key" / (a.key or "sound_final%s" % a.round) / "key.json",
                blind=ROOT / "work/blind" / a.blind, salt=ROOT / ("work/sound2/final%s_salt.txt" % a.round), game=ROOT / "work/snap/sound_base", frozen=ROOT / "work/snap" / a.snap)


def again(a):
    """The words a job of this program is called with, so that it means the same round."""
    return ["--round", str(a.round), "--snap", a.snap, "--blind", a.blind] + (["--key", a.key] if a.key else [])


def gate(what, cmd, short=True, secs=148):
    return subprocess.run([sys.executable, str(ROOT / "tools/heavy.py"), "run"] + (["--short"] if short else []) + ["--what", "sound: " + what, "--", "timeout", str(secs)] + [str(c) for c in cmd], cwd=ROOT).returncode


def differ(a, b, skip=(".godot", "override.cfg")):
    r = subprocess.run(["diff", "-rq"] + sum((["-x", s] for s in skip), []) + [str(a), str(b)], capture_output=True, text=True)
    return [l for l in r.stdout.splitlines() if l.strip()]


def salt_for(n=10, half=5, music=(2, 3, 4, 5, 8, 9, 10), of=(3, 4)):
    while True:
        s = os.urandom(8).hex()
        m = {i: random.Random(hashlib.sha256((s + "s%02d" % i).encode()).hexdigest()).random() < 0.5 for i in range(1, n + 1)}
        if sum(m.values()) == half and sum(m[i] for i in music) in of:
            return s


# ---- the steps
def check(a, D):
    if not D["frozen"].exists():
        raise SystemExit("%s is not there: freeze first (zsh tools/snap.sh %s)" % (D["frozen"], a.snap))
    D["round"].mkdir(parents=True, exist_ok=True)
    L = ["The frozen game: %s" % D["frozen"].name]
    old = ROOT / "work/snap/final4"
    if old.exists():
        for part in ("src/audio", "audio"):
            d = differ(old / part, D["frozen"] / part)
            L.append("%s: %s" % (part, "file by file that of round 4 (final4)" if not d else "%d differences from round 4 (final4): %s" % (len(d), "; ".join(d[:8]))))
    shutil.rmtree(D["game"], ignore_errors=True)
    subprocess.run(["cp", "-Rc", str(D["frozen"]), str(D["game"])], check=True)
    d = differ(D["frozen"], D["game"])
    if d:
        raise SystemExit("the clone is not the frozen game: %s" % d[:3])
    L.append("rendered from a clone of it (work/snap/sound_base), equal file by file; %s has %s override.cfg" % (D["frozen"].name, "an" if (D["frozen"] / "override.cfg").exists() else "no"))
    (D["round"] / "game.txt").write_text("\n".join(L) + "\n")
    print("\n".join(L), flush=True)


def there(D, i):
    return (D["out"] / (i + "_played.json")).exists()


def render_some(a, D, ids):
    F.GAME = D["game"]
    by = F.rows()
    for i, what, ours, theirs, music, pick in F.TEN:
        if i not in ids or there(D, i):
            continue
        name, start = ours.rsplit(":", 1)
        bad = F.R.render(by[name]["file"], D["out"], i, secs=float(start) + F.SECS.get(i, 10.0) + 1.0, game=D["game"], track=SONGS.get(i, ""), bare_=not music)
        if not music:
            F.R.bare(D["out"], i)
        with open(D["out"] / "errors.txt", "a") as f:
            f.write("%s %d %s\n" % (i, len(bad), bad[:1]))
        print(i, name, SONGS.get(i, "no music"), "rendered; errors of the game: %d %s" % (len(bad), bad[:1]), flush=True)


def wait_for_the_card(secs=4 * 3600, look=150):
    """Outside the gate, until a turn of the card can be had or so many seconds are over: a job that waits for the card in the gate holds a slot for nothing (round 6: eleven times a quarter of an
    hour). A turn is taken and given back at once, nothing is drawn: who is listed as having the card may only be waiting for commands, and gpu.py knows after a minute and a half of looking."""
    t0 = time.time()
    while time.time() - t0 < secs:
        if subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--what", "sound: is there a turn", "--wait", str(look), "--", "true"], capture_output=True, text=True).returncode == 0:
            return True
    return False


def renders(a, D):
    D["out"].mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    while not all(there(D, i) for i in IDS):
        if time.time() - t0 > a.hours * 3600:
            raise SystemExit("not all ten in %.1f hours; they are kept, start it again" % a.hours)
        for part in (["s07", "s03", "s09", "s10"], ["s02", "s01", "s06"], ["s04", "s05", "s08"]):
            todo = [i for i in part if not there(D, i)]
            if todo:
                wait_for_the_card()
                gate("ten pairs again, renders %s (gpu turns, 4 min)" % " ".join(todo), [PY, "-I", Path(__file__).resolve(), "some"] + again(a) + ["--ids", ",".join(todo)], short=False, secs=700)
        time.sleep(2)


def make(a, D):
    by = F.rows()
    pairs, rides, bad = [], [], []
    for i, what, ours, theirs, music, pick in F.TEN:
        name, start = ours.rsplit(":", 1)
        secs = F.SECS.get(i, 10.0)
        o, worst, n = F.offset(D["out"] / (i + ".json"), by[name], float(start), secs)
        rides.append("%s %-30s landings found %2d, render %.3f s after the index, the worst %.3f s off it" % (i, ours, n, o, worst))
        if worst > WORST or n < 2:
            bad.append(rides[-1])
        pairs.append(dict(id=i, what=what, secs=secs, ours=dict(wav=str((D["out"] / (i + ("_bare.wav" if not music else ".wav")))), log=str(D["out"] / (i + ".json")), start=round(float(start) + o, 3), moment=ours, worst=round(worst, 3)),
                          theirs=dict(file=theirs[0], start=theirs[1], stretch=pick, music=music)))
    D["round"].mkdir(parents=True, exist_ok=True)
    (D["round"] / "same_ride.txt").write_text("\n".join(rides) + "\n")
    print("\n".join(rides), flush=True)
    if bad:
        raise SystemExit("another ride than the index: the simulation has changed\n" + "\n".join(bad))
    json.dump(dict(about="the ten pairs of round 4 again, round %s" % a.round, pairs=pairs), open(D["round"] / "spec.json", "w"), indent=1)
    if not D["salt"].exists():
        D["salt"].write_text(salt_for())
    if D["pairs"].exists():
        shutil.rmtree(D["pairs"])
    gate("ten pairs again, made", [PY, "-I", ROOT / "tools/audio/sound_pairs.py", "make", D["round"] / "spec.json", D["pairs"], "--key", D["key"], "--salt", D["salt"].read_text()])
    for i in IDS:
        d = D["round"] / i
        d.mkdir(parents=True, exist_ok=True)
        for f in BLIND:
            shutil.copy(D["pairs"] / i / f, d / f)
    (D["round"] / ".gitignore").write_text("*.wav\n")
    print("pairs made", flush=True)


def pictures(a, D):
    for part in (IDS[:5], IDS[5:]):
        gate("ten pairs again, pictures", [PY, "-I", ROOT / "tools/audio/pair_pictures.py"] + [D["round"] / i for i in part])


def heard(a, D):
    gate("ten pairs again, the listening models", [PY, "-I", ROOT / "tools/audio/heard.py", D["round"]], short=False, secs=1100)


def wanted(D):
    """What a judge's folder holds: [(pair, file)]."""
    out = []
    for i in IDS:
        n = int(-(-F.SECS.get(i, 10.0) // 2.0))
        names = BLIND + ["A_spec.jpg", "B_spec.jpg", "levels.jpg"] + ["%s_s%d.jpg" % (s, k) for s in "AB" for k in range(n)]
        out += [(i, f) for f in names]
    return out


def blind(a, D):
    L = []
    miss = [(i, f) for i, f in wanted(D) if not (D["round"] / i / f).exists()]
    if miss:
        raise SystemExit("not there yet: %s" % miss[:6])
    if D["blind"].exists():
        old = D["blind"].with_name(D["blind"].name + "_before_%s" % time.strftime("%H%M%S"))
        D["blind"].rename(old)
        L.append("an older %s is kept as %s" % (D["blind"].name, old.name))
    texts = all((D["round"] / i / ("heard_%s.txt" % s)).exists() for i in IDS for s in "AB")
    for i, f in wanted(D):
        (D["blind"] / i).mkdir(parents=True, exist_ok=True)
        shutil.copy(D["round"] / i / f, D["blind"] / i / f)
    for i in IDS:
        for s in "AB":
            if texts:
                shutil.copy(D["round"] / i / ("heard_%s.txt" % s), D["blind"] / i / ("heard_%s.txt" % s))
    key = json.load(open(D["key"]))["pairs"]
    L.append("files for the judges: %s, %d of them, the same names in every folder; what the listening models say: %s" % (D["blind"], sum(1 for _ in D["blind"].rglob("*") if _.is_file()), "in it" if texts else "NOT in it (heard was not run)"))
    L.append("ours is A in %d of 10, in %d of the %d with music" % (sum(v["ours"] == "A" for v in key.values()), sum(key[i]["ours"] == "A" for i in MUSIC), len(MUSIC)))
    out = subprocess.run([str(PY), "-I", str(ROOT / "rounds/02/sound/app_final/leaks.py"), str(D["round"]), str(D["key"])], capture_output=True, text=True).stdout
    L += out.splitlines()[:2]
    L.append("loudness of the two sides of a pair: %s" % "; ".join(sorted(set(l.split("|")[2].strip() + " / " + l.split("|")[3].strip() for i in IDS for l in (D["round"] / i / "table.md").read_text().splitlines() if l.startswith("| loudness")))))
    words = [i for i, _ in wanted(D) if any(w in (D["blind"] / i / f).read_text(errors="ignore").lower() for w in ("ours", "theirs") for f in ("what.txt", "table.md"))]
    L.append("words of whose it is in what.txt or table.md: %s" % ("none" if not words else sorted(set(words))))
    (D["round"] / "blind.txt").write_text("\n".join(L) + "\n")
    print("\n".join(L), flush=True)


def songs(a, D):
    s = " ".join("%s@%.1f" % (p["id"], p["ours"]["start"]) for p in json.load(open(D["round"] / "spec.json"))["pairs"] if p["theirs"]["music"])
    r = subprocess.run("%s -I rounds/04/sound/which_song.py %s %s" % (PY, D["out"], s), shell=True, capture_output=True, text=True, cwd=ROOT)
    (D["round"] / "songs.txt").write_text(r.stdout + r.stderr)
    print(r.stdout, flush=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("step", choices=["all", "check", "renders", "some", "make", "pictures", "heard", "blind", "songs"])
    p.add_argument("--round", default="5", help="a number, or a number and a letter (7b)")
    p.add_argument("--key", default="", help="name of the key's folder under work/arms_key (else sound_final<round>)")
    p.add_argument("--snap", default="final5")
    p.add_argument("--blind", default="snd8")
    p.add_argument("--ids", default="")
    p.add_argument("--no-heard", action="store_true")
    p.add_argument("--hours", type=float, default=4.0)
    a = p.parse_args()
    D = dirs(a)
    if a.step == "some":
        return render_some(a, D, a.ids.split(","))
    if a.step == "all":
        check(a, D)
        renders(a, D)
        make(a, D)
        gate("ten pairs again, which songs", [PY, "-I", Path(__file__).resolve(), "songs"] + again(a))
        pictures(a, D)
        if not a.no_heard:
            heard(a, D)
        blind(a, D)
        print("all done", flush=True)
        return
    {"check": check, "renders": renders, "make": make, "pictures": pictures, "heard": heard, "blind": blind, "songs": songs}[a.step](a, D)


if __name__ == "__main__":
    main()
