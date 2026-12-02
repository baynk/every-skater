#!/usr/bin/env python3
"""What game/tests/cam_lost.gd wrote, as tables: cam_lost.py ABS.jsonl... [--list N] [--cam NAME] [--when W]. A group is the first word of a play's name (critic, player, person8)."""
import json, sys
a = sys.argv[1:]
def opt(k, d):
    return a[a.index(k) + 1] if k in a else d
files = [x for i, x in enumerate(a) if x.endswith('.jsonl')]
show, only, when = int(opt('--list', '0')), opt('--cam', ''), opt('--when', '')
R = [json.loads(l) for f in files for l in open(f)]
cams = list(dict.fromkeys(r['cam'] for r in R))
for c in cams:
    if only and c != only:
        continue
    rs = [r for r in R if r['cam'] == c]
    print('== %s: %d plays, furthest from what was recorded %.4f m' % (c, len(rs), max(r['differs'] for r in rs)))
    for g in sorted(set(r['play'].split('_')[0] for r in rs)) + ['all']:
        q = [r for r in rs if g == 'all' or r['play'].split('_')[0] == g]
        n = sum(r['pictures'] for r in q)
        o = [sum(v[i] for r in q for v in r['by'].values()) for i in (1, 2, 3)]
        st = [(s['n'], '%s/%d' % (r['play'], r.get('start', 0)), s['from']) for r in q for s in r['stretches']]
        print('  %-8s %6d pictures  > 1/4 hidden %5d %5.2f %%  > 1/2 %5d %5.2f %%  feet and board %5d %5.2f %%  stretches %3d, of 0.5 s and more %2d, longest %s' % (g, n, o[0], 100 * o[0] / n, o[1], 100 * o[1] / n, o[2], 100 * o[2] / n, len(st), sum(x[0] >= 30 for x in st), '%.2f s (%s %d)' % (max(st)[0] / 60, max(st)[1], max(st)[2]) if st else '-'))
    w = {}
    for r in rs:
        for k, v in r['by'].items():
            x = w.setdefault(k, [0, 0, 0, 0])
            for i in range(4):
                x[i] += v[i]
    for k, v in sorted(w.items(), key=lambda x: -x[1][1]):
        print('     %-9s %6d pictures  > 1/4 %5d %5.2f %%  > 1/2 %5d %5.2f %%  feet %5d %5.2f %%' % (k, v[0], v[1], 100 * v[1] / max(v[0], 1), v[2], 100 * v[2] / max(v[0], 1), v[3], 100 * v[3] / max(v[0], 1)))
    if show:
        st = sorted(((s, '%s/%d' % (r['play'], r.get('start', 0))) for r in rs for s in r['stretches'] if not when or s['when'] == when), key=lambda x: -x[0]['n'] * x[0]['mean'])
        for s, p in st[:show]:
            print('   %-16s %5d %4d pictures worst %.2f mean %.2f %-9s %-4s %-28s near %.2f v %.1f up %s at %s' % (p, s['from'], s['n'], s['worst'], s['mean'], s['when'], 'low' if s['low'] else 'all', s['what'][:28], s['near'], s['v'], s['up'], s['pos']))
# (--over N: the stretches of more than N hundredths out of every picture's share, whatever the stretches above say; those within five pictures of each other are one)
if '--over' in a:
    over, T = int(opt('--over', '10')), {}
    for r in R:
        if only and r['cam'] != only:
            continue
        sh, st = r['share'], []
        for i, x in enumerate(sh):
            if x > over:
                if st and i - st[-1][1] <= 6:
                    st[-1][1], st[-1][2] = i, max(st[-1][2], x)
                else:
                    st.append([i, i, x])
        for q in st:
            if q[1] - q[0] >= 2:
                T.setdefault((r['cam'], r['play']), []).append((q[0], q[1] - q[0] + 1, q[2], r.get('start', 0)))
    for c in cams:
        x = [(y, k[1]) for k, v in T.items() if k[0] == c for y in v]
        print('== %s: over %d %%: %d stretches, %d pictures of them in all' % (c, over, len(x), sum(y[1] for y, _ in x)))
        # the same place in several beginnings is one line
        G = []
        for y, p in sorted(x, key=lambda z: (z[1], z[0][0])):
            for g in G:
                if g[0] == p and abs(g[1] - y[0]) < 40:
                    g[2].append(y)
                    break
            else:
                G.append([p, y[0], [y]])
        for p, f, ys in sorted(G, key=lambda g: -sum(y[1] * y[2] for y in g[2]))[:show or 40]:
            print('   %-16s %5d: in beginnings %s, pictures %s, worst %s' % (p, f, [y[3] for y in ys], [y[1] for y in ys], [y[2] for y in ys]))
