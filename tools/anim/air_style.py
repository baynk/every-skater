#!/usr/bin/env python3
"""What three blind judges asked of the big airs (rounds/02/airs_judges/verdicts.md, Nov 27), as numbers, read from a dump of whole airs (game/tests/air_dump.gd).

    .venv/bin/python -I tools/anim/air_style.py DUMP.json [DUMP.json ...] [--course grab ...]

free arm: how long it is over 65 degrees (straight up), how long over the shoulder at all, how often it is thrown (tops of its height over the horizon that stand 25 degrees out of what is
before and after), how near the hand comes to the face and how far it crosses the chest, its height and its way round him in the middle of the hold. peak: how far the body is from what it
was as the hand arrived, when it is furthest, how long it stays within a tenth of that. legs: the difference between the knees. twist: shoulders against hips. board: how far its deck is
from level, and how far off what the wall gives it. trunk: how far over. looks: angle between where the head faces and where he comes down, with the same of the chest. ends: how he
is a tenth of a second before the wheels. --course prints the arm picture by picture."""
import json, math, sys
import numpy as np

FRONT = {'indy': 'R', 'stale': 'R', 'tail': 'R', 'crail': 'R', 'melon': 'L', 'method': 'L', 'mute': 'L', 'nose': 'L', 'lien': 'L'}     # the hand that holds (regular: left is the front one)
JS = ['HIPS', 'CHEST', 'HEAD', 'LUA', 'LLA', 'LH', 'RUA', 'RLA', 'RH', 'LLL', 'RLL', 'LF', 'RF', 'B0', 'B1']


def qr(q, v):
    u = np.array(q[:3]); v = np.array(v, float); t = 2 * np.cross(u, v); return v + q[3] * t + np.cross(u, t)


def ang(a, b):
    return math.degrees(math.acos(max(-1, min(1, float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))))))


def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return [aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz]


def knee(f, s):
    a, b, c = (np.array(f[s + x]) for x in ('UL', 'LL', 'F'))
    return ang(a - b, c - b)


def read(v, grab):
    """the numbers of one air"""
    fr = v['frames']; o = []
    s = 'L' if FRONT.get(grab, 'R') == 'R' else 'R'      # the free side
    for f in fr:
        P = {k: np.array(f[k]) for k in JS + ['NECK', 'LUL', 'RUL']}
        qc = qmul(f['q'][3], f['q'][1]); qh = qmul(f['q'][3], f['q'][0])
        fwd = qr(qc, (0, 0, 1)); side = qr(qc, (1 if s == 'L' else -1, 0, 0)); cup = qr(qc, (0, 1, 0))
        arm = P[s + 'H'] - P[s + 'UA']; full = np.linalg.norm(P[s + 'LA'] - P[s + 'UA']) + np.linalg.norm(P[s + 'H'] - P[s + 'LA'])
        el = math.degrees(math.asin(max(-1, min(1, arm[1] / np.linalg.norm(arm)))))
        # (round him under the sky: 0 straight out of the free shoulder, + to the front, - behind)
        up = np.array([0, 1.0, 0]); sx = side - up * side[1]; fx = fwd - up * fwd[1]
        if np.linalg.norm(sx) > np.linalg.norm(fx) : sx = sx / np.linalg.norm(sx); fx = np.cross(sx, up) * (1 if np.dot(np.cross(sx, up), fwd) > 0 else -1)
        else: fx = fx / np.linalg.norm(fx); sx = np.cross(up, fx); sx = sx * (1 if np.dot(sx, side) > 0 else -1)
        az = math.degrees(math.atan2(float(np.dot(arm, fx)), float(np.dot(arm, sx))))
        face = P['HEAD'] + np.array(fwd) * 0.0
        rel = P[s + 'H'] - P['CHEST']
        fb = P['B1'] - P['B0']; bq = None
        # the deck's up: the board's turn is told in the dump (C, board_local)
        C = qmul(f['q'][3], qmul(f['q'][2], f['q'][4])) ; bup = qr(C, (0, 1, 0)); Cu = qr(qmul(f['q'][3], f['q'][2]), (0, 1, 0))
        shl = P['LUA'] - P['RUA']; hpl = P['LUL'] - P['RUL']; sp = P['NECK'] - P['HIPS']; sp = sp / np.linalg.norm(sp)
        tw = ang(shl - sp * np.dot(shl, sp), hpl - sp * np.dot(hpl, sp))
        pl = lambda a, b: (math.degrees(math.atan2(a, abs(b))), math.hypot(a, b) / full)
        sd = pl(arm[1], arm[2]); ft = pl(arm[1], arm[0])
        lk = ck_ = 0.0
        if 'lp' in f: to = np.array(f['lp']) - P['HEAD']; lk = ang(qr(f['hq'], (0, 0, 1)), to); qi_ = [-qc[0], -qc[1], -qc[2], qc[3]]; n_ = qr(qi_, to); ck_ = math.degrees(math.atan2(n_[0], n_[2]))
        o.append(dict(look=lk, lchest=ck_, sv=sd[0] > 65 and sd[1] > .5, fv=ft[0] > 65 and ft[1] > .5, t=f['t'], lt=f['land_t'], gw=f['gw'], el=el, az=az, ext=np.linalg.norm(arm) / full, head=float(np.linalg.norm(P[s + 'H'] - P['HEAD'])), cross=float(np.dot(rel, side)), front=float(np.dot(rel, fwd)),
                      kl=knee(f, 'L'), kr=knee(f, 'R'), tw=tw, trunk=ang(sp, up), deck=ang(bup, up), wall=ang(Cu, up), off=ang(bup, Cu), P=P, qh=qh, high=float(P[s + 'H'][1] - P[s + 'UA'][1]), headh=float(P[s + 'H'][1] - P['HEAD'][1])))
    return o


def local(a):
    """the joints about the hips, in the hips' frame"""
    q = a['qh']; qi = [-q[0], -q[1], -q[2], q[3]]
    return np.array([qr(qi, a['P'][k] - a['P']['HIPS']) for k in JS])


def world(a):
    return np.array([a['P'][k] - a['P']['HIPS'] for k in JS])


def tops(x, least=25.0):
    """how many times it goes up by so much and comes down again by so much"""
    n = 0; lo = x[0]; hi = None; ext = x[0]; up = True; lo = ext
    hi = -999
    for v in x:
        if up:
            hi = max(hi, v)
            if hi - v > least and hi - lo > least: n += 1; up = False; lo = v
            elif hi - lo <= least: lo = min(lo, v) if v < lo else lo
        else:
            lo = min(lo, v)
            if v - lo > least: up = True; hi = v
    return n


def numbers(v, grab):
    o = read(v, grab); T = o[-1]['t']; dt = 1 / 60.0
    hold = [a for a in o if a['gw'] > 0.95 and a['lt'] > 0.26]
    if len(hold) < 20: return None, o
    r = {}
    mid = hold[int(len(hold) * .35):int(len(hold) * .75)]
    r['over65'] = sum(a['el'] > 65 for a in o) * dt
    r['sv'] = sum(a['sv'] for a in o) * dt; r['fv'] = sum(a['fv'] for a in o) * dt
    r['overhead'] = sum(a['headh'] > 0.10 for a in o) * dt
    r['throws'] = tops([a['el'] for a in o if a['t'] > 0.12 and a['lt'] > 0.02])
    r['face'] = min(a['head'] for a in hold); r['face_t'] = sum(a['head'] < 0.30 for a in hold) * dt
    r['cross'] = min(a['cross'] for a in hold)
    r['el'] = float(np.median([a['el'] for a in mid])); r['az'] = float(np.median([a['az'] for a in mid])); r['ext'] = float(np.median([a['ext'] for a in mid])); r['headh'] = float(np.median([a['headh'] for a in mid]))
    a0 = local(hold[int(min(6, len(hold) - 1))]); d = [float(np.sqrt(np.mean(np.sum((local(a) - a0) ** 2, 1)))) for a in hold]
    k = int(np.argmax(d)); r['peak'] = d[k]; r['peak_u'] = hold[k]['t'] / T; r['early'] = float(np.mean([x for a, x in zip(hold, d) if 0.38 <= a['t'] <= 0.48])) if any(0.38 <= a['t'] <= 0.48 for a in hold) else 0
    r['near'] = sum(x > 0.88 * d[k] for x in d) * dt
    pk = [a for a in hold if abs(a['t'] - hold[k]['t']) <= 0.10] 
    r['knees'] = float(np.median([a['kl'] - a['kr'] for a in mid])); r['twist'] = float(np.median([a['tw'] for a in mid])); r['deck'] = float(np.median([a['deck'] for a in mid])); r['trunk'] = float(np.median([a['trunk'] for a in mid])); r['off'] = float(np.median([a['off'] for a in mid]))
    r['look'] = float(np.median([a['look'] for a in o if a['t'] > .62 * T and a['lt'] > .22]))
    e = [a for a in o if a['lt'] >= 0.22]; r['knee23'] = (e[-1]['kl'] + e[-1]['kr']) / 2
    return r, o


if __name__ == '__main__':
    args = sys.argv[1:]; course = []
    if '--course' in args: i = args.index('--course'); course = args[i + 1:]; args = args[:i]
    for fn in args:
        d = json.load(open(fn)); print(fn)
        ends = {}
        for k, v in d.items():
            g = k.split()[0]
            if g not in FRONT or (len(k.split()) > 1 and k.split()[1] != '0' and not course): continue
            r, o = numbers(v, g)
            if r is None: print(k, 'no hold'); continue
            if not course or k in course or g in course:
                print('%-9s arm: over 65 deg %.2f s (seen along the coping %.2f, from the ramp %.2f), hand over the head %.2f s, throws %d, face %.2f m (under .30 for %.2f s), across %+.2f; in the hold %+3.0f up %+4.0f round ext %.2f | peak %.2f m at %.2f of the air (0.43 s: %.2f), near it %.2f s | knees %+3.0f twist %2.0f board off %2.0f deck %2.0f trunk %2.0f | knees .23 before %3.0f look %3.0f' % (k, r['over65'], r['sv'], r['fv'], r['overhead'], r['throws'], r['face'], r['face_t'], r['cross'], r['el'], r['az'], r['ext'], r['peak'], r['peak_u'], r['early'], r['near'], r['knees'], r['twist'], r['off'], r['deck'], r['trunk'], r['knee23'], r['look']))
                if course:
                    for a in o[::4]: print('    %.2f lt %.2f gw %.2f el %+3.0f az %+4.0f ext %.2f head %.2f headh %+.2f cross %+.2f | knees %3.0f %3.0f tw %2.0f trunk %2.0f deck %2.0f wall %2.0f look %3.0f (landing %+4.0f round the chest)' % (a['t'], a['lt'], a['gw'], a['el'], a['az'], a['ext'], a['head'], a['headh'], a['cross'], a['kl'], a['kr'], a['tw'], a['trunk'], a['deck'], a['wall'], a['look'], a['lchest']))
            for nm, lt in (('0.10', 0.10), ('0.02', 0.02)):
                e = [a for a in o if a['lt'] >= lt]
                ends.setdefault(nm, {})[k] = world(e[-1])
        for nm in ends:
            ks = list(ends[nm]); w = []
            for i in range(len(ks)):
                for j in range(i + 1, len(ks)): w.append((float(np.sqrt(np.mean(np.sum((ends[nm][ks[i]] - ends[nm][ks[j]]) ** 2, 1)))), ks[i], ks[j]))
            w.sort(); print('  ends %s s before: nearest two %s' % (nm, ', '.join('%s-%s %.3f' % (a, b, x) for x, a, b in w[:4])), ' middle %.3f' % w[len(w) // 2][0] if w else '')
