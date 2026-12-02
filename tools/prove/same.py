"""B, A and walls of one folder beside those of another, on the same edges and the same chunks only: python3 same.py BEFORE NOW [NOW2]"""
import collections, glob, json, sys
import os
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'work', 'prover2') + '/'
def rows(d, kind, key):
    out = {}
    for f in sorted(glob.glob(P + d + '/' + kind + '_*_*of*.jsonl')):
        for l in open(f):
            try: r = json.loads(l)
            except ValueError: continue
            out[r[key]] = r
    return out
def B(d, ids):
    x = {i: r for i, r in rows(d, 'edges', 'id').items() if i in ids}
    t = [sum(r['tries']['all'][k] for r in x.values()) for k in (0, 1)]
    by = collections.defaultdict(lambda: [0, 0]); neg = collections.defaultdict(lambda: [0, 0]); f = collections.Counter(); ends = collections.Counter()
    L = [0, 0, 0, 0.0]
    for r in x.values():
        for k, v in r['tries'].items():
            if k.startswith('speed'): by[k][0] += v[0]; by[k][1] += v[1]
        for k, v in r['neg']['by'].items(): neg[k][0] += v[0]; neg[k][1] += v[1]
        for k, v in r['faults'].items(): f[k.split('|')[0]] += v['n']
        for k, v in r['ends'].items(): ends[k] += v
        s = r['lock_stats']; L[0] += s['n']; L[1] += s.get('bars', 0); L[2] += s.get('bar_high', 0); L[3] = max(L[3], s.get('bar_high_max', 0.0))
    print('  %-4s %d edges, %d of %d flights lock (%.2f %%); %s' % (d, len(x), t[1], t[0], 100.0 * t[1] / max(t[0], 1), dict(collections.Counter(r['verdict'] for r in x.values()))))
    print('      by speed: ' + ', '.join('%s %.2f %% of %d' % (k[6:], 100.0 * v[1] / max(v[0], 1), v[0]) for k, v in sorted(by.items())))
    print('      locks %d, on bars %d, of them from between 0.10 and 0.12 m %d (at most %.3f)' % tuple(L))
    print('      faults: ' + ', '.join('%s %d' % q for q in f.most_common()))
    print('      ends: ' + ', '.join('%s %d' % q for q in ends.most_common(8)))
    print('      beside, stick: ' + ', '.join('%s %d/%d' % (k, v[1], v[0]) for k, v in sorted(neg.items()) if 'stick' in k))
    return x
a, b = sys.argv[1], sys.argv[2]
ids = set(rows(a, 'edges', 'id')) & set(rows(b, 'edges', 'id'))
if ids:
    print('B, %d edges of both' % len(ids))
    x, y = B(a, ids), B(b, ids)
    d = sorted((y[i]['rate'] - x[i]['rate'], '%s/%s' % (y[i]['zone'], y[i]['name']), x[i]['rate'], y[i]['rate']) for i in ids)
    print('  worse: ' + ', '.join('%s %.3f -> %.3f' % q[1:] for q in d[:8]))
    print('  better: ' + ', '.join('%s %.3f -> %.3f' % q[1:] for q in d[::-1][:8]))
    print('  not good: ' + ', '.join('%s/%s %s %.3f' % (r['zone'], r['name'], r['verdict'], r['rate']) for r in y.values() if r['verdict'] != 'good'))
    seen = set()
    for nm, z in ((a, x), (b, y)):
        c = collections.Counter()
        for r in z.values():
            for k, v in r['faults'].items(): c['%s | %s/%s' % (k.split('|')[0], r['zone'], r['name'])] += v['n']
        print('  faults of %s by edge:' % nm); [print('      %4d %s' % (n, k)) for k, n in c.most_common() if not k.startswith(('drawn apart', 'snap', 'jump'))]
for kind in ('surf', 'walls'):
    u = rows(a, kind, 'chunk'); v = rows(b, kind, 'chunk')
    both = set(u) & set(v)
    if not both: continue
    print('%s: %d chunks of both' % (kind, len(both)))
    tab = {}
    for nm, z in ((a, u), (b, v)):
        k = collections.Counter(); at = collections.Counter()
        n = 0
        for c_ in both:
            r = z[c_]
            if kind == 'surf':
                n += sum(r['runs'].values())
                for q, w in r['failed'].items():
                    k[q] += sum(w.values())
            else:
                n += r['runs']
                for q, w in r['faults'].items(): k[' '.join((q.split('|') + [''])[:2])] += w['n']
        tab[nm] = (n, k)
    print('  runs: %s %d, %s %d' % (a, tab[a][0], b, tab[b][0]))
    for q in sorted(set(tab[a][1]) | set(tab[b][1]), key=lambda q: -tab[b][1][q]):
        print('    %-44s %6d %6d' % (q, tab[a][1][q], tab[b][1][q]))
