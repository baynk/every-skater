#!/usr/bin/env python3
"""How fast tracked people's knees stop as they come down (research/track, 71 clips with a touchdown, 25 to 30 pictures a second, so a stop is known to one picture of 0.033 to 0.040 s and no better): the change of
speed of each knee (m/s) from the two pictures before the touchdown to the two after it, beside that of the ankle and of the pelvis, and what that is in mm a picture of 1/60 s if it were done inside one picture.
    knee_impact.py [--all]        --all: every clip; else medians, by how fast the ankles were coming down"""
import glob, json, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, '..', '..', 'research', 'track')
rows = []
for p in sorted(glob.glob(os.path.join(D, '*.json'))):
    d = json.load(open(p))
    if not isinstance(d, dict) or 'frames' not in d or 'touchdown' not in (d.get('events') or {}): continue
    F = d['frames']; t = d['events']['touchdown']['t']
    i = min(range(len(F)), key=lambda k: abs(F[k]['t'] - t))
    if i < 3 or i + 3 >= len(F) or d.get('fps', 30) < 20: continue
    def P(k, j): return np.array(F[k].get('origin_world') or [0, 0, 0], float) + np.array(F[k]['joints'][j], float)
    def v(j, a, b): return (P(b, j) - P(a, j)) / (F[b]['t'] - F[a]['t'])
    row = {'name': d['name'], 'grade': d.get('grade')}
    ok = True
    for s in 'lr':
        for j in ('knee_', 'ankle_'):
            # velocity before: the two steps that end at the touchdown picture - 1 and at the touchdown; after: the two that begin at it
            b = v(j + s, i - 2, i); a = v(j + s, i, i + 2)
            row[j + s] = (float(b[1]), float(a[1]), float(np.linalg.norm(a - b)))
    b = v('pelvis', i - 2, i); a = v('pelvis', i, i + 2); row['pelvis'] = (float(b[1]), float(a[1]), float(np.linalg.norm(a - b)))
    rows.append(row)
print(len(rows), 'clips with a touchdown and three pictures either side of it')
def med(x): return float(np.median(x)) if len(x) else float('nan')
for nm in ('knee_', 'ankle_'):
    dv = [max(r[nm + 'l'][2], r[nm + 'r'][2]) for r in rows]
    print('%-7s change of velocity (the larger of the two legs): median %.1f, nine tenths %.1f, largest %.1f m/s; as one picture of 1/60 s: %.0f, %.0f, %.0f mm' % (nm, med(dv), np.percentile(dv, 90), max(dv), *(1000 / 60 * x for x in (med(dv), np.percentile(dv, 90), max(dv)))))
fast = sorted(rows, key=lambda r: min(r['ankle_l'][0], r['ankle_r'][0]))[:len(rows) // 3]
print('the third of them that come down fastest (ankles at %.1f m/s and faster): knees %.1f m/s in the middle, %.1f at most, %.0f and %.0f mm a picture' % (min(r['ankle_l'][0] for r in fast), med([max(r['knee_l'][2], r['knee_r'][2]) for r in fast]), max(max(r['knee_l'][2], r['knee_r'][2]) for r in fast), 1000 / 60 * med([max(r['knee_l'][2], r['knee_r'][2]) for r in fast]), 1000 / 60 * max(max(r['knee_l'][2], r['knee_r'][2]) for r in fast)))
# (what the knee has of the stop of the ankle of its own leg, where that came down at 1 m/s and more)
L_ = [(r['ankle_' + s][2], r['knee_' + s][2]) for r in rows for s in 'lr' if r['ankle_' + s][0] < -1.0 and r['ankle_' + s][2] >= 1.0]
ra = sorted(k / a for a, k in L_)
print("a knee changes its speed by so much of what its ankle does (%d legs whose ankle comes down at 1 m/s and faster and stops by as much): least %.2f, a tenth %.2f, middle %.2f, nine tenths %.2f, most %.2f" % (len(ra), ra[0], *np.percentile(ra, [10, 50, 90]), ra[-1]))
print('... of them with half of it or less: %d' % sum(x <= 0.5 for x in ra))
print('by geometry (the ankle stops, the hip goes on, shank and thigh as long as each other, the knee bent to ANGLE): ' + ', '.join('%d degrees %.2f' % (g, 0.5 / np.cos(np.radians(g / 2.0))) for g in (90, 105, 120, 140)) + '; never less than 0.50')
if '--all' in sys.argv:
    for r in rows: print('%-26s %s  pelvis %.1f -> %.1f  ankle %s  knee %s' % (r['name'], r['grade'], r['pelvis'][0], r['pelvis'][1], ' '.join('%.1f->%.1f' % r['ankle_' + s][:2] for s in 'lr'), ' '.join('%.1f->%.1f (%.1f)' % r['knee_' + s] for s in 'lr')))
