#!/usr/bin/env python3
"""Whole big airs without the engine: what game/src/anim/big_air.gd makes of the bodies in big_air_keys.py on the frames of a real air (a dump of game/tests/air_dump.gd by side: bk, fr, fk), sprung
as it is there, with the free arm, the head, and the measures of t94. Not exact (no walls, no knees in the way, the board is not pulled to the hand): what it is for is drawing ten of them in a second.

    .venv/bin/python -I tools/anim/big_air_play.py DUMP_STEM OUT.jpg case ...      case: grab.side[.case of another dump], as indy.bk; "all.bk"; DUMP_STEM_bk.json etc. are the frames
"""
import importlib.util, json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sp = importlib.util.spec_from_file_location('k', os.path.join(HERE, 'big_air_keys.py')); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
qr, qm, qi, q_ax, slerp, arc, ss, euler, eul, mix = m.qr, m.qm, m.qi, m.q_ax, m.slerp, m.arc, m.ss, m.euler, m.eul, m.mix
UP = np.array([0, 1.0, 0])
FROM, ROOM, FLAT, NECK = .60, .39, 1.14, 74.0


def log(q):
    q = -q if q[3] < 0 else q; v = q[:3]; l = np.linalg.norm(v)
    return v * 2 if l < 1e-6 else v * (2 * math.atan2(l, q[3]) / l)
def expq(v):
    a = np.linalg.norm(v)
    return np.array([0, 0, 0, 1.0]) if a < 1e-9 else np.array([*(v / a * math.sin(a / 2)), math.cos(a / 2)])
def spring(x, v, goal, half, dt):
    y = 4 * .69314718 / (half + 1e-5) / 2; j0 = x - goal; j1 = v + j0 * y; e = math.exp(-y * dt)
    return e * (j0 + j1 * dt) + goal, e * (v - j1 * y * dt)
def follow(x, v, goal, gv, half, dt, amax):
    e = x - (goal - gv * dt); hl = max(half, 1.386294 / math.sqrt(amax / max(np.linalg.norm(e), 1e-4))); a, b = spring(e, v - gv, np.zeros(3), hl, dt); return goal + a, b + gv
def follow_q(x, v, goal, gv, half, dt, amax):
    was = qm(expq(-gv * dt), goal); e = log(qm(x, qi(was))); hl = max(half, 1.386294 / math.sqrt(amax / max(np.linalg.norm(e), 1e-4))); a, b = spring(e, v - gv, np.zeros(3), hl, dt); q = qm(expq(a), goal); return q / np.linalg.norm(q), b + gv
def lim(v, l): n = np.linalg.norm(v); return v if n <= l else v * (l / n)
def sgn_ang(a, b, ax): return math.atan2(float(np.dot(np.cross(a, b), ax)), float(np.dot(a, b)))
def ang(a, b): return math.acos(max(-1, min(1, float(np.dot(a, b) / np.linalg.norm(a) / np.linalg.norm(b)))))


def shape(q, long, arrive=.22): return m.shape(q, long, arrive)


def lag(q, side): return 0 if side == 'fk' else 12 * math.sin(math.pi * min(1, max(0, q))) * (1 if side == 'bk' else -1)
def led_round(KS, sh, h):
    """from one body to the next the board is led round him, not through his hips: as far from them as it is at the two ends"""
    l = [float(np.linalg.norm(np.array(k['hips'], float) - np.array(k.get('boff', (0, 0, 0)), float))) for k in KS[:3]]; want = l[0] + (l[1] - l[0]) * sh[0]; want += (l[2] - want) * sh[1]
    d = h['hips'] - h['boff']; n = float(np.linalg.norm(d))
    return h['hips'] - d * min(want / n, 2.5) if .04 < n < want else h['boff']
def turned(x, all_, dr):
    """the way he turns, and not back against it (what he comes down to goes by behind him in a frontside air)"""
    return x - 2*math.pi*np.sign(x) if all_ > 100 and abs(x) > 1.2 and np.sign(x) != -dr else x
def body_set(g, side):
    return m.K.get('%s %s' % (g, side), m.K[g]) if g else None


def play(grab, side, v, every=1):
    fr = v['frames']; dt = 1 / 60.0; T = fr[-1]['t']; press = next((f['t'] for f in fr if f['down'] > 0), None) if grab else None
    all_ = 180.0 if side != 'fk' else 0.0; dr = {'bk': 1, 'fr': -1, 'fk': 1}[side]
    HOLD_TO, ARRIVE = m.HOLD_TO.get(grab, .24), m.ARRIVE.get(grab, .27); KS = body_set(grab, side); FR = m.FREE.get('%s %s' % (grab, side), m.FREE.get(grab)) if grab else None
    kh = kqh = kqc = None; gh0 = None; qmost = 0.0; gb = 0.0; gc = 0.0; look = np.zeros(2); look_on = False; lside = 0; lookw = None; au = [None, None]; out = []
    for i, f in enumerate(fr):
        a = f['t']; L = max(f['land_t'], 0.0); u = min(1, a / T); F = qm(np.array(f['q'][3]), np.array(f['q'][2]))
        sky = qr(qi(F), UP); ax = np.cross(UP, sky); tilt = np.array([0, 0, 0, 1.0])
        if np.linalg.norm(ax) > .05: tilt = q_ax(ax, math.degrees(min(.20, .15 * ang(UP, sky)) * ss(.06, .40, u) * ss(.97, .62, u)))
        long = max(T - HOLD_TO - press, .3) if press is not None else 0; gl = 0; hq = 0; gw = 0; gto = 0
        if press is not None and a >= press:
            gl = a - press; hq = min(1, gl / long); gto = m.minjerk(gl / (.85*ARRIVE)) if L > HOLD_TO else 0.0; gw = m.minjerk(gl / ARRIVE) if L > HOLD_TO else 0.0
            if hq > 0 and all_ < 40 and grab in m.SWING: tilt = qm(tilt, q_ax(UP, m.SWING[grab] * ss(.16, .68, hq) * ss(.2, .55, long) * ss(1.0, .72, hq)))
        gb += (gto - gb) * (1 - math.exp(-dt / (.030 if gto > gb else m.LET_GO))); gc = gb if gb > gc else gc + (gto - gc) * (1 - math.exp(-dt / m.CHEST_LATE)); gc = max(gc, gb)
        Kq = qm(F, tilt); Ki = qi(Kq); sh = shape(hq, long, ARRIVE); wait = L <= HOLD_TO; pu = m.pulls(hq, long, ARRIVE)*gw if press is not None and a >= press else 0.0
        p = m.course(a, T, L); boff = np.array((0, .05 * ss(.10, .26, a) * ss(.10, .34, L), 0)); work = np.array([0, 0, 0, 1.0])
        if grab and press is not None and a > press + .1 and len(KS) > 3:
            lf_ = .85 * ss(.44, .20, L); dh_ = np.array(KS[3]['hips'], float) - np.array(m.K['air'][4]['hips'], float); dh_[1] = 0; h_ = p['hips'] + dh_ * lf_; p = mix(p, KS[3], lf_); p['hips'] = h_
        if side != 'fk': p['qcr'] = qm(p['qcr'], q_ax((1, 0, 0), -15 * ss(.52, .28, L)))
        if gb > .005:
            h = mix(mix(KS[0], KS[1], sh[0]), KS[2], sh[1]); h['boff'] = led_round(KS, sh, h); p0 = p; p = mix(p, h, gb); p['qcr'] = slerp(p0['qcr'], h['qcr'], max(gc, ss(0, .5, gl/ARRIVE) if gl > 0 and L > HOLD_TO else 0))
            e = [np.array(KS[j]['board'], float) for j in range(3)]; e = (e[0] + (e[1] - e[0]) * sh[0]); e = e + (np.array(KS[2]['board'], float) - e) * sh[1]; e += np.clip((np.array(KS[1]['board'], float) - np.array(KS[0]['board'], float))*m.PULLS*pu, -m.PULLS_MOST, m.PULLS_MOST); e[1] += lag(qmost, side)
            work = slerp(work, eul((e[1], e[0], e[2])), gto if L > HOLD_TO else gb); boff = boff * (1 - gb) + h['boff'] * gb
            # (from what he held to what he has in the air his hips go round the board, not down on it)
            d_ = np.array(p['hips'], float) - boff; n_ = float(np.linalg.norm(d_)); want = float(np.linalg.norm(p0['hips'])); want += (float(np.linalg.norm(np.array(h['hips'], float) - h['boff'])) - want) * gb
            if .05 < n_ < want: p['hips'] = boff + d_ * min(want / n_, 1.5)
            if side != 'fk': p['hips'] = boff + (np.array(p['hips'], float) - boff)*(1 - m.PULLS_IN*pu)
        # shoulders ahead of the turn
        wd = np.zeros(2)
        if all_ > 40:
            q_ = max(0.0, 1 - f['sim'][2] / all_) if a > .05 else 0.0; qmost = max(qmost, q_); am = -40 * ss(0, .13, a) * dr
            wd = np.array([.48 * m.along(max(0, qmost - .10)), m.along(qmost)]) * am
        else: wd = np.array([-6 * math.sin(2 * math.pi * (u - .12)), 15 * math.sin(2 * math.pi * (u - .04))]) * ss(0, .13, a) * ss(.02, .2, L)
        wd_ = wd.copy(); gh = np.array(p['hips'], float) + qr(qi(tilt), np.array((0, .10 * ss(.08, .3, a) * ss(.1, .4, L) * (.5 + .5 * gw), 0))); qb = qm(tilt, work); Bo = boff + np.array((0, .10 * ss(.08, .3, a) * ss(.1, .4, L) * gb, 0))      # (board and hips are lifted together: rider_animator, lift)
        at = None
        if grab:
            s, gp = m.GRAB[grab]; at = qr(qi(tilt), Bo + qr(qb, np.array(gp)))
        if gb > .005:
            sp_ = m.shoulder(gh, p['qhr'], p['qcr'], s) - gh; gp_ = at - gh; go = np.cross(UP, sp_) * np.sign(wd[1]); go2 = np.array([go[0], go[2]]); g2 = np.array([gp_[0], gp_[2]])
            c = float(np.dot(go2, g2) / (np.linalg.norm(go2) * np.linalg.norm(g2) + 1e-6)); wd = wd * (1 - gb * (.35 + .60 * ss(.1, .6, -c)))
        if side != 'fk': wd = wd + np.array((m.PULLS_ROUND[0], -m.PULLS_ROUND[1]))*dr*pu
        qh = qm(q_ax(UP, wd[0]), p['qhr']); qc = qm(q_ax(UP, wd[1]), p['qcr'])
        if grab and 0 < gl < ARRIVE and L > HOLD_TO:
            dip = m.DIP*ss(0, .35, gl/ARRIVE)*ss(1.0, .55, gl/ARRIVE); u_ = qr(qc, UP); s3 = m.shoulder(gh, qh, qc, s) - gh; s3 = s3 - u_*np.dot(s3, u_); wy = at - gh; wy = wy - u_*np.dot(wy, u_); a3 = np.cross(u_, wy + s3/np.linalg.norm(s3)*.2)
            if np.linalg.norm(a3) > .05: qc = qm(q_ax(a3, math.degrees(dip)), qc)
        head_w = np.array(f['HEAD']); to_l = qr(Ki, np.array(f['lp']) - head_w); axis = qr(qc, UP); fl = qr(qc, (0, 0, 1)); fl = fl - axis * np.dot(fl, axis); to_l = to_l - axis * np.dot(to_l, axis)
        if np.linalg.norm(to_l) > .15:
            an_ = max(-1.3, min(1.3, turned(sgn_ang(fl, to_l, axis), all_, dr))) * .63 * ss(.90, .52, L) * ss(.02, .20, L) * (ss(.30, .54, qmost) if all_ > 60 else 1.0)
            if gb > .005:
                sp2 = m.shoulder(gh, qh, qc, s) - gh; gp2 = at - gh; go2 = np.cross(axis, sp2) * np.sign(an_); a_ = go2 - axis * np.dot(go2, axis); b_ = gp2 - axis * np.dot(gp2, axis)
                an_ *= 1 - gb * (.25 + .67 * ss(0, .5, -float(np.dot(a_, b_) / (np.linalg.norm(a_) * np.linalg.norm(b_) + 1e-6))))
            qc = qm(q_ax(axis, math.degrees(an_)), qc)
        sk = qr(Ki, UP); c = qr(qc, UP); an = ang(c, sk); lf = FROM + .10 * gb
        if an > lf:
            to = lf + ROOM * (1 - math.exp(-(an - lf) / ROOM)); up = slerp(np.array([0, 0, 0, 1.0]), arc(c, sk), (an - to) / an); qc = qm(up, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), up, .42), qh)
        need = 0
        if gb > .005:
            need = np.linalg.norm(at - m.shoulder(gh, qh, qc, s)) / .661
            gh2, qh2, qc2 = rail(gh, qh, qc, at, s, .12); gh = gh + (gh2 - gh) * gb; qh = slerp(qh, qh2, gb); qc = slerp(qc, qc2, gb)
            c2 = qr(qc, UP); a2 = ang(c2, sk)
            if a2 > FLAT: bk = slerp(np.array([0, 0, 0, 1.0]), arc(c2, sk), (a2 - FLAT) / a2); qc = qm(bk, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), bk, .35), qh)
        if kh is None: kh, kqh, kqc = gh.copy(), qh.copy(), qc.copy(); vh = vqh = vqc = np.zeros(3); gh0 = (gh, qh, qc)
        hard = ss(0, .18, a); ff = [lim((gh - gh0[0]) / dt, 3) * .8 * hard, lim(log(qm(qh, qi(gh0[1]))) / dt, 7) * .8 * hard, lim(log(qm(qc, qi(gh0[2]))) / dt, 8) * .8 * hard]; gh0 = (gh, qh, qc)
        soft = .060 + (.050 - .060) * ss(.03, .22, a); soft = soft + (.044 - soft) * gb
        kh, vh = follow(kh, vh, gh, ff[0], soft, dt, 58 - 4 * hard); kqh, vqh = follow_q(kqh, vqh, qh, ff[1], soft * 1.1, dt, 60 + 45 * hard); kqc, vqc = follow_q(kqc, vqc, qc, ff[2], soft, dt, 64 + 44 * hard)
        hH, hQ, hC = kh, kqh, kqc
        if gw > .24:
            hH, hQ, hC = rail(kh, kqh, kqc, at, s, .16); k_ = ss(.24, 1, gw); hH = kh + (hH - kh) * k_; hQ = slerp(kqh, hQ, k_); hC = slerp(kqc, hC, k_)
        # head
        hd = qm(q_ax(UP, 1.15 * wd_[1] + (-20 * dr * ss(.02, .14, qmost) * ss(.60, .34, qmost) - 14*dr*pu if all_ > 60 else 0)), p['qhd']); k_ = ss(.26, .46, u) * ss(.02, .24, L)
        if all_ > 60: k_ *= ss(*m.LOOK_Q, qmost)
        to = qr(Ki, np.array(f['lp']) + np.array(f['sim'][4:7]) * 0 - head_w); to = to / np.linalg.norm(to); lookw = to if lookw is None else lookw + (to - lookw) * (1 - math.exp(-dt / .12)); to = lookw / np.linalg.norm(lookw)
        near = qr(qi(hC), to); bent = ss(0, .65, -qr(qm(Kq, hC), (0, 0, 1))[1]); lo = -.44 + (-.92 + .44) * (1 if all_ > 160 else 0); lo = lo + (-.40 - lo) * bent; e_ = max(lo, min(.45, math.asin(max(-1, min(1, near[1]))))); y_ = math.atan2(near[0], near[2])
        sees = math.hypot(near[0], near[2]) > .45
        if all_ > 100: lside = -dr if abs(y_) > 2.3 and (lside == 0 or sees) else (np.sign(y_) if lside == 0 or sees and abs(y_) < 1.6 else lside)
        elif lside == 0: lside = np.sign(y_) if abs(y_) < 2.9 else 1
        elif abs(y_) < 1.7: lside = np.sign(y_)
        y_ = min(abs(y_), math.radians(NECK - 6)) * lside
        e_ = max(e_, -.95 + .39*ss(.6, 1.15, abs(y_)))
        if k_ > .01:
            if not look_on: look = np.array([y_, e_]); look_on = True
            look = look + lim((np.array([y_, e_]) - look) * (1 - math.exp(-dt / .07)), 7 * dt)
            hd = slerp(hd, qm(qm(hC, q_ax(UP, math.degrees(look[0]))), q_ax((1, 0, 0), math.degrees(-look[1]))), k_)
        f_ = qr(qi(hC), qr(hd, (0, 0, 1))); yy = math.degrees(math.atan2(f_[0], f_[2])); tt = max(-NECK, min(NECK, yy))
        if abs(tt - yy) > .01: hd = qm(qm(qm(hC, q_ax(UP, tt - yy)), qi(hC)), hd)
        # the free arm
        free = None; arm, arm2 = p['arm'], p['arm2']
        if grab and gl > 0:
            fs = 1 - s; ck = m.clock(gl, hq, L, long, HOLD_TO); uu, ll = free_at(FR, ck); st = au[0]
            if side != 'fk':
                aw = lambda q_: -16 * math.sin(2 * math.pi * min(1, max(0, (q_ - .06) / .88))) * (1 if side == 'bk' else -1) * (1 if fs == 0 else -1)
                uu, ll = qr(q_ax(UP, aw(qmost)), uu), qr(q_ax(UP, 1.3 * aw(qmost - .10)), ll)
            frame = Kq; sg = 1 if fs == 0 else -1
            gu = qr(qi(hC), qr(Ki, m.under_sky(uu, qm(Kq, hC), sg))); gl_ = qr(qi(hC), qr(Ki, m.under_sky(ll, qm(Kq, hC), sg)))
            if st is None:
                pose_u, pose_l = (arm if fs == 0 else arm2)[:3], (arm if fs == 0 else arm2)[3:6]
                st = [np.array([pose_u[0] * sg, pose_u[1], pose_u[2]]) / np.linalg.norm(pose_u), np.array([pose_l[0] * sg, pose_l[1], pose_l[2]]) / np.linalg.norm(pose_l), np.zeros(3), np.zeros(3), hC]
            tq = qm(qi(hC), st[4]); w_ = ss(.03, .35, gb) if not wait else 1; tq = slerp(np.array([0, 0, 0, 1.0]), tq, w_)
            x = [qr(tq, st[j]) for j in range(4)]
            base = [np.array([z * (sg if j % 3 == 0 else 1) for j, z in enumerate((arm if fs == 0 else arm2)[k0:k0 + 3])]) for k0 in (0, 3)]; base = [b / np.linalg.norm(b) for b in base]
            gu = base[0] + (gu - base[0]) * w_; gl_ = base[1] + (gl_ - base[1]) * w_; gu = gu / np.linalg.norm(gu); gl_ = gl_ / np.linalg.norm(gl_)
            b_ = ang(gu, gl_)
            least = m.BEND_LEAST.get(grab, .72 + (.20 if side != 'fk' else 0))
            if b_ < least:
                ax_ = np.cross(gu, gl_)
                if np.linalg.norm(ax_) > .06: gl_ = qr(q_ax(ax_, math.degrees(least)), gu)
            slow = 2.5 - 1.5 * ss(.05, .32, a)
            n0, v0 = follow(x[0], x[2], gu, np.zeros(3), .070 * slow, dt, 125); n1, v1 = follow(x[1], x[3], gl_, np.zeros(3), .080 * slow, dt, 150)
            n0 = n0 / np.linalg.norm(n0); n1 = n1 / np.linalg.norm(n1); au[0] = [n0, n1, v0, v1, hC]
            free = (fs, lambda qc_, sg_, du, dl, n0=n0, n1=n1: (qr(qc_, n0), qr(qc_, n1)))
        k = dict(hips=hH, qh=hQ, qc=hC, qd=hd, boff=qr(qi(tilt), Bo), qb=qm(qm(qi(tilt), qb), np.array([0, 0, 0, 1.0])), grab=grab if gw > .9 else None, reach=False, arm=arm, arm2=arm2, kn=p['kn'], ku=p['ku'], free=free)
        k['qb'] = qm(qi(tilt), qb)
        J = m.solve2(k); W = {}
        for nm, x in J.items():
            if isinstance(x, np.ndarray) and x.shape == (3,): W[nm] = qr(Kq, x)
            elif isinstance(x, list): W[nm] = [qr(Kq, z) for z in x]
            else: W[nm] = x
        W.update(t=a, lt=L, gw=gw, pk=sh[0] * (1 - sh[1]), ou=sh[1], need=need, len=k.get('_len', 0), qcw=qm(Kq, hC), qhw=qm(Kq, hQ), nose=qr(qm(F, qb), (0, 0, -1)), lp=np.array(f['lp']) - head_w, face=qr(qm(Kq, hd), (0, 0, 1)), trunk=math.degrees(ang(qr(hC, UP), sk)), deckup=qr(qm(F, qb), UP), frameup=qr(F, UP))
        out.append(W)
    return out


def still(f, T, side, P, grab, board=None, boff=None, look_l=True):
    """one body (a dict of big_air_keys) as it would stand there at the frame f of an air, all of it, without springs: the joints in the world"""
    a = f['t']; L = max(f['land_t'], 0.0); u = min(1, a / T); F = qm(np.array(f['q'][3]), np.array(f['q'][2])); all_ = 180.0 if side != 'fk' else 0.0; dr = {'bk': 1, 'fr': -1, 'fk': 1}[side]
    sky = qr(qi(F), UP); ax = np.cross(UP, sky); tilt = np.array([0, 0, 0, 1.0])
    if np.linalg.norm(ax) > .05: tilt = q_ax(ax, math.degrees(min(.20, .15 * ang(UP, sky)) * ss(.06, .40, u) * ss(.97, .62, u)))
    Kq = qm(F, tilt); Ki = qi(Kq); gh = np.array(P['hips'], float); e = np.array(P['board'], float); e[1] += lag(max(0.0, 1 - f['sim'][2] / 180.0) if a > .05 and side != 'fk' else 0, side); qb = qm(tilt, eul((e[1], e[0], e[2]))); Bo = np.array(P.get('boff', (0, 0, 0)), float)
    s, gp = m.GRAB[grab]; at = qr(qi(tilt), Bo + qr(qb, np.array(gp))); qh, qc = (P['qhr'], P['qcr']) if 'qhr' in P else (euler(P['hr']), euler(P['cr'])); wd = np.zeros(2)
    if all_ > 40:
        q_ = max(0.0, 1 - f['sim'][2] / all_) if a > .05 else 0.0; am = -40 * ss(0, .13, a) * dr; wd = np.array([.48 * m.along(max(0, q_ - .10)), m.along(q_)]) * am
    else: wd = np.array([-6 * math.sin(2 * math.pi * (u - .12)), 15 * math.sin(2 * math.pi * (u - .04))]) * ss(0, .13, a) * ss(.02, .2, L); q_ = 1
    sp_ = m.shoulder(gh, qh, qc, s) - gh; gp_ = at - gh; go = np.cross(UP, sp_) * np.sign(wd[1]); go2 = np.array([go[0], go[2]]); g2 = np.array([gp_[0], gp_[2]]); c = float(np.dot(go2, g2) / (np.linalg.norm(go2) * np.linalg.norm(g2) + 1e-6)); wd = wd * (1 - (.35 + .60 * ss(.1, .6, -c)))
    qh = qm(q_ax(UP, wd[0]), qh); qc = qm(q_ax(UP, wd[1]), qc)
    to_l = qr(Ki, np.array(f['lp']) - np.array(f['HEAD'])); axis = qr(qc, UP); fl = qr(qc, (0, 0, 1)); to_l = to_l - axis * np.dot(to_l, axis)
    if np.linalg.norm(to_l) > .15:
        an_ = max(-1.3, min(1.3, turned(sgn_ang(fl, to_l, axis), all_, dr))) * .63 * ss(.90, .52, L) * ss(.02, .20, L) * (ss(.30, .54, q_) if all_ > 60 else 1.0)
        sp2 = m.shoulder(gh, qh, qc, s) - gh; gp2 = at - gh; go2 = np.cross(axis, sp2) * np.sign(an_); a_ = go2 - axis * np.dot(go2, axis); b_ = gp2 - axis * np.dot(gp2, axis)
        an_ *= 1 - (.25 + .67 * ss(0, .5, -float(np.dot(a_, b_) / (np.linalg.norm(a_) * np.linalg.norm(b_) + 1e-6)))); qc = qm(q_ax(axis, math.degrees(an_)), qc)
    sk = qr(Ki, UP); c = qr(qc, UP); an = ang(c, sk); lf = FROM + .10
    if an > lf:
        to = lf + ROOM * (1 - math.exp(-(an - lf) / ROOM)); up = slerp(np.array([0, 0, 0, 1.0]), arc(c, sk), (an - to) / an); qc = qm(up, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), up, .42), qh)
    need = np.linalg.norm(at - m.shoulder(gh, qh, qc, s)) / .601; gh, qh, qc = rail(gh, qh, qc, at, s, .12)
    c2 = qr(qc, UP); a2 = ang(c2, sk)
    if a2 > FLAT: bk = slerp(np.array([0, 0, 0, 1.0]), arc(c2, sk), (a2 - FLAT) / a2); qc = qm(bk, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), bk, .35), qh)
    left = np.linalg.norm(at - m.shoulder(gh, qh, qc, s)) / .601
    k = dict(hips=gh, qh=qh, qc=qc, qd=qc, boff=qr(qi(tilt), Bo), qb=qm(qi(tilt), qb), grab=grab, reach=False, arm=P['arm'], arm2=P.get('arm2', P['arm']), kn=P.get('kn', (12, 8)), ku=P.get('ku', (0, 0)))
    J = m.solve2(k); W = {}
    for nm, x in J.items():
        if isinstance(x, np.ndarray) and x.shape == (3,): W[nm] = qr(Kq, x)
        elif isinstance(x, list): W[nm] = [qr(Kq, z) for z in x]
        else: W[nm] = x
    W.update(hand=s, t=a, lt=L, gw=1, pk=0, ou=0, need=need, left=left, qcw=qm(Kq, qc), qhw=qm(Kq, qh), face=qr(qm(Kq, qc), (0, 0, 1)), trunk=math.degrees(ang(c2, sk)), deckup=qr(qm(F, qb), UP), nose=qr(qm(F, qb), (0, 0, -1)), qbl=k['qb'], hipsl=gh - k['boff'])
    return W


def free_at(F, c):
    i = min(5, int(c)); k = c - i; a = [np.array(x, float) for x in F]; v = a[i] + (a[i + 1] - a[i]) * k
    return m.sph(v[0], v[1]), m.sph(v[2], v[3])


def rail(hd, qh, qc, at, s, room):
    full = .661; gone = 0; hd = hd.copy()
    for _ in range(14):
        sp_ = m.shoulder(hd, qh, qc, s); dv = at - sp_; need = np.linalg.norm(dv) - full * .94
        if need < .001: break
        arm = sp_ - hd; ax = np.cross(arm, dv)
        if np.linalg.norm(ax) > 1e-4:
            an = max(0, min(.13, need / max(np.linalg.norm(arm), .2) * .9)); ax = ax / np.linalg.norm(ax); qc = qm(q_ax(ax, math.degrees(an)), qc); qh = qm(q_ax(ax, math.degrees(an * .40)), qh)
        go = min(need * .30, room - gone); gone += go; hd = hd + dv / np.linalg.norm(dv) * go
    return hd, qh, qc


def seg2(p, a, b):
    d = b - a; t = max(0, min(1, float(np.dot(p - a, d) / (np.dot(d, d) + 1e-9)))); return float(np.linalg.norm(p - a - d * t))


def measures(W, grab):
    """what is seen: the free arm straight up, across the face (along the coping and from the ramp), its height and way round in the middle"""
    s = 1 - m.GRAB[grab][0]; S = ('Left', 'Right')[s]; r = dict(up=0, up2=0, fore=0, face=0, face2=0, long=0); els = []
    for w in W:
        sh, el, ha, hd = (w[x] for x in (S + 'UpperArm', S + 'LowerArm', S + 'Hand', 'Head')); hc = hd * .45 + w['Top'] * .55
        arm = ha - sh; els.append((w['t'], math.degrees(math.asin(arm[1] / np.linalg.norm(arm)))))
        fa = ha - el
        if abs(arm[2]) < arm[1] * .466 and math.hypot(arm[2], arm[1]) > .30: r['up'] += 1 / 60
        if abs(arm[0]) < arm[1] * .466 and math.hypot(arm[0], arm[1]) > .30: r['up2'] += 1 / 60
        if abs(fa[2]) < fa[1] * .40 and math.hypot(fa[1], fa[2]) > .2: r['fore'] += 1 / 60
        tip = ha
        # along the coping (the eye at +x), and from the ramp (the eye at +z): hand or forearm before the head
        for nm, axs, dep in (('face', (2, 1), 0), ('face2', (0, 1), 2)):
            P = lambda q: np.array([q[axs[0]], q[axs[1]]])
            if seg2(P(hc), P(el), P(tip)) < .13 and (el[dep] + tip[dep]) / 2 > hc[dep] and w['gw'] > .05: r[nm] += 1 / 60
    return r


def draw(cases, out, S=96, W=146, H=178, every=7):
    from PIL import Image, ImageDraw
    n = max((len(fr) + every - 1) // every for _, fr in cases); im = Image.new('RGB', (n * W, 2 * len(cases) * H), (206, 218, 232)); d = ImageDraw.Draw(im)
    for j, (nm, fr) in enumerate(cases):
        for i, J in enumerate(fr[::every]):
            for v in (0, 1):
                ox = i * W + W / 2; oy = (2 * j + v) * H + H * .60; c = J['Hips'] * .6 + J['UpperChest'] * .4
                def P(q): q = q - c + np.array((0, .18, 0)); return (ox + (-q[2] if v == 0 else q[0]) * S, oy - (q[1] if v == 0 else q[1] * .94 + q[2] * .34) * S)
                dep = (lambda q: q[0]) if v == 0 else (lambda q: q[2])
                items = [('b', dep(sum(J['Bt']) / 4))] + [(b, dep((J[b[0]] + J[b[1]]) / 2)) for b in m.BONES] + [('h', dep(J['Head']))]
                for it, _ in sorted(items, key=lambda t: t[1]):
                    if it == 'b':
                        up = J['deckup']; face = (up[0] if v == 0 else up[2]*.94 + up[1]*.34) > 0
                        d.polygon([P(q) for q in J['Bt']], fill=(70, 70, 74) if face else (205, 150, 60), outline=(60, 40, 20)); d.line([P(q) for q in J['B']], fill=(60, 40, 20), width=4)
                        for q in J['Wh']: x, y = P(q); d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(245, 245, 240), outline=(0, 0, 0))
                    elif it == 'h':
                        x, y = P(J['Head'] * .45 + J['Top'] * .55); d.ellipse([x - 10, y - 12, x + 10, y + 12], fill=(210, 175, 150), outline=(0, 0, 0)); d.line([(x, y), P(J['Head'] + J['face'] * .24)], fill=(0, 0, 0), width=3)
                    else:
                        wd = {8: 14, 7: 11, 13: 26, 11: 22, 6: 10, 5: 8}.get(it[3], 8); col = it[2]; wd = 8 if 'Arm' in it[0] + it[1] and it[0] != 'LeftUpperArm' or it[1].endswith('LowerArm') else wd
                        if it[0] == 'LeftUpperArm' and it[1] == 'RightUpperArm': wd = 16
                        d.line([P(J[it[0]]), P(J[it[1]])], fill=col, width=wd); x, y = P(J[it[1]]); r = wd / 2; d.ellipse([x - r, y - r, x + r, y + r], fill=col)
            d.text((i * W + 3, 2 * j * H + 2), '%.2f p%.2f %s' % (J['t'], J['pk'], ('%.2f' % J['need']) if J['need'] else ''), fill=(60, 60, 60)); d.text((i * W + 3, 2 * j * H + H - 12), 'k %.0f %.0f tr %.0f' % (J['LeftKnee'], J['RightKnee'], J['trunk']), fill=(60, 60, 60))
        d.text((4, 2 * j * H + 14), nm, fill=(0, 0, 0)); d.line([0, 2 * j * H, n * W, 2 * j * H], fill=(120, 120, 130))
    im.save(out, quality=88); print(out, im.size)


if __name__ == '__main__':
    stem, out = sys.argv[1], sys.argv[2]; C = []; dumps = {}
    for c in sys.argv[3:]:
        g, side = c.split('.'); side_ = side
        if side not in dumps: dumps[side] = json.load(open('%s_%s.json' % (stem, side)))
        for gg in (['indy', 'method', 'stale', 'melon', 'tail'] if g == 'all' else [g]):
            W = play(None if gg == 'none' else gg, side, dumps[side][gg + ' 0']); C.append((gg + ' ' + side, W))
            if gg != 'none':
                r = measures(W, gg); print('%-7s %s  straight up %.2f %.2f  forearm %.2f  before the face %.2f %.2f  need %.2f' % (gg, side, r['up'], r['up2'], r['fore'], r['face'], r['face2'], max(w['need'] for w in W if w['gw'] > .95)))
    draw(C, out)
