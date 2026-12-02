#!/usr/bin/env python3
"""How calm a camera is, out of game/tests/cam_move.gd's lines (sixty a second, as the game itself plays the tapes):
  cam_calm.py table NAME=DIR NAME=DIR ... [--only PART,PART] [--games SOLVESDIR]     a table, a column for every camera (and the games', of tools/measure/sfm.py's solves, where they have it)
  cam_calm.py worst DIR TAPE [N] [--beside DIR2]                 the worst moments of one tape: when, what he does, how it turned, and which of the filmer's parts was on
What the words mean (pictures in which he lies, is cut to or is not there yet are out of it; pieces of half a second and more):
  turns            deg/s the picture turns about the upright, smoothed over 50 ms (the games' the same: cam_motion.py)
  begins, ends     deg/s2: how suddenly it begins and ends to turn
  over N           % of the time it turns quicker than N deg/s
  there and back   times a minute it turns by 20 degrees and more one way and by 20 and more the other, both within two seconds
  other way        times a minute it turns by 20 degrees and more and then, however late, by 20 and more the other way
  tilts back and forth   times a minute it tilts over 12 deg/s one way and within 0.7 s the other
  round him        deg/s the lens goes round him (99 of 100)
  he in it         where he is in it, across, in halves of its width from the middle (95 of 100); across and up and down: how quickly he goes in it, in heights of it a second (95 of 100)
  bobs             times a minute the lens goes 0.3 m and more down and up again (or up and down) within a second: over him, where he rolls or grinds, and over the place, out of airs off walls
  against the stick   % of the time the stick is held as he rolls it turns by more than 10 deg/s the other way
  not behind       % of the time (he goes at 1.2 m/s and more, not in an air off a wall) it looks more than 60 degrees off the way he goes, for half a second and more
  jumps            times a minute the lens moves 0.2 m and more further in a picture than he does, or turns by 5 degrees and more in a picture
  cruise           he rolls on the level at 3 to 8 m/s, half a second and more: medians
  ground seen to   m ahead of the board: there the ground is a twentieth of the picture's height under the horizon
"""
import csv, glob, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cam_motion


def read(p):
    with open(p) as f:
        rows = list(csv.DictReader(f))
    return {k: (np.array([r[k] for r in rows]) if k == 'state' else np.array([float(r[k]) for r in rows])) for k in rows[0]}


def pieces(bad, least=30):
    out, i = [], 0
    while i < len(bad):
        j = i
        while j < len(bad) and not bad[j]:
            j += 1
        if j - i >= least:
            out.append((i, j))
        i = max(j, i + 1)
    return out


def turns(x, least):
    """(from, to, by) of the legs of a line, every one of `least` and more"""
    legs, lo, hi, at_lo, at_hi, way, start = [], x[0], x[0], 0, 0, 0, 0
    for i, v in enumerate(x):
        if v > hi:
            hi, at_hi = v, i
        if v < lo:
            lo, at_lo = v, i
        if way >= 0 and hi - v >= least:
            if way > 0 or hi - x[start] >= least:
                legs.append((start, at_hi, hi - x[start]))
            start, way, lo, at_lo, hi, at_hi = at_hi, -1, v, i, v, i
        elif way <= 0 and v - lo >= least:
            if way < 0 or x[start] - lo >= least:
                legs.append((start, at_lo, lo - x[start]))
            start, way, hi, at_hi, lo, at_lo = at_lo, 1, v, i, v, i
    e = len(x) - 1
    if abs(x[e] - x[start]) >= least:
        legs.append((start, e, x[e] - x[start]))
    return legs


def swings(x, least, within):
    n = 0
    legs = turns(x, least)
    for (a, b, p), (c, d, q) in zip(legs, legs[1:]):
        if p * q < 0 and d - quick_start(x, a, b, least) <= within + (d - quick_end(x, c, d, least)):
            n += 1
    return n, sum(1 for (a, b, p), (c, d, q) in zip(legs, legs[1:]) if p * q < 0)


def quick_start(x, a, b, least):
    """the last picture of a leg from which it still is `least` to its end"""
    i = b
    while i > a and abs(x[b] - x[i]) < least:
        i -= 1
    return i


def quick_end(x, c, d, least):
    i = c
    while i < d and abs(x[i] - x[c]) < least:
        i += 1
    return i


def rates(segs, hz):
    """what can be said of a camera from how it turns and tilts alone (segs: pan and tilt in degrees)"""
    W = np.concatenate([np.abs(cam_motion.smooth(np.gradient(p) * hz, hz)) for p, _ in segs])
    A = np.concatenate([np.abs(np.gradient(cam_motion.smooth(np.gradient(p) * hz, hz)) * hz) for p, _ in segs])
    P = np.concatenate([np.abs(cam_motion.smooth(np.gradient(t) * hz, hz)) for _, t in segs])
    m = sum(len(p) for p, _ in segs) / hz / 60.0
    sw = [swings(p, 20.0, int(2 * hz)) for p, _ in segs]
    bf = sum(cam_motion.back_and_forth(cam_motion.smooth(np.gradient(t) * hz, hz), hz, 12.0) for _, t in segs)
    q = lambda a, k: float(np.percentile(a, k))
    return [('minutes', m), ('turns, middle', q(W, 50)), ('turns, 95 of 100', q(W, 95)), ('turns, 99 of 100', q(W, 99)), ('turns, most', float(W.max())), ('over 60 %', 100 * (W > 60).mean()), ('over 90 %', 100 * (W > 90).mean()), ('over 120 %', 100 * (W > 120).mean()),
            ('over 180 %', 100 * (W > 180).mean()), ('begins, ends 95 of 100', q(A, 95)), ('begins, ends 99 of 100', q(A, 99)), ('there and back /min', sum(a for a, _ in sw) / m), ('other way /min', sum(b for _, b in sw) / m), ('tilts, 95 of 100', q(P, 95)), ('tilts, 99 of 100', q(P, 99)), ('tilts back and forth /min', bf / m)]


def measure(files):
    S, R, N = [], [], {'t': 0.0, 'bob_him': 0, 'bob': 0, 'jump': 0, 'off': 0, 'goes': 0, 't_ride': 0.0, 'offs': 0, 'held': 0, 'against': 0}
    X, XV, YV, B = [], [], [], []
    C = {k: [] for k in ('height', 'distance', 'pitch', 'horizon', 'head', 'feet', 'seen', 'fov')}
    for p in files:
        x = read(p)
        if 'hx' not in x:
            x['hx'], x['hy'], x['hz'] = x['px'], x['py'] + 1.3, x['pz']
        way = np.degrees(np.arctan2(x['vx'], x['vz']))
        sp = np.hypot(x['vx'], x['vz'])
        eye = np.stack([x['ex'], x['ey'], x['ez']], 1)
        him = np.stack([x['px'], x['py'], x['pz']], 1)
        for a, b in pieces(x['cut'] > 0):
            y = np.degrees(np.unwrap(np.radians(x['yaw'][a:b])))
            S.append((y, x['pitch'][a:b]))
            R.append(np.abs(x['roll'][a:b]))
            N['t'] += (b - a) / 3600.0
            k = slice(a, b)
            tn2 = 2 * np.tan(np.radians(x['fov'][k]) / 2)
            bear = np.arctan2(x['px'][k] - x['ex'][k], x['pz'][k] - x['ez'][k])
            off_mid = (bear - np.radians(y) + np.pi) % (2 * np.pi) - np.pi
            cx = -np.tan(np.clip(off_mid, -1.3, 1.3)) / tn2
            cy = 0.5 - np.tan(np.arctan2(x['py'][k] + 0.9 - x['ey'][k], np.hypot(x['px'][k] - x['ex'][k], x['pz'][k] - x['ez'][k])) - np.radians(x['pitch'][k])) / tn2
            X.append(np.abs(cx) / (16 / 18))
            XV.append(np.abs(cam_motion.smooth(np.gradient(cx) * 60, 60.0)))
            YV.append(np.abs(cam_motion.smooth(np.gradient(cy) * 60, 60.0)))
            B.append(np.abs(cam_motion.smooth(np.gradient(np.degrees(np.unwrap(bear))) * 60, 60.0)))
            held = (np.abs(x['stick'][a:b]) > 0.2) & (x['state'][a:b] == 'RIDE') & (x['upy'][a:b] > 0.9)
            wy = cam_motion.smooth(np.gradient(y) * 60, 60.0)
            N['held'] += int(held.sum())
            N['against'] += int((held & (wy * np.sign(x['stick'][a:b]) > 10.0)).sum())
            de = np.linalg.norm(np.diff(eye[a:b], axis=0), axis=1)
            dh = np.linalg.norm(np.diff(him[a:b], axis=0), axis=1)
            v = np.stack([np.cos(np.radians(x['pitch'][a:b])) * np.sin(np.radians(y)), np.sin(np.radians(x['pitch'][a:b])), np.cos(np.radians(x['pitch'][a:b])) * np.cos(np.radians(y))], 1)
            an = np.degrees(np.arccos(np.clip((v[1:] * v[:-1]).sum(1), -1, 1)))
            N['jump'] += int(((de - dh > 0.20) | (an > 5.0)).sum())
            air = (x['state'][a:b] == 'AIR') & (x['vert'][a:b] > 0)
            for c, d in pieces(air):
                N['bob'] += swings(x['ey'][a + c:a + d], 0.3, 60)[0]
            rolls = ~np.isin(x['state'][a:b], ['RIDE', 'GRIND'])
            for c, d in pieces(rolls):
                N['bob_him'] += swings((x['ey'] - x['py'])[a + c:a + d], 0.3, 60)[0]
                N['t_ride'] += (d - c) / 3600.0
            goes = (sp[a:b] > 1.2) & ~air
            off = goes & (np.abs((way[a:b] - x['yaw'][a:b] + 180) % 360 - 180) > 60)
            N['goes'] += int(goes.sum())
            for c, d in pieces(~off, 30):
                N['off'] += d - c
                N['offs'] += 1
            lev = (x['state'][a:b] == 'RIDE') & (x['upy'][a:b] > 0.985) & (sp[a:b] > 3) & (sp[a:b] < 8) & (x['manual'][a:b] == 0)
            for c, d in pieces(~lev):
                i = np.arange(a + c + 15, a + d)
                tn = np.tan(np.radians(x['fov'][i]) / 2)
                h = x['ey'][i] - x['py'][i]
                far = np.hypot(x['ex'][i] - x['px'][i], x['ez'][i] - x['pz'][i])
                pit = np.radians(x['pitch'][i])
                row = lambda up: 0.5 - np.tan(up - pit) / (2 * tn)
                hd = np.hypot(x['ex'][i] - x['hx'][i], x['ez'][i] - x['hz'][i])
                C['height'].append(h); C['distance'].append(far); C['pitch'].append(x['pitch'][i]); C['fov'].append(x['fov'][i])
                C['horizon'].append(row(np.zeros(len(i)))); C['feet'].append(row(np.arctan2(-h, far))); C['head'].append(row(np.arctan2(x['hy'][i] + 0.14 - x['ey'][i], hd)))
                # (row - horizon = 0.05: tan(pitch) is small: solved by steps)
                g = np.linspace(0.5, 80, 400)
                for q in range(0, len(i), 15):
                    r = 0.5 - np.tan(np.arctan2(-h[q], far[q] + g) - pit[q]) / (2 * tn[q])
                    ok = r - (0.5 - math.tan(-pit[q]) / (2 * tn[q])) >= 0.05
                    C['seen'].append(np.array([g[ok].max() if ok.any() else 0.0]))
    R = np.concatenate(R)
    m = N['t']
    q = lambda a, k: float(np.percentile(np.concatenate(a), k))
    c = {k: (float(np.median(np.concatenate(v))) if v else float('nan')) for k, v in C.items()}
    return rates(S, 60.0) + [('round him, 99 of 100', q(B, 99)), ('he in it, across', q(X, 95)), ('he goes across', q(XV, 95)), ('he goes up and down', q(YV, 95)), ('bobs over him /min', N['bob_him'] / max(N['t_ride'], 1e-9)), ('bobs /min', N['bob'] / m),
            ('roll, 99 of 100', float(np.percentile(R, 99))), ('roll, most', float(R.max())), ('against the stick %', 100.0 * N['against'] / max(N['held'], 1)), ('not behind %', 100.0 * N['off'] / max(N['goes'], 1)), ('not behind, times /min', N['offs'] / m), ('jumps /min', N['jump'] / m),
            ('cruise: height m', c['height']), ('cruise: distance m', c['distance']), ('cruise: pitch deg', c['pitch']), ('cruise: lens deg', c['fov']), ('cruise: horizon row', c['horizon']), ('cruise: head row', c['head']), ('cruise: feet row', c['feet']), ('cruise: ground seen to m', c['seen'])]


def table(args):
    only = args[args.index('--only') + 1] if '--only' in args else ''
    cols = [a.split('=', 1) for a in args if '=' in a]
    T = []
    for name, d in cols:
        f = sorted(glob.glob(os.path.join(d, '*.csv')))
        f = [p for p in f if only == '' or any(os.path.basename(p).startswith(o) for o in only.split(','))]
        T.append(dict(measure(f)))
    if '--games' in args:
        g = args[args.index('--games') + 1]
        for part in ('thps34', 'thps12'):
            cols.append([part, ''])
            T.append(dict(rates([(q['pan'], q['tilt']) for q in cam_motion.games(g, part=part)], 30.0)))
    print('%-26s' % ('' if only == '' else only) + ''.join('%10s' % n for n, _ in cols))
    for k in T[0]:
        print('%-26s' % k + ''.join('%10.2f' % t[k] if k in t else '%10s' % '-' for t in T))


def worst(args):
    d, tape = args[0], args[1]
    n = int(args[2]) if len(args) > 2 and args[2].isdigit() else 10
    x = read(os.path.join(d, tape + '.csv'))
    o = read(os.path.join(args[args.index('--beside') + 1], tape + '.csv')) if '--beside' in args else None
    y = np.degrees(np.unwrap(np.radians(x['yaw'])))
    r = np.abs(np.gradient(y)) * (x['cut'] == 0)
    e = np.abs(np.gradient(x['ey'] - x['py']))* (x['cut'] == 0)
    win = 72
    path = np.convolve(r, np.ones(win), 'valid')
    net = np.abs(y[win - 1:] - y[:-win + 1])[:len(path)]
    cut = np.convolve((x['cut'] > 0).astype(float), np.ones(win), 'valid')
    # how far it turns in 1.2 s, what it takes back of that counts twice, and the quickest tenth of a second
    top = np.array([np.convolve(r[i:i + win], np.ones(6) / 6, 'valid').max() * 60 for i in range(len(path))])
    s = path + (path - net) + 0.25 * top
    s[cut > 0] = 0
    out = []
    while len(out) < n:
        i = int(np.argmax(s))
        if s[i] <= 0:
            break
        out.append(i)
        s[max(0, i - 90):i + 90] = 0
    for i in sorted(out):
        a, b = i, i + win
        on = [k for k in ('speed_w', 'push_w', 'one_t', 'crest_in', 'blind', 'stood', 'air_on', 'seek_on', 'put_t', 'in_drop', 'over_t') if k in x and x[k][a:b].max() > 0.15]
        hop = 'hop ' if 'hopped' in x and x['hopped'][a:b].min() < 1.0 else ''
        st = []
        for q in x['state'][a:b]:
            if not st or st[-1] != q:
                st.append(q)
        side = ''
        if o is not None and len(o['yaw']) >= b:
            oy = np.degrees(np.unwrap(np.radians(o['yaw'][a:b])))
            side = ' | beside: turns %.0f in all, %.0f net, quickest %.0f' % (np.abs(np.diff(oy)).sum(), abs(oy[-1] - oy[0]), np.convolve(np.abs(np.diff(oy)), np.ones(6) / 6, 'valid').max() * 60)
        print('%6.1f s  %-22s %4.1f m/s  turns %3.0f in all, %3.0f net, quickest %3.0f deg/s, lens %.2f to %.2f m over him, bias %.0f%s | on: %s%s' % (a / 60, '>'.join(st)[:22], np.hypot(x['vx'][a:b], x['vz'][a:b]).mean(), np.abs(np.diff(y[a:b])).sum(), abs(y[b - 1] - y[a]), np.convolve(np.abs(np.diff(y[a:b])), np.ones(6) / 6, 'valid').max() * 60,
              (x['ey'] - x['py'])[a:b].min(), (x['ey'] - x['py'])[a:b].max(), np.degrees(np.abs(x['bias'][a:b]).max()) if 'bias' in x else 0, side, hop, ' '.join(on)))


if __name__ == '__main__':
    {'table': table, 'worst': worst}[sys.argv[1]](sys.argv[2:])
