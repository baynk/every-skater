#!/usr/bin/env python3
"""way_down_people.py   how high tracked people have their hands on the way down: the wrist over its shoulder (m; the higher hand, the lower one), 0.3 to 0 s before the touch. Wrists a
track only guesses are left out."""
import json, os
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'research', 'track') + '/'
cuts = json.load(open(T + 'moves.json'))['moves']
def guessed(d, j, t): return any(a['t0'] - 1e-6 <= t <= a['t1'] + 1e-6 for a in d.get('arms', {}).get(j, []))
rows = {}
for mv in ('landing', 'landing_big', 'ollie', 'kickflip', 'heelflip', 'tre_flip', 'air'):
    for c in cuts[mv]:
        s = json.load(open(T + c['segment'] + '.json')); ev = c.get('events', {})
        td = next((ev[k] for k in ('touch', 'land', 'touchdown', 'reentry', 'wheels') if k in ev), None)
        if td is None: continue
        for f in s['frames']:
            t = round(f['t'] - c['t0'] - td, 2)
            for b in (-.3, -.2, -.1, 0.0):
                if abs(t - b) < .018:
                    j = f['joints']; h = [j['wrist_' + k][1] - j['shoulder_' + k][1] for k in 'lr' if not guessed(s, 'wrist_' + k, f['t'])]
                    if len(h) == 2:
                        rows.setdefault((mv, b), []).append((max(h), min(h))); rows.setdefault(('all', b), []).append((max(h), min(h)))
for (mv, b), v in sorted(rows.items()):
    hi, lo = sorted(x[0] for x in v), sorted(x[1] for x in v)
    print('%-12s %+.1f s  n %2d   higher hand %+.2f (quarter %+.2f, three quarters %+.2f)   lower %+.2f (%+.2f, %+.2f)' % (mv, b, len(v), hi[len(hi) // 2], hi[len(hi) // 4], hi[3 * len(hi) // 4], lo[len(lo) // 2], lo[len(lo) // 4], lo[3 * len(lo) // 4]))
