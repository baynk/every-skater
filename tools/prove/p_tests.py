#!/usr/bin/env python3
"""The outputs of the programs' own tests (run_prove_tests.gd, one job each): how many passed, what was red and what came of it when it was run again.
  tools/prove/p_tests.py FOLDER_OR_FILE...     later ones replace earlier ones, test by test; a test that has been red is listed with where and what it was then"""
import glob, os, re, sys

def read(path):
    """[(file:test, "PASS"/"FAIL", first reason)] of one output."""
    got, cur = [], None
    for l in open(path, errors="replace"):
        m = re.match(r"(PASS|FAIL) ([\w.]+:\w+|[\w.]+ does not compile)", l)
        if m:
            cur = [m.group(2), m.group(1), ""]
            got.append(cur)
        elif cur and cur[1] == "FAIL" and l.startswith("     - ") and not cur[2]:
            cur[2] = l[7:].strip()
    return got

def main(args):
    now, was = {}, {}
    for a in args:
        for f in sorted(glob.glob(os.path.join(a, "*.txt")) if os.path.isdir(a) else [a]):
            for name, res, why in read(f):
                if res == "FAIL":
                    was.setdefault(name, []).append((a, why))
                now[name] = (res, f)
    ok = sum(1 for r, _ in now.values() if r == "PASS")
    print("%d tests, %d passed, %d red" % (len(now), ok, len(now) - ok))
    for name, w in sorted(was.items()):
        print("%-8s %s" % (now[name][0] if name in now else "", name))
        for a, why in w:
            print("         red in %s: %s" % (os.path.basename(os.path.normpath(a)), why[:300]))
    return 1 if len(now) - ok else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
