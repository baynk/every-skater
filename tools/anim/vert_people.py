#!/usr/bin/env python3
"""vert_people.py   tracked people in bowl airs (from the lip to the reentry) and after flips (to the touchdown): knee angles, how far the shoulders are turned against the hips
(deg, the yaw of the line through the shoulders less that of the hips, its range and how it goes ahead or behind), and how long the hand is on the board. For t89."""
import json, math, os, statistics as st
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'research', 'track') + '/'
cuts = json.load(open(T + 'moves.json'))['moves']
def yaw(a, b):
    return math.degrees(math.atan2(b[0] - a[0], b[2] - a[2]))
def wrap(a):
    return (a + 90) % 180 - 90
def frames(c):
    s = json.load(open(T + c['segment'] + '.json'))
    return s['frames']
def twist(f):
    j = f['joints']
    return wrap(yaw(j['shoulder_l'], j['shoulder_r']) - yaw(j['hip_l'], j['hip_r']))
def knee(f):
    a = f['angles']
    return (a['knee_l'] + a['knee_r']) / 2
print('AIR (lip to reentry)')
for mv in ['grab', 'air', 'wall']:
    for c in cuts.get(mv, []):
        ev = c['events']
        if 'lip' not in ev or 'reentry' not in ev and 'release' not in ev:
            continue
        lo, hi = c['t0'] + ev['lip'], c['t0'] + ev.get('reentry', ev.get('release'))
        fr = [f for f in frames(c) if lo - 0.15 <= f['t'] <= hi]
        if len(fr) < 10:
            continue
        tw = [twist(f) for f in fr]
        kn = [knee(f) for f in fr]
        print('%-18s %-18s T %.2f  twist %.0f to %.0f (range %.0f)  knees at the lip %.0f, lowest %.0f, at reentry-0.1 %.0f' % (mv, c['segment'], hi - lo, min(tw), max(tw), max(tw) - min(tw), kn[0], min(kn), kn[-6] if len(kn) > 6 else kn[-1]))
        if 'grab' in ev and 'release' in ev:
            print('      hand on the board %.2f s of %.2f s of air (%.0f %%), grab %.2f s after the lip' % (ev['release'] - ev['grab'], hi - lo, 100 * (ev['release'] - ev['grab']) / (hi - lo), ev['grab'] - ev['lip']))
print()
print('AFTER A FLIP (knee angle, mean of both, deg; catch at 0)')
rows = []
for mv in ['kickflip', 'heelflip', 'tre_flip', 'varial_kickflip', 'shoveit', 'inward_heelflip']:
    for c in cuts.get(mv, []):
        ev = c['events']
        if 'touchdown' not in ev:
            continue
        fr = frames(c)
        at = lambda t: min(fr, key=lambda f: abs(f['t'] - (c['t0'] + ev['touchdown'] + t)))
        r = [knee(at(t)) for t in (-0.3, -0.2, -0.1, -0.05, 0.0)]
        rows.append(r)
        print('%-16s %-18s  %s' % (mv, c['segment'], ' '.join('%5.0f' % x for x in r)))
for i, t in enumerate((-0.3, -0.2, -0.1, -0.05, 0.0)):
    v = sorted(r[i] for r in rows)
    print('%+.2f s: knees 15%% %.0f  50%% %.0f  85%% %.0f   (n %d)' % (t, v[int(.15 * (len(v) - 1))], v[len(v) // 2], v[int(.85 * (len(v) - 1))], len(v)))
print()
print('THE WAY BACK IN (bowl airs with a reentry: knee angle, mean of both, and how far the hands are under the shoulders (m), before the wheels are on the wall again)')
for mv in ['grab', 'air']:
    for c in cuts.get(mv, []):
        ev = c['events']
        if 'reentry' not in ev or 'lip' not in ev:
            continue
        fr = frames(c)
        at = lambda t: min(fr, key=lambda f: abs(f['t'] - (c['t0'] + ev['reentry'] + t)))
        row = []
        for t in (-0.4, -0.3, -0.2, -0.1, -0.05, 0.0):
            f = at(t)
            j = f['joints']
            row.append('%+.2f: %.0f (%+.2f)' % (t, knee(f), max(j['wrist_' + s][1] - j['shoulder_' + s][1] for s in 'lr')))
        print('%-6s %-18s %s' % (mv, c['segment'], '  '.join(row)))
