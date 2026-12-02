"""What tests/promise.gd wrote, added up: of the moments in which the sign at an edge said "now", in how many the keys it asks for brought him onto an edge, pressed at once or later, held shorter or longer.
  python3 tools/ui/promise_sum.py OUT.json [OUT.json ...]"""
import json
import sys


def ok(r, k):
    return any(q[1] == "lock" for q in r["res"][k])


def main(files):
    rows = [r for f in files for r in json.load(open(f))]
    if not rows:
        print("no moments")
        return
    ks = list(rows[0]["res"])
    for name, part in (("all", rows), ("a jump would take it", [r for r in rows if r["takes"]]), ("the sign lingers", [r for r in rows if not r["takes"]])):
        n = max(1, len(part))
        print("%-22s %4d moments; pressed so many s later / held so long: %s" % (name, len(part), ", ".join("%s %.1f %%" % (k, 100.0 * sum(ok(r, k) for r in part) / n) for k in ks)))


main(sys.argv[1:])
