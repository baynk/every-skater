"""The window is closed in every state of the game (game/tests/quit_test.gd): does it leave with code 0, without a word in the log, with
scores and settings kept?

  python3 tools/ui/quit_states.py PATH/TO/game OUT.json [--stage lot] [--states a,b] [--drawn: on the GPU, without a window]

Every start gets a home of its own for scores and settings, so nobody's are touched. "ms" is from the request to
the end of the scene tree, on the clock, "gone_ms" to the end of the program: a busy Mac makes them longer, so the load stands beside them;
"pictures" (gone through), "drawn" and "made" (pipelines) do not depend on it.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gpu  # noqa: E402
STATES = re.search(r"const STATES := \[(.*?)\]", open(os.path.join(ROOT, "game/tests/quit_test.gd") if os.path.exists(os.path.join(ROOT, "game/tests/quit_test.gd")) else os.path.join(os.path.abspath(sys.argv[1]), "tests/quit_test.gd")).read(), re.S).group(1)
STATES = re.findall(r'"(\w+)"', STATES)
KEPT = {"best": 12345, "best_line": 4321, "gaps": {"Headwall Drop": 2}, "spots": {"77": 1}, "runs": 4, "goals": {"plaza_rail": True}, "zones": {"Forebay": 999}}
SET = {"music": 5, "lens": 70, "window": "Window", "sway": "Steady"}
# (the engine's, of every program that has had a reflection probe: tools/ui/probe_leak.gd. It stands in the results and is not counted)
ENGINES = 'WARNING: 7 RIDs of type "Texture" were leaked.'
BAD = re.compile(r"ERROR|WARNING|SCRIPT|Parse|leaked|still in use|QUIT did not|QUIT no ", re.I)


def arg(name, default=""):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def said(log):
    """What it complained of. (Drawn, it runs under the engine's debugger, which first reads out what it thinks of the scripts' style, as
    "WARNING: ... / at: GDScript::reload (res://...)": that is said at every start and has nothing to do with leaving.)"""
    out, lines = [], log.splitlines()
    for i, l in enumerate(lines):
        style = "GDScript::reload" in l or (l.lstrip().startswith("WARNING") and i + 1 < len(lines) and "GDScript::reload" in lines[i + 1])
        frame = l.lstrip().startswith("GDScript backtrace")
        if BAD.search(l) and not style and not frame and ENGINES not in l:
            out.append(l.strip()[:200])
    return out


def one(game, state, stage, twice, base):
    own = os.path.join(base, state + ("_twice" if twice else ""))
    shutil.rmtree(own, ignore_errors=True)
    data = os.path.join(own, "Library", "Application Support", "Godot", "app_userdata", "Tailrace")
    os.makedirs(data)
    json.dump(KEPT, open(os.path.join(data, "scores.json"), "w"))
    json.dump(SET, open(os.path.join(data, "settings.json"), "w"))
    how = ["--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--resolution", "1280x720"] if "--drawn" in sys.argv else ["--headless"]
    cmd = ["godot"] + how + ["--fixed-fps", "60", "--path", game, "-s", "res://tests/quit_test.gd", "--", "--state=" + state]
    if stage:
        cmd.append("--stage=" + stage)
    if twice:
        cmd.append("--twice=1")
    # (what draws waits for a turn on the graphics card, for each start anew: between two of them somebody else may have it)
    turn = None
    if "--drawn" in sys.argv:
        turn = gpu.take("quit states: " + state, 3600.0)
        if turn is None:
            raise SystemExit("no turn on the graphics card (%s)" % "; ".join(gpu.who()))
    t = time.time()
    asked = None
    try:
        p = subprocess.Popen(cmd, env=dict(os.environ, OWN=own, HOME=own), stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        lines = []
        for b in p.stdout:
            lines.append(b.decode(errors="replace"))
            if asked is None and lines[-1].startswith("QUIT asked"):
                asked = time.time()
        code, log = p.wait(), "".join(lines)
    finally:
        if turn:
            turn.give()
    row = {"state": state, "twice": twice, "code": code, "start_s": round(time.time() - t, 1), "said": said(log)[:6], "engine": log.count(ENGINES)}
    m = re.search(r"QUIT left \S+ after (\d+) ms and (\d+) pictures, (\d+) drawn, (\d+) made", log)
    for i, k in enumerate(["ms", "pictures", "drawn", "made"]):
        row[k] = int(m.group(i + 1)) if m else None
    # (to the end of the program itself, as it is seen from outside)
    row["gone_ms"] = int((time.time() - asked) * 1000) if asked else None
    row["asked"] = bool(re.search(r"QUIT asked in", log))
    lost = []
    if state == "loading_first" and re.search(r"QUIT left .*with a place", log):
        lost.append("it went on loading after it was told to leave")
    # (the loading screen itself may need a handful, 1 to 5 were seen; the place needs some 400)
    if row["made"] is None or row["made"] > 12:
        lost.append("it went on drawing the place after it was told to leave: %s pipelines were made" % row["made"])
    try:
        sc = json.load(open(os.path.join(data, "scores.json")))
        st = json.load(open(os.path.join(data, "settings.json")))
        if int(sc.get("best", 0)) < KEPT["best"]:
            lost.append("best %s" % sc.get("best"))
        for k in ["gaps", "spots", "goals"]:
            lost += ["%s %s" % (k, x) for x in KEPT[k] if x not in sc.get(k, {})]
        if int(sc.get("best_line", 0)) < KEPT["best_line"]:
            lost.append("best line")
        want = dict(SET, music=4) if state == "settings_changed" else SET
        lost += ["%s is %s" % (k, st.get(k)) for k in want if st.get(k) != want[k]]
        # what was skated over in the run that was closed stays ticked off
        if state in ("run", "air", "grind", "fall", "getting_up", "pause", "settings", "place", "replay", "result"):
            lost += ["obstacle %s of this run" % g for g in ("1", "3") if g not in sc.get("spots", {})]
    except (OSError, ValueError) as e:
        lost.append("files: %s" % e)
    row["lost"] = lost
    row["ok"] = code == 0 and not row["said"] and not lost and row["asked"]
    shutil.rmtree(own, ignore_errors=True)
    return row


def main():
    game, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    stage = arg("--stage")
    states = arg("--states").split(",") if arg("--states") else STATES
    base = os.path.join(ROOT, "work", "ui", "quit")
    rows = []
    for s in states:
        for twice in ([False, True] if s in ("title", "run", "loading") else [False]):
            rows.append(one(game, s, stage, twice, base))
            print(json.dumps(rows[-1]), flush=True)
    res = {"game": os.path.relpath(game, ROOT), "stage": stage or "level", "when": time.strftime("%Y-%m-%d %H:%M"), "load": os.getloadavg(), "bad": sum(not r["ok"] for r in rows), "rows": rows}
    json.dump(res, open(out, "w"), indent=1)
    print("%d of %d left as they should" % (len(rows) - res["bad"], len(rows)))
    return 1 if res["bad"] else 0


sys.exit(main())
