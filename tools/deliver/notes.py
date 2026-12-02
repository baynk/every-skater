#!/usr/bin/env python3
"""What is still to be filled in: every note [MAIN: FILES: what] of the facts, and what "waits" lists, under the file its number is in, with whether that file is there and how it begins.

  python3 tools/deliver/notes.py [deliver/facts.json] [--lines 3]        ends with the number of notes; --self: its own test
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def notes(facts):
    """[(where in the facts, files, what)]"""
    out = []

    def walk(x, where):
        if isinstance(x, str):
            for m in re.finditer(r"\[MAIN: ?([^\]]*)\]", x):
                head, _, what = m.group(1).partition(": ")
                fs = [w for w in re.split(r"[ ,]+", head) if "/" in w or re.search(r"\.(txt|json|md)$", w)]
                out.append((where, fs, what if fs else m.group(1)))
        elif isinstance(x, dict):
            for k, v in x.items():
                walk(v, "%s.%s" % (where, k) if where else k)
        elif isinstance(x, list):
            for i, v in enumerate(x):
                walk(v, "%s[%d]" % (where, i))
    walk({k: v for k, v in facts.items() if k not in ("about", "order", "waits")}, "")
    return out + [(w["where"], w["files"], w["what"]) for w in facts.get("waits", [])]


def whole(fs):
    """Short names take the folder of the one before: rounds/05/fps/run_1.json, run_2.json."""
    out, at = [], ""
    for f in fs:
        if f.startswith(("rounds/", "deliver/", "research/", "tools/")):
            at = f.rsplit("/", 1)[0] if re.search(r"\.\w+$", f) else f
            out.append(f)
        else:
            out.append(at + "/" + f)
    return out


def self_test():
    f = {"about": "[MAIN: x]", "goal": [{"text": "a [MAIN: rounds/05/fps/run_1.json, run_2.json: fps] b [MAIN: the freeze]"}], "name": "[MAIN: rounds/05/what.txt: the time and the commit]"}
    n = notes(f)
    assert n == [("goal[0].text", ["rounds/05/fps/run_1.json", "run_2.json"], "fps"), ("goal[0].text", [], "the freeze"), ("name", ["rounds/05/what.txt"], "the time and the commit")], n
    assert notes({"waits": [{"where": "goal[0]", "files": ["rounds/05/a.json"], "what": "x"}]}) == [("goal[0]", ["rounds/05/a.json"], "x")]
    assert whole(n[0][1]) == ["rounds/05/fps/run_1.json", "rounds/05/fps/run_2.json"]
    assert whole(["rounds/05/cam_lost", "a.txt"]) == ["rounds/05/cam_lost", "rounds/05/cam_lost/a.txt"]
    print("ok")


if __name__ == "__main__":
    a = sys.argv[1:]
    if "--self" in a:
        self_test()
        sys.exit(0)
    k = int(a.pop(a.index("--lines") + 1)) if "--lines" in a else 3
    a = [x for x in a if not x.startswith("--")]
    n = notes(json.loads((ROOT / (a[0] if a else "deliver/facts.json")).read_text(encoding="utf-8")))
    for where, fs, what in n:
        print("%s\n    %s" % (where, what))
        for f in whole(fs):
            p = ROOT / f
            print("    %s %s" % ("there:  " if p.exists() else "to come:", f))
            if p.is_file() and p.suffix in (".txt", ".md") and k:
                for l in [l for l in p.read_text(encoding="utf-8", errors="replace").splitlines() if l.strip()][:k]:
                    print("        | " + l[:170])
    print("%d notes" % len(n))
