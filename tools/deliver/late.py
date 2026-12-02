#!/usr/bin/env python3
"""What comes last for the page of a round (the windows, the clone, the suite, the runs, the player, the pairs, the sound, the measurements), put into deliver/facts.json as soon as its file is there; what is not there stays as it is said ("waits"). It may be run again.

  python3 tools/deliver/late.py                    then credits.py, page.py, instructions.py, the tests and look.py (rounds/06/EVIDENCE.md, last block)
  python3 tools/deliver/late.py --self             the same on results of earlier rounds, in a folder of its own

What it fills, for the round of the zip in the facts: the first start, the frame rate, goals 1, 4 and 5, what is measured beside the games, the sound and the pairs (set 2), and the sentence about them at the end of the round's own text.
What it does not: the states of goals 2, 3 and 6, what a critic or a player says (to be read by a person: rounds/NN/last_critic/verdict.md, rounds/NN/player/verdict.md), and random play. "waits" tells them.
It sets goal 1 to met only when whole runs and starts are there and every one of them was clean (and the clone's steps, when there is one); goal 4 when the first line was paid within ten minutes; goal 5 when all sets of ten are as they have to be. rounds/NN/EVIDENCE.md has to say the same (tools/deliver/test_evidence.py).
(As it was for round 5: git show 3346aa52:tools/deliver/late.py.)
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + "/"
WORDS = "zero one two three four five six seven eight nine ten eleven twelve".split()
PENDING = "f884a0f6"     # the commit of the facts as they stood before anything late was there (for the test)
NO_GAMES_YET = " Whether it is enough is not shown yet:"


def num(n):
    return WORDS[n] if 0 <= n < len(WORDS) else "{:,}".format(n)


def late(p, d):
    base = "rounds/%s/" % re.search(r"rounds/(\w+)/", d["game"]["zip"]).group(1)
    g, B, last = d["game"], d["behind"], d["rounds"][-1]

    def add(x, f):
        x["from"] = x["from"] if isinstance(x["from"], list) else [x["from"]]
        if f not in x["from"]:
            x["from"] = x["from"] + [f]

    def there(q):
        return os.path.exists(p + base + q)

    def text_of(q):
        return open(p + base + q, errors="replace").read()

    def done(*where):
        d["waits"] = [dict(w, files=[f for f in w["files"] if not any(f == base + x for x in where)]) for w in d["waits"]]

    def at(*starts):
        return next(i for i, b in enumerate(B) if b["text"].startswith(starts))

    # the frame rate, the first start
    measured, timed = False, False
    if there("fps/run_1.json") and there("fps/run_2.json"):
        a, b = (json.load(open(p + base + "fps/run_%d.json" % i)) for i in (1, 2))
        x, y = a["run"], b["run"]
        ok = a.get("evidence") and b.get("evidence")
        g["needs"]["text"][1] = {"text": "It is made to run at 60 pictures a second and more. On the MacBook Pro with an M3 Pro two whole runs of this build in full screen had %.1f and %.1f pictures a second: half of them took %.1f ms or less, 99 of 100 no more than %.1f ms, the longest %.1f ms.%s" % (
            x["fps"], y["fps"], max(x["median_ms"], y["median_ms"]), max(x["p99_ms"], y["p99_ms"]), max(x["worst_ms"], y["worst_ms"]), "" if ok else " (Other work on the Mac was going on, so it is no evidence.)"), "from": [base + "fps/run_1.json", base + "fps/run_2.json"]}
        measured = True
        done("fps/run_1.json", "fps/run_2.json")
    if there("first/summary.txt"):
        s = text_of("first/summary.txt")

        def secs(name):
            m = re.search(r"(?m)^%s:.*\n\s+([\d.]+) s  boot\n\s+([\d.]+) s  title\n\s+([\d.]+) s  the place" % name, s)
            return (round(float(m.group(2))), round(float(m.group(3)))) if m else None
        q, w, z = secs("q1"), secs("wa"), secs("wb")
        if q and w and z:
            g["steps"][2] = {"text": "The first start takes longer than the later ones, because the graphics card gets the game ready once. The line at the bottom stands still for part of that time; the game has not hung. On a Mac that has never seen it, the title came after %d seconds and the place after %d; on one that knows its pictures %d and %d, the second start %d and %d." % (q + w + z), "from": [base + "first/summary.txt"]}
            timed = True
            done("first/summary.txt")
    k = at("The frame rate", "The first start")
    if measured or timed:
        B[k] = {"text": "The frame rate and the first start were measured on one Mac only, a MacBook Pro with an M3 Pro." if measured and timed else "The frame rate was measured on one Mac only, a MacBook Pro with an M3 Pro; the first start of this build was not timed." if measured else "The first start was timed on one Mac only, a MacBook Pro with an M3 Pro; the frame rate of this build was not measured.",
                "from": base + "fps/run_1.json" if measured else base + "first/summary.txt", "plain": True}

    # goal 1: starts, whole runs, clone, suite
    G0 = d["goal"][0]
    have, lack, good, frm = [], [], True, []
    if there("whole_run/whole_run.json"):
        w = json.load(open(p + base + "whole_run/whole_run.json"))
        n, c = len(w["times"]), sum(x["clean"] for x in w["times"])
        runs = sum(len([s for s in x["runs"] if s >= 110]) for x in w["times"])
        have.append("the zip was unpacked %d times and opened by Launch Services, as a double click does, and key events played %d whole runs to their result pages in its window with its sound: %d of %d times with no error and no crash report" % (n, runs, c, n))
        good &= c == n
        frm.append(base + "whole_run/whole_run.json")
        done("whole_run/whole_run.json")
    else:
        lack.append("whole runs from the opened zip")
    if there("start_quit/start_quit.json"):
        w = json.load(open(p + base + "start_quit/start_quit.json"))
        have.append("of %d starts and exits %d were clean" % (len(w["starts"]), len(w["starts"]) - w["bad"]))
        good &= w["bad"] == 0
        frm.append(base + "start_quit/start_quit.json")
        done("start_quit/start_quit.json")
    else:
        lack.append("ten starts and exits")
    if there("clean_clone/report.txt"):
        s = text_of("clean_clone/report.txt")
        steps = [l for l in s.splitlines() if re.match(r"\w+ +exit \d", l) and not l.startswith("evidence")]
        bad_ = [l.split()[0] for l in steps if " exit 0" not in l]
        have.append("a fresh clone of the repository gets its big files, imports, plays its replay and tests and runs" if not bad_ else "in a fresh clone these steps failed: " + ", ".join(bad_))
        good &= not bad_
        frm.append(base + "clean_clone/report.txt")
        done("clean_clone/report.txt")
    else:
        lack.append("a fresh clone of this state")
    suite = ""
    if there("suite/total.txt"):
        m = re.search(r"tests (\d+), failed (\d+).*?script errors (\d+)", text_of("suite/total.txt"))
        if m:
            t, f, e = (int(x) for x in m.groups())
            suite = "{:,} tests of the frozen game, {} red, told by name, {}.".format(t, f, "no error of a script" if e == 0 else "%d errors of scripts" % e)
            frm.append(base + "suite/total.txt")
            done("suite/total.txt")
            # its own lines say which are red: a list in behind (the first line's number)
            red = re.findall(r"(?m)^  red: (\S+)", text_of("suite/total.txt"))
            i = at("Red in the suite", "Which of the suite's tests")
            names = {"t107_flip_legs": "the legs in a flip", "t26_falls": "falls in the lab", "t26l_legs": "legs on foot", "t26p_places": "falls in the places", "t26t_slams": "slams", "t26u_back": "the legs as he steps on to his board", "t43_ledges": "the ends that run out", "t62_filmer": "the camera round a column and at a drop-in", "t55_grind_cam": "a touch of an edge that turns the picture"}
            by = {}
            for r in red:
                by[r.split(":")[0].replace(".gd", "")] = by.get(r.split(":")[0].replace(".gd", ""), 0) + 1
            B[i] = {"text": "Red in the suite of the frozen game, %d of %s: %s." % (f, "{:,}".format(t), "; ".join("%s%s" % (names.get(k, k), " (%d tests)" % v if v > 1 else "") for k, v in by.items())), "from": [base + "suite/total.txt", "rounds/04/limits/put_back.md"]}
    if have or suite:
        ten = sum(int(m.group(1)) for q in ("ten_runs/keys", "ten_runs/pad", "ten_runs_off/keys", "ten_runs_off/pad") if there(q + "/report.txt") for m in re.finditer(r"(?m)^(\d+) full runs", text_of(q + "/report.txt")))
        runs = " {} whole runs of the app through its menus without a picture, no error in a log.".format("{:,}".format(ten)) if ten else ""
        G0["text"] = (("From the app itself: " + "; ".join(have) + ". ") if have else "") + (suite + runs).strip() + (" Not shown: %s." % ", ".join(lack) if lack else "")
        G0["from"] = frm
        if not any("whole runs" in x or "ten starts" in x for x in lack):
            G0["state"] = "met" if good else "not met"

    # goal 4: the first line of the player and the critic
    G3 = d["goal"][3]
    if there("player/count.txt"):
        def line(q):
            s = text_of(q)
            m = re.search(r"first paid between frame \d+ and frame \d+, (\d+):(\d\d) after it began \((\d+) points, (\d+) obstacles, (\d+) tricks\); (\d+) such lines in all", s)
            b = re.search(r"best line: (\d+) points, (\d+) obstacles, (\d+) tricks", s)
            return ((int(m.group(1)) * 60 + int(m.group(2)), int(m.group(3)), int(m.group(4)), int(m.group(5)), int(m.group(6))) if m else None, (int(b.group(1)), int(b.group(2))) if b else None)
        a, b = line("player/count.txt")
        c = line("last_critic/count.txt")[0] if there("last_critic/count.txt") else None
        if a:
            G3["text"] = "First paid %d seconds after its first run began: %s points, %s tricks over %s obstacles; %s such lines in ten minutes%s.%s They are agents that were given nothing but the screen: the game stands still while they look." % (
                a[0], "{:,}".format(a[1]), num(a[3]), num(a[2]), num(a[4]), ", the best %s points over %s obstacles" % ("{:,}".format(b[0]), num(b[1])) if b else "", " (The critic who played too: %d seconds.)" % c[0] if c else "")
            G3["state"] = "met" if a[0] <= 600 and a[2] >= 3 and a[3] >= 5 else "not met"
        else:
            G3["text"] = "No line of five tricks over three obstacles was paid."
            G3["state"] = "not met"
        G3["from"] = [base + "player/count.txt", base + "player/verdict.md"] + ([base + "last_critic/count.txt"] if c else [])
        G3.pop("plain", None)
        done("player/count.txt", "last_critic/count.txt")

    # goal 5: the ten runs
    G4 = d["goal"][4]
    sets = {q: re.search(r"VERDICT: (\d+) of (\d+) as they have to be", text_of(q + "/report.txt")) for q in ("ten_runs/keys", "ten_runs/pad", "ten_runs_off/keys", "ten_runs_off/pad", "ten_runs/window") if there(q + "/report.txt")}
    if sets and not (d["goal"][4]["state"] == "not shown yet" and len(sets) < 4):
        four = [q for q in sets if q != "ten_runs/window"]
        all_ok = len(four) == 4 and all(sets[q] and sets[q].group(1) == sets[q].group(2) == "10" for q in four)
        w = sets.get("ten_runs/window")
        G4["text"] = "Four sets of ten runs in the exported app, every two on different lines, menus with keys and with the pad, the game's help as it comes and off: %s, as they were planned to the last point, with no fall and no error. Three of the first ten are skated with real key events from the title to the results. They are played without a picture and without sound%s." % (
            "10 of 10 in each" if all_ok else ", ".join("%s: %s" % (q, "%s of %s" % sets[q].groups() if sets[q] else "no verdict") for q in four), "; two of the ten again in the app's own window: %s of %s as they have to be" % w.groups() if w else "; none has been seen in the app")
        G4["from"] = [base + q + "/report.txt" for q in four] + ([base + "ten_runs/window/report.txt"] if w else [])
        G4["state"] = "met" if all_ok and (not w or w.group(1) == w.group(2)) else "not met"
        G4.pop("plain", None)
        done(*[q + "/report.txt" for q in sets])

    # what judges saw and measured: goal 6, the round's text
    parts, files = [], []
    if there("pairs/panel_count.txt"):
        m = re.search(r"\{'movement': '([^']+)', 'looks': '([^']+)'\}", text_of("pairs/panel_count.txt"))
        if m:
            parts.append("Three judges who are given nothing of this project, the ten pairs of set 2: looks %s; movement %s" % (m.group(2), m.group(1)))
            files.append(base + "pairs/panel_count.txt")
            done("pairs/panel_count.txt")
            k = at("The pairs cover")
            B[k]["text"] = re.sub(r" Of this app only set 2, the stretches a second critic picked, is to be shown again: it is not shown yet\.| Set 2 again with this app: looks [^.]*\.", " Set 2 again with this app: looks %s; movement %s (in round 5 looks ours 30, theirs 0, equal 0; movement ours 12, theirs 16, equal 2)." % (m.group(2), m.group(1)), B[k]["text"])
            add(B[k], base + "pairs/panel_count.txt")
            k = at("Movement")
            B[k]["text"] = B[k]["text"].replace("Movement of this app has not been judged beside the other games yet (round 5's set 2: ours 12, theirs 16, equal 2).", "Movement of this app, judged beside the other games: %s (round 5's set 2: ours 12, theirs 16, equal 2)." % m.group(1))
            add(B[k], base + "pairs/panel_count.txt")
    if there("sound_final/count.txt"):
        s = text_of("sound_final/count.txt")
        m = {k: re.search(k + r" \{'ours': (\d+), 'theirs': (\d+)\}", s) for k in ("better", "more_like_real_skating", "more_like_finished_video")}
        if all(m.values()):
            parts.append("sound, three others, ten pairs: ours %s, theirs %s (like real skating %s:%s, like a finished video %s:%s)" % (m["better"].groups() + m["more_like_real_skating"].groups() + m["more_like_finished_video"].groups()))
            files.append(base + "sound_final/count.txt")
            done("sound_final/count.txt")
    if there("measured/compare_all.txt"):
        m = re.search(r"Ryan's rule: (\d+) met, (\d+) not met, (\d+) not asked", text_of("measured/compare_all.txt"))
        if m:
            parts.append("measured: of %d numbers %s match real skating or beat the games, %s do neither, %s are not asked" % ((sum(int(x) for x in m.groups()),) + m.groups()))
            files.append(base + "measured/compare_all.txt")
            done("measured/compare_all.txt")
            k = at("Beside the games and beside real skating")
            B[k]["text"] = "Beside the games and beside real skating, measured on this app: of %d numbers %s match real skating or beat the games, %s do neither, and for %s neither way is better and nobody real was measured." % ((sum(int(x) for x in m.groups()),) + m.groups())
            B[k].pop("plain", None)
            B[k]["from"] = [base + "measured/compare_all.txt", base + "measured/compare_all.md"]
    # (a person sets goal 6 and the end of the round's text, with what a critic says: once its state is set, or the entry says "hand", nothing is put over it)
    if parts and d["goal"][5]["state"] == "not shown yet" and not d["goal"][5].get("hand"):
        G5 = d["goal"][5]
        G5["text"] = ". ".join(x[0].upper() + x[1:] for x in parts) + "." + (" To come: " + ", ".join(x for x, f in (("the pairs", "pairs/panel_count.txt"), ("the sound panel", "sound_final/count.txt"), ("the numbers measured", "measured/compare_all.txt")) if not there(f)) + "." if not all(there(f) for f in ("pairs/panel_count.txt", "sound_final/count.txt", "measured/compare_all.txt")) else "") + (" The last critic: to come." if not there("last_critic/verdict.md") else "")
        G5["from"] = files + [base + "last_critic/verdict.md"] if there("last_critic/verdict.md") else files
        G5.pop("plain", None)
        # the state stays as it is: a person sets it (what the last critic said counts as well)
        end = " " + ". ".join(x[0].upper() + x[1:] for x in parts) + "."
        last["text"] = re.split(re.escape(NO_GAMES_YET), last["text"])[0].rstrip()
        last["text"] = re.sub(r" Three judges who are given nothing of this project, the ten pairs.*$", "", last["text"]) + end
        for f in files:
            add(last, f)
    d["waits"] = [w for w in d["waits"] if w["files"]]


def self_test():
    d = json.loads(subprocess.run(["git", "-C", ROOT, "show", "%s:deliver/facts.json" % PENDING], capture_output=True, text=True, check=True).stdout)
    before = json.dumps(d)
    with tempfile.TemporaryDirectory() as t:
        t += "/"
        same = json.loads(before)
        late(t, same)
        assert json.dumps(same) == before, "nothing there, nothing changed"
        b = t + "rounds/06/"
        for a in ("fps", "first", "whole_run"):
            shutil.copytree(ROOT + "rounds/03/" + a, b + a)
        for src, dst in (("rounds/03/start_quit.json", "start_quit/start_quit.json"), ("rounds/04/clean_clone_2/report.txt", "clean_clone/report.txt"), ("rounds/05/suite/total.txt", "suite/total.txt"),
                         ("rounds/05/ten_runs/keys/report.txt", "ten_runs/keys/report.txt"), ("rounds/05/ten_runs/pad/report.txt", "ten_runs/pad/report.txt"), ("rounds/05/ten_runs_off/keys/report.txt", "ten_runs_off/keys/report.txt"), ("rounds/05/ten_runs_off/pad/report.txt", "ten_runs_off/pad/report.txt"), ("rounds/05/ten_runs/window/report.txt", "ten_runs/window/report.txt"),
                         ("rounds/05/player/count.txt", "player/count.txt"), ("rounds/05/last_critic/count.txt", "last_critic/count.txt"),
                         ("rounds/05/pairs/panel_count.txt", "pairs/panel_count.txt"), ("rounds/05/sound_final/count.txt", "sound_final/count.txt"), ("rounds/05/measured/compare_all.txt", "measured/compare_all.txt")):
            os.makedirs(os.path.dirname(b + dst), exist_ok=True)
            shutil.copy(ROOT + src, b + dst)
        late(t, d)
        s = json.dumps(d, ensure_ascii=False)
        for w in ("96.0 and 96.2 pictures a second", "of 10 starts and exits 10 were clean", "a fresh clone of the repository gets", "1,336 tests of the frozen game, 17 red, told by name, no error of a script", "40 whole runs of the app through its menus",
                  "First paid 25 seconds after its first run began: 2,832 points, six tricks over three obstacles; eight such lines in ten minutes, the best 19,859 points over seven obstacles. (The critic who played too: 22 seconds.)",
                  "10 of 10 in each, as they were planned", "two of the ten again in the app's own window: 2 of 2",
                  "looks ours 30, theirs 0, equal 0; movement ours 12, theirs 16, equal 2", "ound, three others, ten pairs: ours 28, theirs 2 (like real skating 28:2, like a finished video 25:5)",
                  "measured on this app: of 127 numbers 77 match real skating or beat the games, 17 do neither, and for 33 neither way", "of 127 numbers 77 match real skating or beat the games, 17 do neither", "Set 2 again with this app: looks ours 30", "Movement of this app, judged beside the other games: ours 12"):
            assert w in s, w
        for w in ("has not been timed", "has not been measured yet", "Whether it is enough is not shown yet", "Movement of this app has not been judged"):
            assert w not in s, w
        assert d["goal"][0]["state"] == "met" and d["goal"][3]["state"] == "met" and d["goal"][4]["state"] == "met" and d["goal"][5]["state"] == "not shown yet"
        again = json.loads(json.dumps(d))
        late(t, again)
        assert again == d, "run again: the same"
        # one start that was not clean
        w = json.load(open(b + "start_quit/start_quit.json"))
        w["bad"] = 1
        json.dump(w, open(b + "start_quit/start_quit.json", "w"))
        late(t, d)
        assert d["goal"][0]["state"] == "not met" and "of 10 starts and exits 9 were clean" in d["goal"][0]["text"]
        # a run that did not come as planned
        r = open(b + "ten_runs/pad/report.txt").read().replace("VERDICT: 10 of 10", "VERDICT: 9 of 10")
        open(b + "ten_runs/pad/report.txt", "w").write(r)
        late(t, d)
        assert d["goal"][4]["state"] == "not met" and "ten_runs/pad: 9 of 10" in d["goal"][4]["text"]
        # nobody found the line
        open(b + "player/count.txt", "w").write("FIVE TRICKS OVER THREE OBSTACLES IN ONE LINE: none\n")
        late(t, d)
        assert d["goal"][3]["state"] == "not met"
        # a load that was too high is no evidence
        f = json.load(open(b + "fps/run_1.json"))
        f["evidence"] = False
        json.dump(f, open(b + "fps/run_1.json", "w"))
        late(t, d)
        assert "it is no evidence" in d["game"]["needs"]["text"][1]["text"]
        # whole runs alone decide nothing
        os.remove(b + "start_quit/start_quit.json")
        e = json.loads(before)
        late(t, e)
        assert e["goal"][0]["state"] == "not shown yet" and "Not shown: ten starts" in e["goal"][0]["text"]
        # the suite alone: what is still to come is said
        only = t + "only/"
        os.makedirs(only + "rounds/06/suite")
        shutil.copy(ROOT + "rounds/05/suite/total.txt", only + "rounds/06/suite/total.txt")
        e = json.loads(before)
        late(only, e)
        assert e["goal"][0]["state"] == "not shown yet" and e["goal"][0]["text"] == "1,336 tests of the frozen game, 17 red, told by name, no error of a script. Not shown: whole runs from the opened zip, ten starts and exits, a fresh clone of this state.", e["goal"][0]["text"]
        assert any(b["text"].startswith("Red in the suite of the frozen game, 17 of 1,336: the legs in a flip; falls in the lab (9 tests); legs on foot (2 tests)") for b in e["behind"])
        # with the sound and the measurements missing the rest still goes in, and it is said what is to come
        for q in ("sound_final/count.txt", "measured/compare_all.txt"):
            os.remove(b + q)
        e = json.loads(before)
        late(t, e)
        assert "To come: the sound panel, the numbers measured." in e["goal"][5]["text"] and "looks ours 30" in e["goal"][5]["text"]
    print("ok")


if __name__ == "__main__":
    if "--self" in sys.argv:
        self_test()
        sys.exit(0)
    d = json.load(open(ROOT + "deliver/facts.json", encoding="utf-8"))
    late(ROOT, d)
    with open(ROOT + "deliver/facts.json", "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
    print("goal 1: %s; still to come: %s" % (d["goal"][0]["state"], ", ".join(x for w in d["waits"] for x in w["files"]) or "nothing"))
