#!/usr/bin/env python3
"""head_dropin_people.py   where tracked people look while they drop in: the line from the ears' joint to the nose against the level (degrees, - down), from 0.1 s before they go
to 0.6 s after. For t83."""
import json, math, os
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'research', 'track') + '/'
START = {'may_lip_dropin': 'drop_start', 'dt22_axle': 'drop_in', 'ore_cope': 'drop_in', 'dt96_axle': 'drop_in', 'ore_axle': 'drop_in', 'ore_red': 'off'}
cuts = json.load(open(T + 'moves.json'))['moves']
for c in cuts['drop_in']:
    s = json.load(open(T + c['segment'] + '.json'))
    t0 = c['events'][START[c['segment']]] + c['t0']
    out = []
    for f in s['frames']:
        dt = f['t'] - t0
        if -0.12 < dt < 0.62:
            j = f['joints']
            n, h, k = j['nose'], j['head'], j['neck']
            d = [n[i] - h[i] for i in range(3)]
            p = math.degrees(math.atan2(d[1], math.hypot(d[0], d[2])))
            b = [h[i] - k[i] for i in range(3)]
            tip = math.degrees(math.atan2(math.hypot(b[0], b[2]), b[1]))
            out.append((dt, p, tip, f['conf'] if not isinstance(f['conf'], dict) else 0))
    print(c['segment'])
    print('   t     ', ' '.join('%5.2f' % o[0] for o in out[::3]))
    print('   face  ', ' '.join('%5.0f' % o[1] for o in out[::3]))
    print('   neck  ', ' '.join('%5.0f' % o[2] for o in out[::3]))
