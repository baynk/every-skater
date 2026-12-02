#!/usr/bin/env python3
"""How late the pictures from the horn to the page of the end are: the runs of tests/horn_cpu.gd of one build put together (work is the same every
time, noise is not: the least of every picture), and what is over 8 ms.
  tools/measure/horn.py run_1.json run_2.json run_3.json [--over 8] [--out ABS.json]"""
import json, sys

a = sys.argv[1:]
over = float(a[a.index('--over') + 1]) if '--over' in a else 8.0
out = a[a.index('--out') + 1] if '--out' in a else ''
files = [x for i, x in enumerate(a) if x.endswith('.json') and (i == 0 or a[i - 1] not in ('--out', '--over'))]
runs = [json.load(open(f)) for f in files]
for k in ('from', 'page'):
    assert len({r[k] for r in runs}) == 1, (k, [r[k] for r in runs])
n = min(len(r['ms']) for r in runs)
horn, page = runs[0]['from'], runs[0]['page']
ms = [min(r['ms'][i] for r in runs) for i in range(n)]
parts = {'two seconds before the horn': ms[max(0, horn - 125):horn], 'from the horn to the page': ms[horn:page], "the page's own picture": ms[page:page + 1],
         'a second and a half after': ms[page + 1:]}
rep = {'runs': len(runs), 'horn': horn, 'page': page, 'parts': {}, 'late': []}
for k, v in parts.items():
    s = sorted(v)
    rep['parts'][k] = {'pictures': len(v), 'median_ms': s[len(s) // 2], 'most_ms': s[-1], 'over': sum(x > over for x in v)}
    print('%-28s %4d pictures, median %5.2f ms, most %6.2f ms, over %g ms: %d' % (k, len(v), s[len(s) // 2], s[-1], over, rep['parts'][k]['over']))
for i in range(max(0, horn - 125), n):
    if ms[i] > over:
        rep['late'].append([i - horn, i - page, ms[i]])
        print('   %+4d from the horn, %+4d from the page: %.1f ms' % (i - horn, i - page, ms[i]))
if out:
    json.dump(rep, open(out, 'w'), indent=1)
