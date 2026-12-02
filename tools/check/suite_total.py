#!/usr/bin/env python3
"""Totals of a suite's logs: files, tests, failures by name, files without an end line, script errors.   suite_total.py DIR PREFIX"""
import glob, os, re, sys
n = bad = 0; no_end = []; names = []; errs = 0; files = sorted(glob.glob(os.path.join(sys.argv[1], sys.argv[2] + "*.log")))
for f in files:
    t = open(f, errors="replace").read()
    m = re.findall(r"^(\d+) tests?, (\d+) failed, ([\d.]+) s", t, re.M)
    errs += t.count("SCRIPT ERROR") + t.count("Parse Error")
    if not m:
        no_end.append(os.path.basename(f)); continue
    n += int(m[-1][0]); bad += int(m[-1][1])
    names += re.findall(r"^FAIL (\S+)", t, re.M)
print("files %d, tests %d, failed %d, files without an end line %s, script errors %d" % (len(files), n, bad, no_end, errs))
for x in names: print("  red:", x)
