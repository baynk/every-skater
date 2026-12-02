#!/usr/bin/env python3
"""How many of several runs of a test file were red, test by test and fall by fall (t26 and t26p are not the same from run to run).

usage: python3 tools/falls/t26_range.py RESULT.out [RESULT.out ...]      (what tools/falls/tests.sh prints: FAIL lines and the lines under them)"""
import collections
import re
import sys

tests, falls, red, n = collections.Counter(), collections.defaultdict(collections.Counter), [], 0
for f in sys.argv[1:]:
    t, ran, seen = None, None, set()
    for l in open(f):
        m = re.match(r"t\w+ (\d+) tests, (\d+) failed", l)
        if m:
            ran = int(m.group(2))
        m = re.match(r"FAIL \w+\.gd:(\w+)", l)
        if m:
            t = m.group(1)
            tests[t] += 1
        elif l.startswith("     - ") and t:
            who = re.split(r"[:,]", l[7:])[0].strip()
            if (t, who) not in seen:
                seen.add((t, who))
                falls[t][who] += 1
    if ran is None:
        print("no result in", f)
        continue
    n += 1
    red.append(ran)
print("%d runs, red tests in each: %s" % (n, red))
for t, k in tests.most_common():
    print("  %-40s %d of %d   %s" % (t, k, n, ", ".join("%s %d" % x for x in falls[t].most_common())))
