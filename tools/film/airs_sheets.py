#!/usr/bin/env python3
"""Airs of saved runs from the game's own camera, two states of the body under each other, for judges who are not told which is which.

    airs_sheets.py take GAME OUTDIR PORT TAPE.json T0:T[:NAME] ...         draws the pictures of these airs (the tape runs forward once); 12 a second, from 0.5 s before the lip to 0.45 s after the wheels
    airs_sheets.py sheets LIST.json                                       cuts them out round him and lays two states under each other as rows A and B, shuffled for every sheet

LIST.json: {"old": DIR, "new": DIR, "joints": DIR of game/tests/tape_airs.gd, "out": DIR, "key": FILE, "airs": [{"tape": NAME, "t0": s, "T": s, "name": word}], "seed": n}
"""
import json
import os
import random
import signal
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BEFORE, AFTER, EVERY = 30, 27, 5                 # pictures of 1/60 s
W, COLS = 1280, 6


def shots(T):
    n = BEFORE + int(round(T * 60.0)) + AFTER
    return n - n % EVERY


def take(game, out, port, tape, airs):
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    os.makedirs(out, exist_ok=True)
    os.environ["PLAY_GAME"] = os.path.abspath(game)
    # (a job that is ended from outside takes its game with it: one stayed on and held the card for eleven minutes)
    started = []
    real = play.subprocess.Popen

    def kept(*x, **y):
        started.append(real(*x, **y))
        return started[-1]

    def end(*_):
        raise SystemExit("ended from outside")

    play.subprocess.Popen = kept
    signal.signal(signal.SIGTERM, end)
    try:
        _take(play, game, out, port, tape, airs)
    finally:
        for p in started:
            for i in range(8):
                if p.poll() is not None:
                    break
                time.sleep(0.25)
            if p.poll() is None:
                p.kill()


def _take(play, game, out, port, tape, airs):
    g = play.launch(["--godot", "--embedded", "--port", str(port), "--size", "1280x720", "--state", "--nosave=1", "--hud=0", "--tape=" + os.path.abspath(tape), "--tape_tail=600"])
    try:
        for i in range(400):
            st = g.cmd(cmd="state").get("state", {})
            if st.get("mode") == "run":
                break
            g.step(1)
        at = int(round((float(json.load(open(tape))["seconds"]) - st["clock"]) * 60.0))
        print("run begins at picture", at)
        for t0, T, name in airs:
            want = int(round(t0 * 60.0)) - BEFORE
            g.cmd(cmd="step", n=want - at, dark=True)
            n = shots(T)
            p = os.path.join(out, name + ".jpg")
            print(json.dumps(g.strip(p, n, EVERY, COLS, W)), flush=True)
            at = want + n
    finally:
        try:
            g.cmd(cmd="quit")
        except Exception:
            pass


def sheets(spec):
    from PIL import Image, ImageDraw
    import numpy as np
    L = json.load(open(spec))
    os.makedirs(L["out"], exist_ok=True)
    rnd = random.Random(L["seed"])
    key = {}
    CW, CH = 216, 262
    for k, a in enumerate(L["airs"]):
        D = json.load(open(os.path.join(L["joints"], a["tape"] + ".json")))
        air = min(D["airs"], key=lambda x: abs(x["t0"] - a["t0"]))
        fr, n0 = air["frames"], air["n0"]
        n = shots(a["T"]) // EVERY
        pics = {w: Image.open(os.path.join(L[w], a["name"] + ".jpg")) for w in ("old", "new")}
        order = ["old", "new"]
        rnd.shuffle(order)
        per = 14
        rows = (n + per - 1) // per
        sh = Image.new("RGB", (per * CW + 24, rows * (2 * CH + 30)), (255, 255, 255))
        dr = ImageDraw.Draw(sh)
        for i in range(n):
            # (picture i is drawn after i * EVERY + 1 steps)
            j = max(0, min(len(fr) - 1, n0 - BEFORE + i * EVERY + L.get("shift", 0)))
            r = fr[j]
            c = [np.array(v, float) for v in r["cam"][:4]]
            v = np.array(r["HIPS"]) + np.array([0, 0.05, 0]) - c[0]
            d = max(-(v @ c[3]), 0.3)
            f = 360.0 / np.tan(np.radians(r["cam"][4]) / 2)
            x, y = 640.0 + v @ c[1] / d * f, 360.0 - v @ c[2] / d * f
            h = max(3.0 / d * f, 150.0)
            w = h * CW / CH
            px, py = (i % COLS) * W, (i // COLS) * 720
            cx, cy = (i % per) * CW + 24, (i // per) * (2 * CH + 30)
            for q, st in enumerate(order):
                x0, y0 = min(max(x - w / 2, 0), 1280 - w), min(max(y - h / 2, 0), 720 - h) if h < 720 else 0
                cell = pics[st].crop((int(px + x0), int(py + y0), int(px + x0 + w), int(py + y0 + h))).resize((CW - 3, CH - 3), Image.LANCZOS)
                sh.paste(cell, (cx, cy + 18 + q * CH))
            dr.text((cx + 4, cy + 3), "%.2f s" % (i * EVERY / 60.0), fill=(0, 0, 0))
        for q in range(rows):
            for j, nm in enumerate("AB"):
                dr.text((6, q * (2 * CH + 30) + 18 + j * CH + CH // 2), nm, fill=(0, 0, 0))
        fn = "%s_%02d.jpg" % (L.get("prefix", "m"), k + 1)
        sh.save(os.path.join(L["out"], fn), quality=88)
        key[fn] = {"A": order[0], "B": order[1], "tape": a["tape"], "t0": a["t0"], "what": a["name"]}
    json.dump(key, open(L["key"], "w"), indent=1)
    print(len(key), "sheets in", L["out"])


if __name__ == "__main__":
    if sys.argv[1] == "take":
        take(sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5], [(float(a.split(":")[0]), float(a.split(":")[1]), a.split(":")[2]) for a in sys.argv[6:]])
    else:
        sheets(sys.argv[2])
