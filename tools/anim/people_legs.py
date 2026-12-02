#!/usr/bin/env python3
"""How fast thighs and shins turn in tracked people's airs (research/track): degrees a second, by the pictures of the film (24 to 60 a second). All of each clip: the heights in them are not over the ground. people_legs.py"""
import glob, json, math, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, '..', '..', 'research', 'track')
def ang(a, b): return math.degrees(math.acos(max(-1, min(1, float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))))))
rows = {}
for p in sorted(glob.glob(os.path.join(D, '*.json'))):
    d = json.load(open(p))
    if not isinstance(d, dict) or 'frames' not in d or 'fps' not in d: continue
    mv = ' '.join(d.get('moves', [])); kind = 'airs and grabs' if any(x in mv.split() for x in ('air', 'air_grab', 'grab', 'fakie_180')) else ('flips, ollies' if any(x in mv for x in ('flip', 'ollie')) else None)
    if kind is None: continue
    F = d['frames']; fps = d['fps']
    for i in range(1, len(F)):
        a, b = F[i-1]['joints'], F[i]['joints']; dt = F[i]['t'] - F[i-1]['t']
        if dt <= 0: continue
        for s in 'lr':
            for nm, u, v in (('thigh', 'hip_', 'knee_'), ('shin', 'knee_', 'ankle_')):
                rows.setdefault((kind, nm), []).append(ang(np.array(b[v+s]) - b[u+s], np.array(a[v+s]) - a[u+s]) / dt)
for k in sorted(rows): v = np.array(rows[k]); print('%-22s %-6s n %5d  half under %4.0f  95 of 100 under %4.0f  99 under %4.0f  the fastest %5.0f deg/s' % (*k, len(v), np.median(v), np.percentile(v, 95), np.percentile(v, 99), v.max()))
