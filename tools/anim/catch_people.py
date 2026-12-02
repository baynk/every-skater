#!/usr/bin/env python3
"""catch_people.py   how tracked people catch a flip: the board's pitch, roll and yaw (degrees off level, off the way it lies at the touchdown) at the catch and 0.05 s before and after,
and how long after the catch the wheels touch (s). For what is drawn of a catch."""
import json, math, os, statistics as st
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'research', 'track') + '/'
cuts = json.load(open(T + 'moves.json'))['moves']
wrap = lambda a, p: (a + p / 2) % p - p / 2
rows = []
for mv in ['kickflip', 'heelflip', 'tre_flip', 'shoveit', 'varial_kickflip', 'inward_heelflip', 'shoveit_360', 'bs_flip', 'fs_flip']:
    for c in cuts.get(mv, []):
        ev = c['events']
        if 'catch' not in ev or 'touchdown' not in ev:
            continue
        s = json.load(open(T + c['segment'] + '.json'))
        at = lambda t: min(s['frames'], key=lambda f: abs(f['t'] - (c['t0'] + t)))
        f, g = at(ev['catch']), at(ev['touchdown'])
        if f.get('board') is None or g.get('board') is None:
            continue
        b, h = f['board'], g['board']
        rows.append((mv, c['segment'], ev['touchdown'] - ev['catch'], b['pitch'], wrap(b['roll'], 180), wrap(b['yaw'] - h['yaw'], 180)))
for r in rows:
    print('%-16s %-16s  %.2f s to the touchdown   pitch %+5.1f   roll %+6.1f   yaw off the landing %+6.1f' % r)
for i, n in ((2, 'to the touchdown (s)'), (3, 'pitch'), (4, 'roll'), (5, 'yaw')):
    v = sorted(r[i] for r in rows)
    q = lambda p: v[int(p * (len(v) - 1))]
    print('%-22s 10 %+.2f  25 %+.2f  50 %+.2f  75 %+.2f  90 %+.2f   (n %d)' % (n, q(.1), q(.25), q(.5), q(.75), q(.9), len(v)))
