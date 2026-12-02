#!/usr/bin/env python3
"""How bent tracked people are on an edge and in a manual (research/track): from the lock to the moment they leave, both knees' mean, how long from ankles to pelvis, how far the hips are to a side of the
feet, and how much the knees give after the lock. knees_on_edges.py"""
import glob, json, os, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, '..', '..', 'research', 'track')
def kn(J, s):
    a = J['hip_' + s] - J['knee_' + s]; b = J['ankle_' + s] - J['knee_' + s]; return np.degrees(np.arccos(np.clip(a @ b / np.linalg.norm(a) / np.linalg.norm(b), -1, 1)))
A = ('lock_in', 'slide', 'slide_mid', 'manual_start', 'grind_start', 'lock'); B = ('off', 'turn_out', 'manual_end', 'pop_out', 'slide_end', 'end')
rows = []
for p in sorted(glob.glob(os.path.join(D, '*.json'))):
    d = json.load(open(p))
    if not isinstance(d, dict) or 'frames' not in d: continue
    mv = ' '.join(d.get('moves', [])); ev = d.get('events') or {}
    if not any(w in mv for w in ('grind', 'boardslide', 'noseslide', 'tailslide', 'fifty', 'five_o', 'manual', 'smith', 'crook', 'feeble')): continue
    t0 = [ev[k]['t'] for k in A if k in ev]; t1 = [ev[k]['t'] for k in B if k in ev]
    if not t0 or not t1: print('%-22s no lock or no end: %s' % (d['name'], list(ev))); continue
    a, b = min(t0), max(t1); K, H, S, TR = [], [], [], []
    for f in d['frames']:
        if not a <= f['t'] <= b: continue
        J = {k: np.array(v) for k, v in f['joints'].items()}; an = (J['ankle_l'] + J['ankle_r'])/2; l = J['pelvis'] - an
        fw = J['ankle_l'] - J['ankle_r']; fw[1] = 0; fw /= max(np.linalg.norm(fw), 1e-6); side = np.cross([0, 1, 0], fw)
        K.append((kn(J, 'l') + kn(J, 'r'))/2); H.append(np.linalg.norm(l)); S.append(abs(l @ side)); sp = J['neck'] - J['pelvis']; TR.append(np.degrees(np.arccos(sp[1]/np.linalg.norm(sp))))
    if len(K) < 3: continue
    rows.append((('manual' if 'manual' in mv and 'slide' not in mv and 'grind' not in mv else 'edge'), np.median(K), np.median(H), np.median(TR)))
    print('%-22s %s %-44s %.2f s, knees: half under %3.0f, least %3.0f, most %3.0f; ankles to pelvis %.2f m; beside them %.2f m; trunk over by %2.0f deg (%2.0f to %2.0f)' % (d['name'], d.get('grade'), mv[:44], b - a, np.median(K), min(K), max(K), np.median(H), np.median(S), np.median(TR), min(TR), max(TR)))
for w in ('edge', 'manual'):
    v = [r for r in rows if r[0] == w]
    if v: print('%-7s %2d cuts: knees half of them under %.0f (from %.0f to %.0f), ankles to pelvis half under %.2f m, trunk %.0f deg over (from %.0f to %.0f)' % (w, len(v), np.median([r[1] for r in v]), min(r[1] for r in v), max(r[1] for r in v), np.median([r[2] for r in v]), np.median([r[3] for r in v]), min(r[3] for r in v), max(r[3] for r in v)))
