#!/usr/bin/env python3
"""How much the arms move in the air: people (research/track) beside ours (recordings of the ten runs, tools/measure/record_all.sh). "The arms are often thrown out stiffly ... hangs too long" (the critic, rounds/03/critic, q06).

    PYTHONPATH=tools/measure .venv/bin/python tools/anim/air_arms.py REC [REC ...]        (a recording's path without .bin / .json)

A flight from the wheels' leaving to the touch, 0.38 s and longer, with no grab, no lock, no wall and no manual before the touch. A wrist and an elbow from the middle of the shoulders, in a frame that turns with the
hips (y up), 30 pictures a second, smoothed over three. Of every window of 0.20 and of 0.40 s in it: how far the wrist that moves more gets (the largest distance between two of its places). Told: a quarter, the
middle and three quarters of the flights' middles, and how fast (m/s) the wrists go in the middle; the elbows' angle, how far apart the hands are, and how much of it a hand is over the shoulders."""
import glob, json, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, '..', '..', 'research', 'track')
def frame(h0, h1):
    x = h1 - h0; x = x * np.array([1.0, 0.0, 1.0]); n = np.linalg.norm(x); x = x / max(n, 1e-6); z = np.cross(x, [0, 1.0, 0]); return np.array([x, [0, 1.0, 0], z])
def smooth(a): return np.array([a[max(0, i - 1):i + 2].mean(0) for i in range(len(a))])
def flight(P, dt):
    """P: pictures of dict of lsh rsh lel rel lha rha lhi rhi"""
    W = {}
    for w in ('lha', 'rha', 'lel', 'rel'):
        W[w] = smooth(np.array([frame(p['lhi'], p['rhi']) @ (p[w] - 0.5 * (p['lsh'] + p['rsh'])) for p in P]))
    out = {}
    for T in (0.20, 0.40):
        n = int(round(T / dt)); r = []
        for i in range(len(P) - n):
            r.append(max(max(np.linalg.norm(W[w][i:i + n + 1][:, None] - W[w][i:i + n + 1][None], axis=2).max() for w in ('lha', 'rha')), 0.0))
        out[T] = float(np.median(r)) if r else float('nan')
    def ang(p, a, b, c): u = p[a] - p[b]; v = p[c] - p[b]; return np.degrees(np.arccos(np.clip(u @ v / max(np.linalg.norm(u) * np.linalg.norm(v), 1e-9), -1, 1)))
    E = np.array([[ang(p, 'lsh', 'lel', 'lha'), ang(p, 'rsh', 'rel', 'rha')] for p in P])
    sh = np.array([np.linalg.norm(p['lsh'] - p['rsh']) for p in P])
    out['elb'] = float(np.median(E)); out['both'] = float(np.mean(E.min(1) > 150.0)); out['out'] = float(np.median([np.linalg.norm((p['lha'] - p['rha']) * [1, 0, 1]) for p in P]) / max(np.median(sh), 0.1)); out['high'] = float(np.mean([max(p['lha'][1], p['rha'][1]) > 0.5 * (p['lsh'][1] + p['rsh'][1]) for p in P]))
    out['v'] = float(np.median([np.linalg.norm(np.diff(W[w], axis=0), axis=1) / dt for w in ('lha', 'rha')]))
    return out
def told(nm, F):
    def q(k): v = [f[k] for f in F if np.isfinite(f[k])]; return '%.2f %.2f %.2f (%d)' % (*np.percentile(v, [25, 50, 75]), len(v)) if v else '-'
    print('%-34s within 0.20 s %s m, within 0.40 s %s m, speed %s m/s; elbows %s deg, both over 150 in %s of the pictures; hands %s shoulder widths apart (level), one over the shoulders in %s' % (nm, q(0.20), q(0.40), q('v'), q('elb'), q('both'), q('out'), q('high')))
J = {'lsh': 'shoulder_l', 'rsh': 'shoulder_r', 'lha': 'wrist_l', 'rha': 'wrist_r', 'lel': 'elbow_l', 'rel': 'elbow_r', 'lhi': 'hip_l', 'rhi': 'hip_r'}
F = []
for p in sorted(glob.glob(os.path.join(D, '*.json'))):
    d = json.load(open(p))
    if not isinstance(d, dict) or 'frames' not in d or d.get('fps', 0) < 20: continue
    e = {k: v['t'] for k, v in (d.get('events') or {}).items() if isinstance(v, dict) and 't' in v}
    a = e.get('feet_off', e.get('wheels_off', e.get('pop', e.get('lip'))))
    if a is None or 'touchdown' not in e or not 0.38 <= e['touchdown'] - a <= 1.2: continue
    if any(a < e.get(k, -9) < e['touchdown'] + 0.02 for k in ('grab', 'lock_in', 'on_wall', 'manual_start', 'grind_mid')): continue
    P = [{k: np.array(f['joints'][j], float) for k, j in J.items()} for f in d['frames'] if a - 1e-3 <= f['t'] <= e['touchdown'] + 1e-3]
    if len(P) < 9: continue
    f = flight(P, 1.0 / d['fps']); f['name'] = d['name']; f['T'] = e['touchdown'] - a; F.append(f)
told('people, %d flights' % len(F), F)
if '--each' in sys.argv:
    for f in F: print('   %-18s %.2f s: %.2f %.2f m, %.2f m/s' % (f['name'], f['T'], f[0.20], f[0.40], f['v']))
recs = [x for x in sys.argv[1:] if not x.startswith('--')]
if recs:
    import ours_all as O
    G = []
    for x in recs:
        r = O.load(x); t = r.c['t'] if hasattr(r, 'c') else r['t']; c = r.c if hasattr(r, 'c') else r
        for a in O.airs(r):
            if a['end'] != 'land' or a['grabs'] or a['secs'] < 0.38: continue
            i = np.where((t >= a['t0']) & (t <= a['t1']))[0][::2]
            if len(i) < 9 or np.any(c['falling'][i] > 0.5): continue
            P = [{k: np.array(c[k][n]) for k in J} for n in i]
            f = flight(P, 1.0 / 30.0); f['T'] = a['secs']; f['flips'] = len(a['flips']); f['name'] = os.path.basename(x); f['t0'] = a['t0']; f['spin'] = a['spin']; G.append(f)
    told('ours, %d flights' % len(G), G)
    for nm, S in (('  under 0.6 s', [g for g in G if g['T'] < 0.6]), ('  0.6 to 0.9 s', [g for g in G if 0.6 <= g['T'] < 0.9]), ('  0.9 s and longer', [g for g in G if g['T'] >= 0.9]), ('  with no flip', [g for g in G if not g['flips']]), ('  0.6 s and longer, no flip', [g for g in G if not g['flips'] and g['T'] >= 0.6])): told(nm, S)
    if '--each' in sys.argv:
        for f in sorted(G, key=lambda f: f['v'])[:20]: print('   %-18s %.1f: %.2f s, %d flips, spin %.0f: %.2f %.2f m, %.2f m/s' % (f['name'], f['t0'], f['T'], f['flips'], f['spin'], f[0.20], f[0.40], f['v']))
