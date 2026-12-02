#!/usr/bin/env python3
"""What game/tests/cam_app.gd wrote of somebody's play, as a list: cam_app.py ABS.jsonl... [--over 25] [--least 3]: the pictures with more than that share of him hidden, and the stretches."""
import json, sys
a = sys.argv[1:]
def opt(k, d):
    return a[a.index(k) + 1] if k in a else d
over, least = int(opt('--over', '25')), int(opt('--least', '3'))
S = ['rides', 'air', 'grind', 'wall', 'falls']
for f in [x for x in a if x.endswith('.jsonl')]:
    R = [json.loads(l) for l in open(f)]
    n, o, h = len(R), sum(r[3] > over for r in R), sum(r[3] > 50 for r in R)
    print('%s: %d pictures of runs and practice, over %d %% hidden %d (%.2f %%), over a half %d (%.2f %%)' % (f.split('/')[-1], n, over, o, 100 * o / n, h, 100 * h / n))
    st = []
    for i, r in enumerate(R):
        if r[3] > over:
            if st and r[0] - st[-1][-1][0] <= 6:
                st[-1].append(r)
            else:
                st.append([r])
    st = [s for s in st if s[-1][0] - s[0][0] + 1 >= least]
    print('   %d stretches of %d pictures and more, the longest %.2f s' % (len(st), least, max([(s[-1][0] - s[0][0] + 1) / 60 for s in st] or [0])))
    for s in st:
        w = {}
        for r in s:
            w[r[13]] = w.get(r[13], 0) + 1
        m = max(s, key=lambda r: r[3])
        print('   frame %5d %-8s %3d pictures, worst %2d %%, %-6s %-24s since the cut %5.2f at %s' % (s[0][0], s[0][1], s[-1][0] - s[0][0] + 1, m[3], 'falls' if s[0][11] else S[s[0][2]], max(w, key=w.get)[:24], s[0][12], s[0][4:7]))
