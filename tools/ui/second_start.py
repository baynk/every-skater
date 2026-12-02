"""Is everything that is shown still there after quitting and starting again? Real starts, one after another, with a home of their own.

  .venv/bin/python tools/ui/second_start.py COPY OUT.json --tape TAPE.json [--work DIR]

COPY: a copy of the game (work/snap/NAME); TAPE: a run that is played in the first start. What is done there, and how it is looked at: tests/second_start.gd.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def start(copy, home, do, out, tape):
    cmd = ["nice", "-n", "15", "timeout", "900", "godot", "--headless", "--fixed-fps", "60", "--path", copy, "-s", "res://tests/second_start.gd", "--", "--do", do, "--out", out]
    if tape:
        cmd += ["--played", tape]
    r = subprocess.run(cmd, env=dict(os.environ, HOME=home), stdin=subprocess.DEVNULL, capture_output=True, text=True)
    said = [x for x in (r.stdout + r.stderr).split("\n") if "ERROR" in x]
    d = json.load(open(out))
    d["code"], d["errors"] = r.returncode, said[:6]
    return d


def differ(a, b, at=""):
    """Where the two are not the same."""
    if isinstance(a, dict) and isinstance(b, dict):
        o = []
        for k in sorted(set(a) | set(b)):
            o += differ(a.get(k), b.get(k), at + "/" + str(k))
        return o
    if isinstance(a, list) and isinstance(b, list) and len(a) == len(b):
        o = []
        for i, (x, y) in enumerate(zip(a, b)):
            o += differ(x, y, at + "/%d" % i)
        return o
    return [] if a == b else ["%s: %s, and now %s" % (at, json.dumps(a)[:160], json.dumps(b)[:160])]


def files(home):
    o = []
    for d, _, fs in os.walk(home):
        o += [os.path.relpath(os.path.join(d, f), home) for f in fs if f.endswith((".json", ".new"))]
    return sorted(x for x in o if "app_userdata" in x or "Tailrace" in x)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--tape", required=True)
    a.add_argument("--work", default=os.path.join(ROOT, "work/ui/second"))
    o = a.parse_args()
    # (the game is in another folder than we are)
    o.work = os.path.abspath(o.work)
    shutil.rmtree(o.work, ignore_errors=True)
    home = os.path.join(o.work, "home")
    os.makedirs(home)
    one = lambda name, do: start(os.path.abspath(o.copy), home, do, os.path.join(o.work, name + ".json"), os.path.abspath(o.tape) if do == "hour" else "")
    first = one("first", "hour")
    second = one("second", "look")
    faults = ["second start: " + x for x in differ(first["shown"], second["shown"]) + differ(first["records"], second["records"], "records")]
    before = json.load(open([os.path.join(home, f) for f in files(home) if f.endswith("scores.json")][0]))
    crash = one("crash", "crash")
    third = one("third", "look")
    if crash["code"] == 0:
        faults.append("(it was to be stopped in the middle of practice)")
    spots = lambda d: set(d["records"]["scores"]["spots"])
    if not spots(crash) <= spots(third):
        faults.append("stopped in the middle of practice: obstacles that were shown are gone: %s" % sorted(spots(crash) - spots(third)))
    cleared = one("clear", "clear")
    fourth = one("fourth", "look")
    faults += ["after clearing: " + x for x in differ(cleared["shown"], fourth["shown"]) + differ(cleared["records"], fourth["records"], "records")]
    s = fourth["records"]["scores"]
    for k in ("best", "best_line", "gaps", "spots", "goals", "zones", "starts"):
        if s[k]:
            faults.append("cleared, and there is still %s: %s" % (k, s[k]))
    if fourth["records"]["settings"] != third["records"]["settings"]:
        faults.append("clearing has changed a setting")
    # a file that was cut off in the middle, and one with nonsense in it
    for name, text in (("scores.json", json.dumps(before)[:200]), ("settings.json", '{"music": "loud", "keys": 3, "camera"')):
        p = [os.path.join(home, f) for f in files(home) if f.endswith(name)][0]
        with open(p, "w") as f:
            f.write(text)
    fifth = one("fifth", "look")
    for n, d in (("first", first), ("second", second), ("third", third), ("clear", cleared), ("fourth", fourth), ("fifth", fifth)):
        if d["code"] != 0 or d["errors"]:
            faults.append("%s: left with %d, said %s" % (n, d["code"], d["errors"]))
    r = {"faults": faults, "run": first.get("run"), "files": files(home), "pages": sorted(first["shown"]),
         "kept": {k: (len(v) if isinstance(v, dict) else v) for k, v in second["records"]["scores"].items()}, "settings": second["records"]["settings"], "goals": second["records"]["goals"]}
    json.dump(r, open(o.out, "w"), indent=1)
    print(json.dumps({k: r[k] for k in ("run", "kept", "goals", "files")}))
    print("%d pages compared, %d faults" % (len(r["pages"]), len(faults)))
    for f in faults[:40]:
        print("  " + f)
    shutil.rmtree(home, ignore_errors=True)
    sys.exit(1 if faults else 0)


if __name__ == "__main__":
    main()
