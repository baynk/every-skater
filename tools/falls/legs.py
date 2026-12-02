#!/usr/bin/env python3
"""What legs do, picture by picture (60 a second): getting up, on foot to the board, on to it; the same for captured people (walking, jogging, stopping, getting up).

usage: .venv/bin/python -I tools/falls/legs.py refs            (people)
       .venv/bin/python -I tools/falls/legs.py OURS.json[,..]  (game/tests/t26_legs.gd)      [--worst N] [--list MEASURE]
Measures of a leg in a picture: kp  which way the knee points against the foot, round the line from hip to ankle (degrees, where the knee is 4 cm or more off it)
kh the same against the pelvis; hf the foot's heading against the pelvis's; fr the knee's rate (degrees a second); st how much a thigh or shin is too long (m);
jk how far a knee or an ankle is out of the middle of the pictures before and after it (m); tw thigh's turning (degrees a second).
Of a foot that stands (its sole within 2.5 cm of the ground, its slower end under half a metre a second): sl how far it has slid, sv how far it has turned.
Of a step: how high the sole comes, how far the knee bends, how long it takes, how far the foot goes."""
import json, os, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UP = np.array([0, 1.0, 0])


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def about(a, b, ax):
    """signed angle (degrees) from a to b about ax, both taken square to it"""
    a = a - ax * np.sum(a * ax, -1, keepdims=True); b = b - ax * np.sum(b * ax, -1, keepdims=True)
    return np.degrees(np.arctan2(np.sum(np.cross(a, b) * ax, -1), np.sum(a * b, -1)))


def wrap(a):
    return (a + 180) % 360 - 180


def measure(S):
    """S: dict of arrays (F,3): H0 H1 K0 K1 A0 A1 T0 T1, pel, chest, fwd; g (F,2); k (F) phase; dt. Adds per-leg arrays."""
    dt = S['dt']; F = len(S['pel']); M = {}
    lat = unit(S['H0'] - S['H1']) * [1, 0, 1]
    pyaw = np.degrees(np.arctan2(S['fwd'][:, 0], S['fwd'][:, 2]))
    for s in (0, 1):
        H, K, A, T = (S[n + str(s)] for n in 'HKAT')
        ax = unit(A - H)
        b = (K - H) - ax * np.sum((K - H) * ax, -1, keepdims=True)
        bend = np.linalg.norm(b, axis=1)
        ft = T - A
        fp = ft - ax * np.sum(ft * ax, -1, keepdims=True)
        kp = about(fp, b, ax) * (1 - 2 * s); kp[(bend < 0.04) | (np.linalg.norm(fp, axis=1) < 0.04)] = np.nan       # out is +
        fw = S['fwd']
        kh = about(fw, b, ax) * (1 - 2 * s); kh[bend < 0.04] = np.nan
        fyaw = np.degrees(np.arctan2(ft[:, 0], ft[:, 2])); flat = np.linalg.norm(ft[:, [0, 2]], axis=1) > 0.05
        hf = wrap(fyaw - pyaw) * (1 - 2 * s) * 1.0; hf = np.where(flat, hf, np.nan)
        fl = 180 - np.degrees(np.arccos(np.clip(np.sum(unit(H - K) * unit(A - K), -1), -1, 1)))
        fr = np.gradient(fl, dt)
        d = unit(K - H); tw = np.zeros(F); tw[1:] = np.degrees(np.arccos(np.clip(np.sum(d[1:] * d[:-1], -1), -1, 1))) / dt
        jk = np.zeros(F)
        for X in (K, A):
            jk[1:-1] = np.maximum(jk[1:-1], np.linalg.norm(X[1:-1] - 0.5 * (X[:-2] + X[2:]), axis=1))
        sole = np.minimum(A[:, 1] - S['ha'], T[:, 1] - S['ht']) - S['g'][:, s]
        vA = np.zeros(F); vT = np.zeros(F)
        vA[1:] = np.linalg.norm(np.diff(A[:, [0, 2]], axis=0), axis=1); vT[1:] = np.linalg.norm(np.diff(T[:, [0, 2]], axis=0), axis=1)
        sl_ = np.minimum(vA, vT)
        stand = (sole < 0.025) & (sl_ / dt < 0.5)
        # (over a gap of two pictures it is the same)
        sl = np.zeros(F); sv = np.zeros(F)
        i = 0; steps = []; last_end = None
        while i < F:
            if not stand[i]:
                i += 1; continue
            j = i
            while j + 1 < F and (stand[j + 1] or (j + 2 < F and stand[j + 2])):
                j += 1
            y0 = fyaw[i]; acc = 0.0
            for n in range(i + 1, j + 1):
                acc += sl_[n] if stand[n] else 0.0
                sl[n] = acc
                sv[n] = abs(wrap(fyaw[n] - y0)) if flat[n] and flat[i] else 0.0
            if last_end is not None and i - last_end > 4:
                a, b_ = last_end, i
                steps.append(dict(s=s, i0=a, i1=b_, secs=(b_ - a) * dt, high=float(np.max(sole[a:b_])), knee=float(np.max(fl[a:b_])), far=float(np.linalg.norm(A[b_, [0, 2]] - A[a, [0, 2]])),
                                  at_strike=float(fl[b_]), k=S['k'][(a + b_) // 2], reversals=0))
            last_end = j
            i = j + 1
        M[s] = dict(kp=kp, kh=kh, hf=hf, fl=fl, fr=fr, tw=tw, jk=jk, sole=sole, stand=stand, sl=sl, sv=sv, fyaw=fyaw, steps=steps, bend=bend,
                    st=np.maximum(np.abs(np.linalg.norm(K - H, axis=1) - S.get('ul', np.nan)), np.abs(np.linalg.norm(A - K, axis=1) - S.get('ll', np.nan))) if 'ul' in S else np.zeros(F))
    M['cross_k'] = np.sum((S['K0'] - S['K1']) * lat, -1); M['cross_a'] = np.sum((S['A0'] - S['A1']) * lat, -1)
    hh = S['pel'][:, 1] - np.minimum(S['g'][:, 0], S['g'][:, 1]); M['hips'] = hh
    v = np.zeros(F); v[1:] = np.linalg.norm(np.diff(S['pel'][:, [0, 2]], axis=0), axis=1) / dt; M['v'] = v
    M['pyaw_rate'] = np.abs(np.gradient(np.unwrap(np.radians(pyaw)), dt)) * 180 / np.pi
    return M


def ours(path):
    D = json.load(open(path)); out = []
    for f in D['falls']:
        R = f['rows']
        if len(R) < 10:
            continue
        P = np.array([r['p'] for r in R]).reshape(len(R), 10, 3)
        g = np.array([r['g'] for r in R]); g = np.where(g < -90, np.nan, g)
        for s in (0, 1):
            x = g[:, s]; ok = ~np.isnan(x)
            g[:, s] = np.interp(np.arange(len(x)), np.where(ok)[0], x[ok]) if ok.any() else 0
        k = []
        for r in R:
            kk = r['k']
            if kk == 'foot':
                kk = 'on' if r.get('hop', -1) >= 0 else ('pick' if r.get('carry', 0) in (1, 3) or r.get('mode') == 'pick' else 'go')
            k.append(kk)
        # (after he rolls again: how he steps on goes on)
        fwd = np.array([r['hf'] for r in R]) * [1, 0, 1]
        S = dict(name=f['name'], cut=f['cut'], t=np.array([r['t'] for r in R]), ft=np.array([r.get('ft', np.nan) for r in R]), dt=1 / 60., pel=P[:, 0], chest=P[:, 1], H0=P[:, 2], K0=P[:, 3], A0=P[:, 4], T0=P[:, 5], H1=P[:, 6], K1=P[:, 7], A1=P[:, 8], T1=P[:, 9],
                 fwd=unit(fwd), g=g, k=k, ha=0.097, ht=0.052, ul=D['ul'], ll=D['ll'], rows=R)
        out.append(S)
    return out


REFS = [('cmu_bvh/16_35.bvh', 0, 9, 'jog'), ('cmu_bvh/09_01.bvh', 0, 9, 'jog'), ('cmu_bvh/143_02.bvh', 0, 9, 'stop'), ('100style_bvh/Neutral_FW.bvh', 10, 70, 'walk'), ('koeln_bvh/Langsames_Gehen.bvh', 1, 12, 'walk'),
        ('cmu_bvh/140_09.bvh', 1.1, 4.55, 'up', 2.5), ('cmu_bvh/140_08.bvh', 1.5, 5.2, 'up', 2.6), ('cmu_bvh/140_01.bvh', 1.2, 4.45, 'up', 2.4), ('cmu_bvh/139_16.bvh', 1.2, 3.55, 'up', 2.1), ('cmu_bvh/139_18.bvh', 0.9, 4.7, 'up', 3.15)]


def refs():
    sys.path.insert(0, os.path.join(ROOT, 'tools', 'char'))
    from bvh import load, fk
    out = []
    for e in REFS:
        b = load(os.path.join(ROOT, 'assets_src', 'mocap', e[0])); X, R = fk(b, 1); N = b['names']
        def ix(*n):
            for a in n:
                if a in N:
                    return N.index(a)
            raise KeyError(n)
        J = dict(pel=ix('Hips'), chest=ix('Spine1', 'Chest4'))
        for s, l in ((0, 'Left'), (1, 'Right')):
            J['H%d' % s] = ix(l + 'UpLeg', l + 'Hip'); J['K%d' % s] = ix(l + 'Leg', l + 'Knee'); J['A%d' % s] = ix(l + 'Foot', l + 'Ankle'); J['T%d' % s] = ix(l + 'ToeBase', l + 'Toe')
        i = max(1, len(X) // 2)
        leg = np.linalg.norm(X[i, J['H0']] - X[i, J['K0']]) + np.linalg.norm(X[i, J['K0']] - X[i, J['A0']])
        X = X * (0.86 / leg)
        i0, i1 = max(2, int(e[1] / b['dt'])), min(len(X) - 1, int(e[2] / b['dt']))
        secs = (i1 - i0) * b['dt']; play = e[4] if len(e) > 4 else secs
        n = int(play * 60); at = np.linspace(i0, i1, n)
        S = dict(name=e[0].split('/')[1], k=[e[3]] * n, dt=1 / 60., t=np.arange(n) / 60.)
        from scipy.ndimage import gaussian_filter1d
        for j, c in J.items():
            Y = gaussian_filter1d(X[:, c], 0.010 / b['dt'], axis=0)            # (as the clips the game plays are smoothed)
            S[j] = np.stack([np.interp(at, np.arange(len(X)), Y[:, a]) for a in range(3)], 1)
        fwd = np.cross(S['H0'] - S['H1'], UP); S['fwd'] = unit(fwd * [1, 0, 1])
        lo = min(np.percentile(S['T0'][:, 1], 3), np.percentile(S['T1'][:, 1], 3)); la = min(np.percentile(S['A0'][:, 1], 3), np.percentile(S['A1'][:, 1], 3))
        S['g'] = np.zeros((n, 2)); S['ha'] = la; S['ht'] = lo
        out.append(S)
    return out


NAMES = ['kp', 'kh', 'hf', 'fr', 'tw', 'jk', 'st', 'sl', 'sv']


def table(L, label):
    kinds = []
    for S in L:
        for k in S['k']:
            if k not in kinds:
                kinds.append(k)
    print(label)
    for kd in kinds:
        if kd in ('ride', 'down'):
            continue
        row = {n: [] for n in NAMES}; kr = []; cr = []; n = 0; steps = []; hips = []
        for S in L:
            m = S['M']; sel = np.array([k == kd for k in S['k']])
            n += sel.sum()
            if not sel.any():
                continue
            for s in (0, 1):
                for nm in NAMES:
                    x = np.abs(m[s][nm]) if nm in ('kp', 'kh', 'hf', 'fr') else m[s][nm]
                    if nm in ('kp',):
                        x = np.where(m[s]['bend'] > 0.06, x, np.nan)
                    if nm == 'fr':
                        x = np.where(m[s]['stand'], x, np.nan)
                    if nm in ('sl', 'sv'):
                        x = np.where(m[s]['stand'], x, np.nan)
                    row[nm].append(x[sel])
                steps += [q for q in m[s]['steps'] if q['k'] == kd]
            kr.append(m['cross_k'][sel]); cr.append(m['cross_a'][sel]); hips.append(m['hips'][sel])
        f = lambda v, p: np.nanpercentile(np.concatenate(v), p)
        print(' %-5s %5d pictures' % (kd, n))
        for nm, u, d in (('kp', 'deg', 0), ('kh', 'deg', 0), ('hf', 'deg', 0), ('fr', 'deg/s', 0), ('tw', 'deg/s', 0), ('jk', 'mm', 1), ('st', 'mm', 1), ('sl', 'mm', 0), ('sv', 'deg', 0)):
            mul = 1000 if u == 'mm' else 1
            v = np.concatenate(row[nm]); v = v[~np.isnan(v)]
            if len(v) == 0:
                continue
            print('   %-3s half %6.*f  90 %6.*f  95 %6.*f  99 %6.*f  most %6.*f %s' % (nm, d, np.percentile(v, 50) * mul, d, np.percentile(v, 90) * mul, d, np.percentile(v, 95) * mul, d, np.percentile(v, 99) * mul, d, v.max() * mul, u))
        print('   knees apart least %.2f, 5%% under %.2f; ankles least %.2f, 5%% under %.2f' % (np.concatenate(kr).min(), f(kr, 5), np.concatenate(cr).min(), f(cr, 5)))
        if steps:
            a = lambda n_: np.array([q[n_] for q in steps])
            print('   %d steps: secs %.2f (%.2f to %.2f), sole up %.3f (%.3f to %.3f), knee bends %.0f (%.0f to %.0f), at strike %.0f, far %.2f (%.2f to %.2f)' % (len(steps), np.median(a('secs')), np.percentile(a('secs'), 10), np.percentile(a('secs'), 90), np.median(a('high')), np.percentile(a('high'), 10), np.percentile(a('high'), 90),
                  np.median(a('knee')), np.percentile(a('knee'), 10), np.percentile(a('knee'), 90), np.median(a('at_strike')), np.median(a('far')), np.percentile(a('far'), 10), np.percentile(a('far'), 90)))


LIMITS = [('knee against foot over 12 deg', lambda M, i, s: M[s]['bend'][i] > 0.06 and abs(M[s]['kp'][i]) > 12), ('over 35 deg', lambda M, i, s: M[s]['bend'][i] > 0.06 and abs(M[s]['kp'][i]) > 35), ('foot against hips over 25 deg', lambda M, i, s: abs(M[s]['hf'][i]) > 25 and M[s]['stand'][i]),
          ('over 45 deg', lambda M, i, s: abs(M[s]['hf'][i]) > 45 and M[s]['stand'][i]), ('knee over 500 deg/s, standing', lambda M, i, s: M[s]['stand'][i] and abs(M[s]['fr'][i]) > 500), ('foot slid over 3 cm', lambda M, i, s: M[s]['stand'][i] and M[s]['sl'][i] > 0.03),
          ('thigh over 500 deg/s', lambda M, i, s: M[s]['tw'][i] > 500), ('knee or ankle 12 mm out of its path', lambda M, i, s: M[s]['jk'][i] > 0.012), ('ankles crossed', lambda M, i, s: M['cross_a'][i] < 0), ('knees nearer than 6 cm', lambda M, i, s: M['cross_k'][i] < 0.06),
          ('both knees over 50 deg, standing', lambda M, i, s: M[s]['stand'][i] and M[0]['fl'][i] > 50 and M[1]['fl'][i] > 50)]


def limits(L):
    print('share of the pictures (both legs) over, in hundredths')
    for nm, kinds in (('getting up', ('up',)), ('on foot', ('go', 'pick', 'walk', 'jog', 'stop')), ('on to it', ('on',))):
        n = 0; c = [0] * len(LIMITS)
        for S in L:
            M = S['M']
            for i, k in enumerate(S['k']):
                if k in kinds:
                    for s in (0, 1):
                        n += 1
                        for j, (a, f) in enumerate(LIMITS):
                            c[j] += bool(f(M, i, s))
        if n:
            print('  %-10s %5d  ' % (nm, n // 2) + '; '.join('%s %.1f' % (LIMITS[j][0], 100. * c[j] / n) for j in range(len(LIMITS))))


if __name__ == '__main__':
    a = sys.argv[1]
    L = refs() if a == 'refs' else [S for p in a.split(',') for S in ours(p)]
    for S in L:
        S['M'] = measure(S)
    if '--short' not in sys.argv:
        table(L, a)
    limits(L)
