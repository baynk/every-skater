#!/usr/bin/env python3
"""What tracked people's legs do in a flip (research/track): the front and the back knee (degrees) from 0.15 s before the pop to 0.2 s after the touchdown, how long each leg (hip to ankle, share of its
length), how far apart the feet, how high the hands over the shoulders. flip_people.py [v]"""
import glob, json, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, '..', '..', 'research', 'track')
def kn(J, s):
    a = J['hip_' + s] - J['knee_' + s]; b = J['ankle_' + s] - J['knee_' + s]; return np.degrees(np.arccos(np.clip(a @ b / np.linalg.norm(a) / np.linalg.norm(b), -1, 1)))
def at(d, t):
    F = d['frames']; i = min(range(len(F)), key=lambda i: abs(F[i]['t'] - t)); return {k: np.array(v) for k, v in F[i]['joints'].items()}, F[i]['t']
rows = {}
for p in sorted(glob.glob(os.path.join(D, '*.json'))):
    d = json.load(open(p))
    if not isinstance(d, dict) or 'frames' not in d: continue
    mv = d.get('moves', []); ev = d.get('events') or {}
    if not any('flip' in x and 'fakie' not in x for x in mv) or 'pop' not in ev: continue
    if not ('touchdown' in ev or 'lock_in' in ev): continue
    t0 = ev['pop']['t']; t1 = ev.get('touchdown', ev.get('lock_in'))['t']; tc = ev.get('catch', {}).get('t'); low = ev.get('low', {}).get('t')
    if t1 - t0 > 1.0 or t1 <= t0: continue
    # the front side: what is ahead along the way of the board (regular: the left; taken as the ankle further along the way he goes)
    out = {}
    for nm, t in (('crouch', ev.get('crouch_low', {}).get('t')), ('pop', t0), ('+.06', t0 + .06), ('+.12', t0 + .12), ('+.2', t0 + .2), ('mid', (t0 + t1)/2), ('catch', tc), ('touch', t1), ('low', low)):
        if t is None: continue
        J, tt = at(d, t)
        if abs(tt - t) > .05: continue
        out[nm] = (kn(J, 'l'), kn(J, 'r'), np.linalg.norm(J['ankle_l'] - J['ankle_r']), J['ankle_l'][1] - J['ankle_r'][1], max(J['wrist_l'][1], J['wrist_r'][1]) - (J['shoulder_l'][1] + J['shoulder_r'][1])/2)
        rows.setdefault(nm, []).append(out[nm])
    print('%-18s %s %-34s air %.2f s ' % (d['name'], d.get('grade'), ' '.join(mv)[:34], t1 - t0) + ' '.join('%s %3.0f/%3.0f' % (k, v[0], v[1]) for k, v in out.items()))
print('median of them, front knee / back knee / feet apart (m) / front foot over the back one (m) / higher hand over the shoulders (m)')
for k, v in rows.items(): v = np.array(v); print('%-7s n %2d  %3.0f %3.0f  %.2f  %+.2f  %+.2f   (knees, the mean of both: from %3.0f to %3.0f)' % (k, len(v), *np.median(v, axis=0), v[:, :2].mean(1).min(), v[:, :2].mean(1).max()))
