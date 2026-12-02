#!/usr/bin/env python3
"""The falls of copies of the game beside each other, over many throws of the same dice (is a red test a worsening, or the dice?).
usage: python3 tools/falls/rate7.py FOLDER COPY COPY ...      (FOLDER has legs_COPY_*.json, lies_COPY_*.json, lab_COPY_*.json; the first copy is what the others are compared with)"""
import glob, json, math, statistics as st, sys
D, C = sys.argv[1], sys.argv[2:]
LIM = {"up": {"fast": 1.0, "jumps": 4.0}, "go": {"bent": 10.0, "crossed": 3.0, "fast": 2.5, "jumps": 8.0}, "on": {"bent": 15.0, "crossed": 5.0, "fast": 8.0, "jumps": 15.0}}
TEST = {"up": "test_he_gets_up_on_legs", "go": "test_he_goes_on_legs", "on": "test_he_steps_on_with_legs"}


def load(kind, c):
    out = []
    for f in sorted(glob.glob("%s/%s_%s_*.json" % (D, kind, c))):
        out += [(f, x) for x in json.load(open(f))]
    return out


print("t26l: nine falls a throw; a number is in how many of a hundred pictures (middle of the throws' means +- spread of one throw), and in how many throws the limit is passed")
legs = {c: {x["throw"]: x for _f, x in load("legs", c)} for c in C}
both = sorted(set.intersection(*[set(v) for v in legs.values()])) if legs else []
print("  throws in every copy: %d (%d falls each)" % (len(both), 9 * len(both)))
for kd in ("up", "go", "on"):
    print("  " + TEST[kd])
    for k, lim in LIM[kd].items():
        row = []
        for c in C:
            v = [legs[c][t][kd][k] for t in both]
            if len(v) < 2:
                continue
            row.append("%s %5.2f +- %4.2f  over %2d of %d" % (c, st.mean(v), st.stdev(v), sum(x > lim for x in v), len(v)))
        for c in C[1:]:
            d = [legs[c][t][kd][k] - legs[C[0]][t][kd][k] for t in both]
            if len(d) > 1:
                se = st.stdev(d) / math.sqrt(len(d))
                row.append("%s-%s %+.2f (se %.2f, %.1f)" % (c, C[0], st.mean(d), se, st.mean(d) / se if se else 0.0))
        print("    %-8s limit %4.1f   %s" % (k, lim, "  |  ".join(row)))
    for c in C:
        red = sum(any(legs[c][t][kd][k] > lim for k, lim in LIM[kd].items()) for t in both)
        print("    red in %d of %d throws of %s" % (red, len(both), c))


def rate(n, k):
    """k of n with its 95 % interval (Wilson)"""
    if n == 0:
        return "-"
    p, z = k / n, 1.96
    a = (p + z * z / (2 * n)) / (1 + z * z / n)
    b = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / (1 + z * z / n)
    return "%d of %d = %.1f %% (%.1f to %.1f)" % (k, n, 100 * p, 100 * max(0, a - b), 100 * (a + b))


print("t26w test_he_lies_where_he_is_drawn: places of the real level")
for c in C:
    L = load("lies", c)
    if not L:
        continue
    far = [x for _f, x in L if x["bad"] and x["far"] > 1.6]
    near = [x for _f, x in L if x["bad"] and x["far"] <= 1.6]
    pics = sum(x["pics"] for _f, x in L)
    print("  %-4s falls %s with a picture of it; pictures %d of %d = %.3f %%; of these: told more than 1.6 m away (over the border of the place) %d falls, %d pictures; the others %d falls, %d pictures = %.3f %%" % (
        c, rate(len(L), len(far) + len(near)), sum(x["bad"] for _f, x in L), pics, 100 * sum(x["bad"] for _f, x in L) / max(1, pics), len(far), sum(x["bad"] for x in far), len(near), sum(x["bad"] for x in near), 100 * sum(x["bad"] for x in near) / max(1, pics)))
    for f in sorted({f for f, _x in L}):
        a = [x for g, x in L if g == f]
        n = sum(x["pics"] for x in a)
        b = sum(x["bad"] for x in a)
        o = sum(x["bad"] for x in a if x["far"] <= 1.6)
        print("       %-22s %3d falls, %3d of %d pictures (limit %.0f)%s; without those over the border %d%s" % (f.split("lies_")[1][:-5], len(a), b, n, n * 0.001, " RED" if b > n * 0.001 else "", o, " RED" if o > n * 0.001 else ""))

print("the lab's 86 falls a throw (t26 and the rest of it); the rates of what a test of t26 looks at in every fall")
WHAT = [("test_joints: twitches at rest > 1 degree", lambda m: m["twitch"] > 1), ("test_joints: any", lambda m: m["twitch"] > 1 or m["knee"] < -3 or m["snap"] > 20 or m["apart"] > .02),
        ("test_the_board_and_he_are_two: the deck in him > 3 pictures", lambda m: m.get("board_in", 0) > 3), ("posed > 0.35 s", lambda m: m["posed"] > .32 + 1 / 60 + .001), ("face on the ground > 0.2 s", lambda m: m["face"] > .2)]
for n_, f_ in WHAT:
    print("  " + n_)
    for c in C:
        L = [(f, m) for f, m in load("lab", c) if m.get("fell") and not m.get("walked")]
        if not L:
            continue
        bad = [(f, m) for f, m in L if f_(m)]
        files = sorted({f for f, _m in L})
        print("    %-4s %s; throws with one %d of %d; %s" % (c, rate(len(L), len(bad)), len({f for f, _m in bad}), len(files), ", ".join("%s:%s" % (f.split("_")[-1][:-5], m["name"]) for f, m in bad[:10])))

print("the tumble itself: the middle of every fall's number, and the mean of the difference from the first copy's same fall of the same throw (se)")
for k in ("dist", "spun", "over", "foot_up", "reach", "tried", "long", "laid", "board_went", "board_dist", "feet_a", "hands_a", "head_v", "rest_t", "split", "face"):
    row = []
    base = None
    for c in C:
        v = {(f.split("_")[-1], m["name"]): float(m[k]) for f, m in load("lab", c) if m.get("fell") and not m.get("walked") and k in m and float(m[k]) > -1}
        if not v:
            continue
        row.append("%s %.3f" % (c, st.median(v.values())))
        if base is None:
            base = v
        else:
            d = [v[x] - base[x] for x in v if x in base]
            se = st.stdev(d) / math.sqrt(len(d))
            same = sum(abs(x) < 1e-9 for x in d)
            row.append("(%+.4f se %.4f, %s; the same to the last digit in %d of %d)" % (st.mean(d), se, "%.1f" % (st.mean(d) / se) if se else "0", same, len(d)))
    print("  %-11s %s" % (k, "  ".join(row)))
