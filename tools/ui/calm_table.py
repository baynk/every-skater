"""The counts of tests/calm_count.gd of an older game beside a newer one, from their rows.

  python3 tools/ui/calm_table.py BEFORE.json AFTER.json [BEFORE.json AFTER.json ...]

What is lost (a figure, struck out) and why he fell are one thing; the one large word beside him ("call") is none of the sentences."""
import json
import sys

SIGN = {"now", "closer", "too close", "turn along", "turn left", "turn right", "faster", "slower", "not yet", "let go of W"}


def said(r):
    v = set(r["voices"] or [])
    if "fell" in v:
        v.discard("out")
    v.discard("call")
    return v


def count(path):
    rows = json.load(open(path))
    n = len(rows)
    line = [r for r in rows if r["line"]]
    sign = [next((s[0] for s in r["says"] if s[0] in SIGN), "") for r in rows]
    turns = [i for i in range(1, n) if sign[i] and sign[i - 1] and sign[i] != sign[i - 1]]
    words = sum(len(s[0].split()) for r in rows for s in r["says"])
    bare = sum(1 for r in rows for s in r["says"] if s[1] < 60 and not s[2])
    return {
        "samples (ten a second)": n,
        "a sentence stands there, %": 100 * sum(1 for r in rows if said(r)) / n,
        "two sentences and more at one time, %": 100 * sum(1 for r in rows if len(said(r)) > 1) / n,
        "a sentence while a line is open, % of those": 100 * sum(1 for r in line if said(r)) / max(1, len(line)),
        "a lesson, %": 100 * sum(1 for r in rows if r["lesson"]) / n,
        "a lesson while a line is open, %": 100 * sum(1 for r in rows if r["lesson"] and r["line"]) / n,
        "words on the screen, on the average": words / n,
        "small pieces of writing with no plate, on the average": bare / n,
        "the one large word, %": 100 * sum(1 for r in rows if "call" in (r["voices"] or [])) / n,
        "the sign says another word, times": len(turns),
        "... within one second, at most": max([sum(1 for j in turns if i <= j < i + 10) for i in turns] or [0]),
        "reasons for less": len({s[0] for r in rows for s in r["says"] if s[0].startswith(("less: ", "half pay: ", "little pay: ", "done before", "same obstacle", "in one place"))}),
    }


def main():
    a = sys.argv[1:]
    for b, c in zip(a[::2], a[1::2]):
        x, y = count(b), count(c)
        print("%s beside %s" % (b.split("/")[-1], c.split("/")[-1]))
        for k in x:
            print("  %-55s %8.2f %8.2f" % (k, x[k], y[k]))


main()
