#!/usr/bin/env python3
"""The bodies of the big airs (game/src/anim/big_air.gd), designed and drawn without the engine.

    .venv/bin/python -I tools/anim/big_air_keys.py export [game/anim/big_air.json]      writes what the game reads
    .venv/bin/python -I tools/anim/big_air_keys.py poses OUT.jpg [grab ...]             every body in two views (from his toes, from the nose)
    .venv/bin/python -I tools/anim/big_air_keys.py airs OUT.jpg grab:degrees ...        whole airs as stick figures (grab "none"; + turns right), seen from the ramp and along the coping

A body is told in the board's frame, regular stance: x towards the toes, y up from the deck, z towards the tail. hips (m), hr and cr: turns of hips and chest [0 faces the nose, 90 the
toes; bent forward; over to a side], hd the head, board [nose up, nose to the heels, toe edge up] and boff what the hand does with the board, arm [upper arm, forearm] of the arm that
is free (chest space: out, up, forward), kn knees turned out. The bones are the hero's (game/char/hero/hero.glb), placed as rider_rig.gd places them.
"""
import json, math, os, struct, sys
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))


def rest():
    """Where the hero's bones are at rest."""
    f = open(os.path.join(ROOT, 'game/char/hero/hero.glb'), 'rb'); f.read(12); n, _ = struct.unpack('<II', f.read(8)); j = json.loads(f.read(n))
    nodes = j['nodes']; par = {c: i for i, nd in enumerate(nodes) for c in nd.get('children', [])}
    def m(nd):
        if 'matrix' in nd: return np.array(nd['matrix']).reshape(4, 4).T
        x, y, z, w = nd.get('rotation', [0, 0, 0, 1]); o = np.eye(4)
        o[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(nd.get('scale', [1, 1, 1]))
        o[:3, 3] = nd.get('translation', [0, 0, 0]); return o
    g = lambda i: (g(par[i]) @ m(nodes[i])) if i in par else m(nodes[i])
    return {nd['name']: g(i)[:3, 3] for i, nd in enumerate(nodes) if nd.get('name') in NAMES}


NAMES = ['Hips', 'Spine', 'Chest', 'UpperChest', 'Neck', 'Head'] + [s + b for s in ('Left', 'Right') for b in ('Shoulder', 'UpperArm', 'LowerArm', 'Hand', 'UpperLeg', 'LowerLeg', 'Foot', 'Toes')]
R = rest()
DECK = 0.10
ANK, SHIFT = 0.0966, 0.0724
def q_ax(ax, deg):
    a = math.radians(deg) / 2; ax = np.array(ax, float); ax /= np.linalg.norm(ax)
    return np.array([*(ax * math.sin(a)), math.cos(a)])
def qm(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return np.array([aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz])
def qr(q, v):
    u = q[:3]; w = q[3]; v = np.array(v, float); t = 2 * np.cross(u, v); return v + w * t + np.cross(u, t)
def qi(q): return np.array([-q[0], -q[1], -q[2], q[3]])
def eul(e): return qm(qm(q_ax([0, 1, 0], e[0]), q_ax([1, 0, 0], e[1])), q_ax([0, 0, 1], e[2]))
def euler(e): return eul((180 - e[0], e[1], e[2]))
def slerp(a, b, t):
    d = float(np.dot(a, b))
    if d < 0: b = -b; d = -d
    if d > 0.9995: q = a + (b - a) * t; return q / np.linalg.norm(q)
    th = math.acos(d); return (a * math.sin((1 - t) * th) + b * math.sin(t * th)) / math.sin(th)
def arc(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); c = np.cross(a, b); d = float(np.dot(a, b))
    if d > 0.99999: return np.array([0, 0, 0, 1.0])
    q = np.array([*c, 1 + d]); return q / np.linalg.norm(q)
def two(a, b, l1, l2, pole):
    d = b - a; L = np.linalg.norm(d); L2 = min(max(L, abs(l1 - l2) + .02), (l1 + l2) * .9995); n = d / L
    p = pole - n * np.dot(pole, n); p /= max(np.linalg.norm(p), 1e-6)
    ca = min(1, max(-1, (l1*l1 + L2*L2 - l2*l2) / (2*l1*L2)))
    return a + n * (l1 * ca) + p * (l1 * math.sqrt(1 - ca*ca)), a + n * L2, L
GRAB = {'indy': (1, (0.115, DECK-.005, 0.02)), 'melon': (0, (-0.115, DECK-.005, -0.04)), 'mute': (0, (0.115, DECK-.005, -0.03)), 'stale': (1, (-0.115, DECK-.005, 0.08)), 'nose': (0, (0, DECK+.03, -0.405)), 'tail': (1, (0, DECK+.03, 0.405)), 'method': (0, (-0.115, DECK-.005, -0.12)), 'crail': (1, (0.06, DECK+.03, -0.39)), 'lien': (0, (-0.108, DECK, -0.27))}
BEND = {'indy': (0.75, 0.35, -0.8), 'crail': (1, .6, 0), 'mute': (.6, .6, .3), 'stale': (-.4, .3, 1)}
def shoulder(h, qh, qc, s):
    p = h + qr(qh, R['Spine'] - R['Hips']); q1 = slerp(qh, qc, .30); p = p + qr(q1, R['Chest'] - R['Spine']); q2 = slerp(qh, qc, .68); p = p + qr(q2, R['UpperChest'] - R['Chest'])
    S = 'Left' if s == 0 else 'Right'
    return p + qr(qc, R[S+'UpperArm'] - R['UpperChest'])
def reach(h, qh, qc, at, s, share=0.94, n=6):
    """the trunk goes to where the arm gets there (as _reach_for, without its limits)"""
    full = .259 + .342; h = h.copy()
    for _ in range(n):
        sp = shoulder(h, qh, qc, s); dv = at - sp; need = np.linalg.norm(dv) - full * share
        if need < .001: break
        arm = sp - h; ax = np.cross(arm, dv)
        if np.linalg.norm(ax) > 1e-4:
            ang = math.degrees(min(max(need / max(np.linalg.norm(arm), .2) * 1.1, 0), .16)); ax /= np.linalg.norm(ax)
            qc = qm(q_ax(ax, ang), qc); qh = qm(q_ax(ax, ang * .45), qh)
        h = h + dv / np.linalg.norm(dv) * min(need * .25, .02)
    return h, qh, qc
def solve(k):
    """k: hips (x, y, z), hr, cr (yaw, pitch, roll), hd (yaw, pitch) of the head, board (pitch, yaw, roll) and boff; ff, fb feet (x, y, z, toe); grab; ua/la of the free arm in chest space (x out) or sky"""
    J = {}; bq = eul([k['board'][1], k['board'][0], k['board'][2]]) if 'board' in k else np.array([0, 0, 0, 1.0])
    bo = np.array(k.get('boff', (0, 0, 0)), float)
    B = lambda v: bo + qr(bq, v)
    h = np.array(k['hips'], float); qh = euler(k['hr']); qc = euler(k['cr'])
    hand = None
    if k.get('grab'):
        s, gp = GRAB[k['grab']]; at = B(np.array(gp)); sp0 = shoulder(h, qh, qc, s); k['_need'] = np.linalg.norm(at - sp0) / .601
        if k.get('reach', True): h, qh, qc = reach(h, qh, qc, at, s)
        k['_len'] = np.linalg.norm(at - shoulder(h, qh, qc, s)) / .601
        hand = (s, at)
    J['Hips'] = h
    p = h + qr(qh, R['Spine'] - R['Hips']); J['Spine'] = p; q1 = slerp(qh, qc, .30); p = p + qr(q1, R['Chest'] - R['Spine']); J['Chest'] = p; q2 = slerp(qh, qc, .68); p = p + qr(q2, R['UpperChest'] - R['Chest']); J['UpperChest'] = p
    neck = p + qr(qc, R['Neck'] - R['UpperChest']); J['Neck'] = neck
    qd = euler(list(k.get('hd', (40, 10))) + [0]); qn = slerp(qc, qd, .45); J['Head'] = neck + qr(qn, R['Head'] - R['Neck']); J['Top'] = J['Head'] + qr(qd, (0, .17, .03)); J['Nose'] = J['Head'] + qr(qd, (0, .08, .12))
    for s, S in enumerate(('Left', 'Right')):
        sg = 1 if s == 0 else -1
        sp = p + qr(qc, R[S+'UpperArm'] - R['UpperChest']); J[S+'UpperArm'] = sp
        if hand and hand[0] == s:
            pole = qr(qc, (0.5*sg, -.2, -.4)); b = BEND.get(k['grab'])
            if b: pole = pole * .25 + np.array(b)
            el, ha, _ = two(sp, hand[1], .259, .342, pole)
            J[S+'LowerArm'] = el; J[S+'Hand'] = ha
        else:
            ar = k['arm']; u = np.array(ar[:3], float); l = np.array(ar[3:6], float)
            if s == 1 and k.get('arm2'): u = np.array(k['arm2'][:3], float); l = np.array(k['arm2'][3:6], float)
            u /= np.linalg.norm(u); l /= np.linalg.norm(l)
            du = qr(qc, (u[0]*sg, u[1], u[2])); dl = qr(qc, (l[0]*sg, l[1], l[2]))
            J[S+'LowerArm'] = sp + du * .259; J[S+'Hand'] = sp + du * .259 + dl * .36
    for s, S in enumerate(('Left', 'Right')):
        f = k.get('ff', (0, 0, -.19, 16)) if s == 0 else k.get('fb', (0, 0, .23, -6))
        sole = B(np.array((f[0], DECK + f[1], f[2]))); qf = qm(bq, q_ax([0, 1, 0], 90 + f[3]))
        ank = sole + qr(qf, (0, ANK, -SHIFT)); hip = h + qr(qh, R[S+'UpperLeg'] - R['Hips'])
        toe = qr(qf, (0, 0, 1)); hf = qr(qh, (0, 0, 1)); hf[1] = 0; toe = toe * 1.0; toe[1] *= .0
        kd = toe / max(np.linalg.norm(toe), .1) * .75 + hf / max(np.linalg.norm(hf), .1) * .45 + np.array((0, .15, 0))
        sw = k.get('kn', (12, 8))[s] * (1 if s == 0 else -1); kd = qr(q_ax([0, 1, 0], sw), kd)
        if s == 1 and k.get('bk') is not None: kd = np.array(k['bk'], float)      # (an arm on its way to the tail has the back knee up before it: rig.gd's own doing)
        kn, an, L = two(hip, ank, .4286, .4646, kd)
        dn_ = (ank - hip) / max(np.linalg.norm(ank - hip), 1e-6); J[S+'Pole'] = float(np.linalg.norm(kd - dn_ * np.dot(kd, dn_)) / np.linalg.norm(kd))      # how well it is said where the knee is (0: not at all, and it jumps)
        J[S+'UpperLeg'] = hip; J[S+'LowerLeg'] = kn; J[S+'Foot'] = an; J[S+'Toe'] = an + qr(qf, (0, -.044, .15)); J[S+'L'] = L / .893
        a = hip - kn; b = an - kn; J[S+'Knee'] = math.degrees(math.acos(np.dot(a, b) / np.linalg.norm(a) / np.linalg.norm(b)))
    J['B'] = [B(np.array((0, DECK + (.03 if abs(z) > .36 else 0), z))) for z in (-.42, -.36, .36, .42)]; J['Bt'] = [B(np.array((x, DECK, z))) for x, z in ((.1, -.36), (.1, .36), (-.1, .36), (-.1, -.36))]
    J['Wh'] = [B(np.array((0, .03, z))) for z in (-.22, .22)]
    J['qc'] = qc; J['qh'] = qh
    return J
def solve2(k):
    """k: hips (x, y, z), hr, cr (yaw, pitch, roll), hd (yaw, pitch) of the head, board (pitch, yaw, roll) and boff; ff, fb feet (x, y, z, toe); grab; ua/la of the free arm in chest space (x out) or sky"""
    J = {}; bq = k['qb']
    bo = np.array(k.get('boff', (0, 0, 0)), float)
    B = lambda v: bo + qr(bq, v)
    h = np.array(k['hips'], float); qh = k['qh']; qc = k['qc']
    hand = None
    if k.get('grab'):
        s, gp = GRAB[k['grab']]; at = B(np.array(gp)); sp0 = shoulder(h, qh, qc, s); k['_need'] = np.linalg.norm(at - sp0) / .601
        if k.get('reach', True): h, qh, qc = reach(h, qh, qc, at, s)
        if k.get('sky') is not None:
            c2 = qr(qc, (0, 1, 0)); a2 = math.acos(max(-1, min(1, float(np.dot(c2, k['sky'])))))
            if a2 > FLAT: bk = slerp(np.array([0, 0, 0, 1.0]), arc(c2, k['sky']), (a2 - FLAT)/a2); qc = qm(bk, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), bk, .35), qh)
        k['_len'] = np.linalg.norm(at - shoulder(h, qh, qc, s)) / .601
        hand = (s, at)
    J['Hips'] = h
    p = h + qr(qh, R['Spine'] - R['Hips']); J['Spine'] = p; q1 = slerp(qh, qc, .30); p = p + qr(q1, R['Chest'] - R['Spine']); J['Chest'] = p; q2 = slerp(qh, qc, .68); p = p + qr(q2, R['UpperChest'] - R['Chest']); J['UpperChest'] = p
    neck = p + qr(qc, R['Neck'] - R['UpperChest']); J['Neck'] = neck
    qd = k['qd']; qn = slerp(qc, qd, .45); J['Head'] = neck + qr(qn, R['Head'] - R['Neck']); J['Top'] = J['Head'] + qr(qd, (0, .17, .03)); J['Nose'] = J['Head'] + qr(qd, (0, .08, .12))
    for s, S in enumerate(('Left', 'Right')):
        sg = 1 if s == 0 else -1
        sp = p + qr(qc, R[S+'UpperArm'] - R['UpperChest']); J[S+'UpperArm'] = sp
        if hand and hand[0] == s:
            pole = qr(qc, (0.5*sg, -.2, -.4)); b = BEND.get(k['grab'])
            if b: pole = pole * .25 + np.array(b)
            el, ha, _ = two(sp, hand[1], .259, .342, pole)
            J[S+'LowerArm'] = el; J[S+'Hand'] = ha
        else:
            ar = k['arm']; u = np.array(ar[:3], float); l = np.array(ar[3:6], float)
            if s == 1 and k.get('arm2') is not None: u = np.array(k['arm2'][:3], float); l = np.array(k['arm2'][3:6], float)
            u /= np.linalg.norm(u); l /= np.linalg.norm(l)
            du = qr(qc, (u[0]*sg, u[1], u[2])); dl = qr(qc, (l[0]*sg, l[1], l[2]))
            if k.get('free') is not None and k['free'][0] == s: du, dl = k['free'][1](qc, sg, du, dl)
            J[S+'LowerArm'] = sp + du * .259; J[S+'Hand'] = sp + du * .259 + dl * .36
    for s, S in enumerate(('Left', 'Right')):
        f = k.get('ff', (0, 0, -.19, 16)) if s == 0 else k.get('fb', (0, 0, .23, -6))
        sole = B(np.array((f[0], DECK + f[1], f[2]))); qf = qm(bq, q_ax([0, 1, 0], 90 + f[3]))
        ank = sole + qr(qf, (0, ANK, -SHIFT)); hip = h + qr(qh, R[S+'UpperLeg'] - R['Hips'])
        toe = qr(qf, (0, 0, 1)); hf = qr(qh, (0, 0, 1)); hf[1] = 0; toe = toe * 1.0; toe[1] *= .0
        toe = toe / max(np.linalg.norm(toe), .1); hf = hf / max(np.linalg.norm(hf), .1); toe = toe + (hf - toe) * ss(-.50, -.85, float(np.dot(toe, hf))); toe = toe / max(np.linalg.norm(toe), .05)
        sw = k.get('kn', (12, 8))[s] * (1 if s == 0 else -1); kd = qr(q_ax([0, 1, 0], sw), toe) * .75 + hf * .45 + np.array((0, .15 + k.get('ku', (0, 0))[s], 0))
        if s == 1 and k.get('bk') is not None: kd = np.array(k['bk'], float)      # (an arm on its way to the tail has the back knee up before it: rig.gd's own doing)
        kn, an, L = two(hip, ank, .4286, .4646, kd)
        dn_ = (ank - hip) / max(np.linalg.norm(ank - hip), 1e-6); J[S+'Pole'] = float(np.linalg.norm(kd - dn_ * np.dot(kd, dn_)) / np.linalg.norm(kd))      # how well it is said where the knee is (0: not at all, and it jumps)
        J[S+'UpperLeg'] = hip; J[S+'LowerLeg'] = kn; J[S+'Foot'] = an; J[S+'Toe'] = an + qr(qf, (0, -.044, .15)); J[S+'L'] = L / .893
        a = hip - kn; b = an - kn; J[S+'Knee'] = math.degrees(math.acos(np.dot(a, b) / np.linalg.norm(a) / np.linalg.norm(b)))
    J['B'] = [B(np.array((0, DECK + (.03 if abs(z) > .36 else 0), z))) for z in (-.42, -.36, .36, .42)]; J['Bt'] = [B(np.array((x, DECK, z))) for x, z in ((.1, -.36), (.1, .36), (-.1, .36), (-.1, -.36))]
    J['Wh'] = [B(np.array((0, .03, z))) for z in (-.22, .22)]
    J['qc'] = qc; J['qh'] = qh
    return J
BONES = [('LeftUpperLeg', 'LeftLowerLeg', (30, 60, 150), 8), ('LeftLowerLeg', 'LeftFoot', (30, 60, 150), 7), ('LeftFoot', 'LeftToe', (20, 20, 20), 6), ('RightUpperLeg', 'RightLowerLeg', (120, 150, 220), 8), ('RightLowerLeg', 'RightFoot', (120, 150, 220), 7), ('RightFoot', 'RightToe', (20, 20, 20), 6), ('Hips', 'UpperChest', (70, 70, 70), 13), ('UpperChest', 'Neck', (70, 70, 70), 11), ('LeftUpperArm', 'RightUpperArm', (70, 70, 70), 7), ('LeftUpperArm', 'LeftLowerArm', (190, 50, 30), 6), ('LeftLowerArm', 'LeftHand', (190, 50, 30), 5), ('RightUpperArm', 'RightLowerArm', (240, 160, 50), 6), ('RightLowerArm', 'RightHand', (240, 160, 50), 5), ('Neck', 'Head', (200, 160, 130), 6)]
def draw(rows, out, S=105, W=230, H=250, tilt=None):
    """rows: [(name, [key...])]; every key in two views: from the toe side (nose right... left), from the nose"""
    from PIL import Image, ImageDraw
    n = max(len(r[1]) for r in rows); im = Image.new('RGB', (n * 2 * W, len(rows) * H), (232, 234, 238)); d = ImageDraw.Draw(im)
    for j, (nm, ks) in enumerate(rows):
        for i, k in enumerate(ks):
            J = solve(dict(k)) if not isinstance(k, dict) or 'Hips' not in k else k
            for v in (0, 1):
                ox = (i * 2 + v) * W + W / 2; oy = j * H + H - 45
                def P(q):
                    x = q[2] if v == 0 else q[0]
                    if v == 0: x = -x          # from the heel side would mirror; here the nose is to the right, his front to us
                    x = x if v == 0 else -x
                    return (ox + x * S, oy - q[1] * S)
                def depth(q): return q[0] if v == 0 else q[2] * -1
                d.polygon([P(q) for q in J['Bt']], fill=(200, 170, 120), outline=(120, 80, 40))
                d.line([P(q) for q in J['B']], fill=(120, 80, 40), width=4)
                for q in J['Wh']: x, y = P(q); d.ellipse([x-4, y-4, x+4, y+4], fill=(60, 60, 60))
                for a, b, c, w in sorted(BONES, key=lambda t: depth((J[t[0]] + J[t[1]]) / 2)): d.line([P(J[a]), P(J[b])], fill=c, width=w)
                x, y = P(J['Head'] * .45 + J['Top'] * .55); d.ellipse([x-11, y-13, x+11, y+13], fill=(210, 175, 150), outline=(0, 0, 0)); nx, ny = P(J['Nose']); d.line([(x, y), (nx, ny)], fill=(0, 0, 0), width=2)
                d.line([(i * 2 + v) * W, j * H, (i * 2 + v) * W, (j + 1) * H], fill=(200, 200, 205))
            kk = dict(k); solve(kk)
            d.text((i * 2 * W + 4, j * H + 4), '%s %s  knees %.0f %.0f  reach %.2f>%.2f' % (nm, i, J['LeftKnee'], J['RightKnee'], kk.get('_need', 0), kk.get('_len', 0)), fill=(0, 0, 0))
        d.line([0, j * H, n * 2 * W, j * H], fill=(160, 160, 165))
    im.save(out, quality=90); print(out, im.size)


# --- the bodies: [as the hand has arrived, as he works it]
K = {}
# board = pitch (nose up +), yaw (nose to the heels +), roll (toe edge up +); offsets x (toes) y z (tail)
K['indy'] = [dict(hips=(-0.17, 0.63, -0.03), hr=(59, 2, 25), cr=(18, 47, 45), hd=(30, 24), board=(2, 3, 32), boff=(0.06, 0.12, 0.05), arm=(0.7, 0.3, 0.6, 0.35, 0.8, 0.5)),
             dict(hips=(-0.12, 0.69, 0.15), hr=(43, -9, -11), cr=(-3, 50, 22), hd=(16, 4), board=(-15, 9, 31), boff=(0.07, 0.31, -0.20), arm=(0.82, 0.5, 0.05, 0.55, 0.82, 0.25), kn=(4, 24)),
             dict(hips=(-0.28, 0.68, -0.09), hr=(55, -13, 24), cr=(26, 43, 42), hd=(36, 20), board=(3, 3, 29), boff=(0.07, 0.14, 0.06), arm=(0.7, 0.3, 0.6, 0.35, 0.8, 0.5))]
K['mute'] = [dict(hips=(-0.08, 0.63, 0.13), hr=(90, 20, -4), cr=(96, 64, -42), hd=(60, 20), board=(6, -0, 24), boff=(-0.00, 0.12, -0.04), arm=(0.86, 0.15, -0.35, 0.7, 0.7, -0.05)),
             dict(hips=(-0.11, 0.67, 0.17), hr=(98, 14, -11), cr=(117, 33, -46), hd=(84, 0), board=(-16, -39, 28), boff=(0.05, 0.18, -0.09), arm=(0.72, 0.55, -0.42, 0.35, 0.9, -0.25), kn=(4, 22)),
             dict(hips=(-0.09, 0.61, 0.12), hr=(88, 24, -0), cr=(92, 63, -37), hd=(50, 24), board=(10, -9, 23), boff=(-0.01, 0.12, -0.05), arm=(0.86, 0.15, -0.35, 0.7, 0.7, -0.05))]
K['melon'] = [dict(hips=(-0.00, 0.66, 0.10), hr=(66, 20, -18), cr=(38, 32, -68), hd=(30, 10), board=(5, -0, -20), boff=(-0.04, 0.07, -0.06), arm=(0.75, 0.4, 0.1, 0.35, 0.9, 0.3)),
              dict(hips=(0.17, 0.71, 0.13), hr=(62, -23, -1), cr=(32, -6, -71), hd=(10, -4), board=(-14, 24, -47), boff=(-0.11, 0.18, -0.11), arm=(0.55, 0.8, -0.2, 0.25, 0.95, 0.2), kn=(2, 22)),
              dict(hips=(-0.03, 0.70, 0.11), hr=(67, 18, -13), cr=(52, 34, -70), hd=(34, 16), board=(7, 4, -13), boff=(-0.05, 0.05, -0.11), arm=(0.75, 0.4, 0.1, 0.35, 0.9, 0.3))]
K['stale'] = [dict(hips=(-0.19, 0.39, -0.16), hr=(72, -26, 10), cr=(49, 9, 26), hd=(30, 0), board=(-12, 2, -25), boff=(0.10, 0.14, 0.03), arm=(0.6, 0.35, 0.7, 0.2, 0.85, 0.5)),
              dict(hips=(-0.76, 0.25, -0.02), hr=(107, -35, 37), cr=(79, 8, 89), hd=(24, -10), board=(-26, -15, -8), boff=(-0.14, 0, 0.16), arm=(0.72, 0.62, 0.2, 0.35, 0.92, 0.15), kn=(22, 0), ku=(1.39, 0.92)),
              dict(hips=(-0.31, 0.41, -0.04), hr=(47, -19, 1), cr=(13, 20, 24), hd=(40, 6), board=(-12, -1, -10), boff=(0.11, 0.16, 0.05), arm=(0.6, 0.35, 0.7, 0.2, 0.85, 0.5))]
K['method'] = [dict(hips=(0.07, 0.65, 0.02), hr=(70, 8, -9), cr=(43, 13, -64), hd=(16, 2), board=(7, 0, -24), boff=(-0.07, 0.07, -0.04), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1)),
               dict(hips=(0.17, 0.90, 0.08), hr=(101, -48, -3), cr=(82, -8, -60), hd=(26, -22), board=(-4, -2, -56), boff=(-0.15, 0.36, -0.07), arm=(0.52, 0.82, -0.2, 0.4, 0.88, 0.3), kn=(-12, 12), ku=(-0.34, 0.07)),
               dict(hips=(0.08, 0.66, 0.03), hr=(74, 9, -7), cr=(47, 13, -63), hd=(34, 4), board=(8, 8, -29), boff=(-0.10, 0.08, -0.03), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1), kn=(0, 10))]
K['nose'] = [dict(hips=(-0.10, 0.69, 0.03), hr=(68, 22, -8), cr=(60, 37, -50), hd=(30, 20), board=(18, 0, 1), boff=(-0.01, 0.07, -0.00), arm=(0.8, 0.45, 0, 0.45, 0.85, 0.25)),
             dict(hips=(-0.05, 0.87, 0.18), hr=(48, 9, -16), cr=(27, 27, -47), hd=(-4, 8), board=(54, 9, 10), boff=(-0.00, 0.22, -0.09), arm=(0.86, 0.35, -0.36, 0.7, 0.7, 0.05), kn=(18, 6)),
             dict(hips=(-0.12, 0.68, 0.01), hr=(68, 23, -1), cr=(60, 44, -44), hd=(36, 24), board=(21, 1, 1), boff=(-0.01, 0.06, -0.00), arm=(0.8, 0.45, 0, 0.45, 0.85, 0.25))]
K['tail'] = [dict(hips=(-0.15, 0.64, 0.05), hr=(58, -7, -13), cr=(50, 45, 25), hd=(30, 8), board=(-22, 5, 4), boff=(0.11, 0.11, -0.02), arm=(0.65, 0.5, 0.5, 0.25, 0.9, 0.35), kn=(6, 4)),
             dict(hips=(-0.38, 0.68, 0.12), hr=(65, -12, -21), cr=(70, 15, 59), hd=(30, -2), board=(-33, -15, -4), boff=(-0.05, 0.16, 0.06), arm=(0.8, 0.3, 0.5, 0.6, 0.7, 0.4), kn=(2, 14), ku=(1.56, 1.14)),
             dict(hips=(-0.24, 0.51, 0.10), hr=(40, -14, -26), cr=(24, 15, 13), hd=(36, 6), board=(-31, 5, 10), boff=(0.13, 0.15, -0.06), arm=(0.65, 0.5, 0.5, 0.25, 0.9, 0.35), kn=(6, 4))]
K['crail'] = [dict(hips=(-0.10, 0.71, -0.05), hr=(62, 14, -7), cr=(16, 73, 1), hd=(16, 24), board=(18, -1, 10), boff=(0.03, 0.12, -0.00), arm=(0.8, 0.4, -0.2, 0.55, 0.8, 0.1)),
              dict(hips=(-0.06, 0.83, 0.12), hr=(48, 12, -1), cr=(2, 53, 17), hd=(-10, 6), board=(45, -15, 15), boff=(0.03, 0.19, -0.04), arm=(0.62, 0.6, -0.5, 0.55, 0.8, -0.1), kn=(16, 4)),
              dict(hips=(-0.12, 0.69, -0.04), hr=(65, 18, -3), cr=(19, 70, 1), hd=(26, 26), board=(20, -1, 11), boff=(0.02, 0.10, -0.00), arm=(0.8, 0.4, -0.2, 0.55, 0.8, 0.1))]
K['lien'] = [dict(hips=(-0.03, 0.68, 0.03), hr=(73, 22, -13), cr=(56, 29, -62), hd=(30, 16), board=(12, 0, -19), boff=(-0.00, 0.06, -0.02), arm=(0.88, -0.56, 0.2, 0.82, -0.38, 0.48)),
             dict(hips=(0.14, 0.8, 0.08), hr=(54, 0, -26), cr=(28, -2, -60), hd=(4, -4), board=(36, 26, -40), boff=(-0.03, 0.16, -0.08), arm=(0.88, -0.52, -0.2, 0.9, -0.28, 0.22), kn=(2, 12)),
             dict(hips=(-0.05, 0.66, 0.04), hr=(76, 25, -6), cr=(56, 34, -57), hd=(38, 18), board=(15, 4, -14), boff=(0.00, 0.05, -0.01), arm=(0.88, -0.56, 0.2, 0.82, -0.38, 0.48))]

# The free arm of each grab, under the sky (however the chest lies under it): [upper arm's height over the horizon, how far round to the front (- behind him), forearm's height, round] as he
# presses, snapped out, settled, at the beginning and the end of the top, as the hand lets go, as the wheels are down. One throw and one way back; never over his head, never across him.
FREE = {
 'indy':   [(-30, 40, 0, 60), (2, 36, 18, 62), (5, 38, 17, 66), (18, 34, 24, 64), (7, 16, 15, 46), (-4, 18, 12, 52), (-36, 52, -8, 94)],
 'method': [(-35, 20, -10, 50), (-24, 2, -4, 32), (0, 0, -8, 20), (14, -14, 6, 4), (8, -12, -4, 10), (-14, -14, -2, 18), (-50, -18, -40, -2)],
 'stale':  [(-24, 30, 8, 50), (8, 16, 18, 38), (14, 12, 20, 40), (24, 4, 26, 32), (14, -8, 18, 14), (-14, 2, -2, 38), (-50, 22, -30, 72)],
 'melon':  [(-38, 14, -20, 44), (-22, 4, -26, 34), (-10, -6, -16, 26), (8, -24, -4, 8), (-2, -34, -12, -2), (-22, 0, -20, 34), (-36, -24, -16, -8)],
 'tail':   [(-40, 24, -10, 56), (-22, 36, -4, 62), (-17, 28, -6, 56), (-9, 26, 2, 52), (-20, 32, -8, 58), (-22, 32, 0, 62), (-24, 12, -10, 26)],
 'mute':   [(-30, 20, 0, 46), (-10, -2, 6, 26), (-2, -12, 10, 18), (16, -28, 24, 2), (6, -38, 16, -8), (-8, -4, 8, 30), (-44, -12, -28, 8)],
 'nose':   [(-35, 10, -10, 40), (-4, -4, 14, 22), (4, -16, 18, 12), (18, -36, 28, -8), (6, -46, 18, -18), (-8, -10, 8, 24), (-34, -28, -8, -16)],
 'crail':  [(-30, 10, 0, 40), (-6, -6, 10, 22), (2, -14, 14, 14), (20, -30, 28, -2), (9, -44, 18, -16), (-4, -6, 10, 28), (-34, 22, -2, 64)],
 'lien':   [(-35, 20, -10, 46), (-26, 6, -10, 34), (-40, 0, -28, 28), (-37, -14, -26, 12), (-40, -24, -28, 4), (-32, 4, -14, 34), (-40, -28, -26, -20)],
 # in an air that brings him round by himself (a regular's backside: from his right to his left by what is down the wall; frontside: by the sky), the same arm: out and behind him over the
 # top, and where it comes through between him and who is looking on it is under his chin
 'indy bk': [(-20, 26, -6, 54), (-14, 26, 6, 46), (8, 16, 26, 39), (28, -10, 34, 18), (4, -50, 8, -17), (-14, -42, 0, -8), (-34, 46, -4, 88)],
 'stale bk': [(-24, 26, 0, 48), (-12, 18, -4, 36), (2, 4, 6, 22), (0, -32, -12, -14), (-22, -46, -30, -30), (-28, -18, -26, 10), (-50, 22, -28, 72)],
 'tail bk': [(-30, 16, -12, 48), (-16, 12, -10, 40), (2, 2, 6, 32), (18, -14, 18, 18), (-2, -54, -6, -26), (-22, -28, -14, 8), (-22, 16, -6, 30)],
 'crail bk':  [(-30, 10, -6, 40), (-10, 6, 2, 28), (0, -8, 8, 18), (16, -26, 16, -2), (0, -36, 4, -12), (-28, -6, -16, 26), (-32, 26, 0, 66)],
 'method bk': [(-35, 10, -16, 40), (-16, -4, -24, 26), (-4, -16, -14, 14), (26, -40, 10, -14), (18, -46, 4, -20), (-12, -12, -20, 20), (-46, -22, -36, -8)],
 'melon bk':  [(-38, 14, -20, 44), (-22, 4, -30, 32), (-10, -8, -20, 22), (10, -26, -6, 6), (0, -36, -14, -4), (-22, -6, -26, 26), (-34, -28, -12, -14)],
 'mute bk':   [(-30, 14, -8, 44), (-10, 0, -12, 28), (0, -12, -6, 16), (18, -34, 4, -8), (8, -42, -4, -16), (-14, -8, -18, 22), (-42, -14, -24, 4)],
 'nose bk':    [(-35, 10, -14, 40), (-12, 0, -4, 26), (0, -10, 6, 16), (14, -28, 12, -2), (2, -38, 0, -12), (-16, -8, -12, 24), (-32, -30, -4, -20)],
 'lien bk':   [(-35, 16, -14, 46), (-28, 6, -22, 34), (-40, -4, -34, 26), (-37, -18, -32, 8), (-38, -26, -34, 0), (-32, 0, -22, 32), (-38, -30, -22, -24)],
 'indy fr':   [(-20, 20, -6, 52), (-10, 16, 2, 40), (-2, 8, 6, 34), (10, 2, 12, 28), (0, -6, 2, 22), (-16, 6, 0, 40), (-38, 58, -12, 96)],
 'stale fr':  [(-24, 20, 0, 44), (-14, 12, -2, 36), (-4, -2, 2, 22), (16, -6, 6, 18), (6, -16, -2, 8), (-16, -8, -6, 24), (-48, 26, -26, 76)],
 'tail fr': [(-30, 16, -12, 48), (-16, 14, -24, 44), (-8, 0, -18, 30), (-4, -26, -16, 4), (-6, -44, -18, -18), (-14, -22, -14, 6), (-40, 14, -42, 26)],
 'crail fr':  [(-30, 10, -6, 40), (-22, 10, -14, 34), (-14, 0, -10, 26), (0, -16, -4, 10), (-14, -22, -16, 6), (-24, 4, -14, 34), (-36, 18, -8, 58)],
 'method fr': [(-35, 16, -20, 50), (-16, 2, -16, 32), (-20, -12, -22, 18), (-4, -34, -14, -6), (-10, -50, -18, -24), (-22, -26, -16, 4), (-52, -12, -42, 8)],
 'melon fr': [(-38, 20, -22, 48), (-38, -28, -50, 4), (-36, -40, -50, -6), (-32, -76, -50, -40), (-36, -92, -56, -58), (-30, -60, -36, -24), (-38, -18, -20, 2)],
 'mute fr':    [(-30, 20, -14, 50), (-28, 12, -22, 40), (-20, 6, -16, 34), (-10, -6, -14, 22), (-28, -14, -28, 14), (-34, -8, -28, 22), (-46, -6, -32, 14)],
 'nose fr': [(-35, 20, -20, 48), (-24, 8, -24, 36), (-30, 2, -34, 30), (-30, -10, -38, 18), (-42, -18, -46, 8), (-36, -20, -30, 10), (-36, -22, -12, -8)],
 'lien fr': [(-35, 10, -14, 38), (-34, -16, -38, 10), (-38, -40, -44, -14), (-34, -54, -42, -30), (-40, -60, -46, -36), (-38, -44, -36, -10), (-42, -22, -30, -10)],
 # with nothing in his hands: the arm that leads, and the other one
 'lead bk':  [(-8, 40, 14, 60), (-10, 38, 0, 64), (-28, 26, -18, 62), (-38, 20, -30, 60), (-34, 10, -22, 46), (-20, 8, 2, 44), (-32, 8, -6, 40)],
 'lead fr': [(-8, 40, 14, 60), (-8, 36, 4, 62), (-22, 28, -14, 62), (-34, 18, -28, 56), (-32, 6, -22, 40), (-20, 6, -2, 40), (-32, 8, -6, 40)],
 'trail bk': [(-14, -4, 2, 24), (-4, 0, 10, 28), (2, -14, 12, 14), (-2, -34, 4, -4), (-12, -42, -6, -14), (-18, -8, -2, 26), (-30, 6, -6, 36)],
 'trail fr': [(-14, -8, 4, 22), (-12, -10, 0, 22), (-10, -16, 2, 14), (-8, -34, 2, -4), (-16, -42, -8, -10), (-26, -8, -10, 24), (-30, 6, -6, 36)],
 'lead':   [(-8, 40, 14, 60), (-4, 34, 12, 60), (-2, 30, 8, 60), (0, 24, 12, 54), (-4, 10, 10, 40), (-14, 20, 6, 54), (-32, 8, -6, 40)],
 'lead 0': [(-8, 40, 14, 60), (-4, 34, 16, 60), (4, 20, 26, 52), (-22, 10, 2, 44), (-32, 2, -18, 40), (-6, 4, 8, 16), (-30, 6, -8, 30)],
 'trail 0': [(-12, -10, 4, 20), (-12, -6, 2, 30), (-2, -12, 24, 28), (-18, -26, 10, 14), (-30, -22, -16, 20), (-4, -18, 10, 0), (-28, 0, -8, 24)],
 'lead 1': [(-8, 40, 14, 60), (-30, 48, -4, 82), (-30, 54, -16, 90), (-34, 44, -12, 82), (-30, 26, -4, 64), (-6, 4, 8, 16), (-30, 6, -8, 30)],
 'trail 1': [(-12, -10, 4, 20), (-4, -20, 14, 14), (6, -30, 26, 6), (6, -38, 26, 2), (-4, -28, 16, 8), (-4, -18, 10, 0), (-28, 0, -8, 24)],
 'lead 2': [(-8, 40, 14, 60), (-8, 36, 12, 62), (-8, 20, 16, 50), (6, 2, 22, 36), (-20, 4, 6, 40), (-6, 4, 8, 16), (-30, 6, -8, 30)],
 'trail 2': [(-12, -10, 4, 20), (2, -12, 14, 18), (-26, -12, -6, 26), (-42, -18, -10, 16), (-22, -44, 6, -4), (-4, -18, 10, 0), (-28, 0, -8, 24)],
 'trail':  [(-12, -10, 4, 20), (6, -8, 18, 22), (4, -18, 14, 10), (6, -32, 16, -2), (0, -42, 10, -12), (-10, -10, 6, 24), (-30, 6, -6, 36)],
}
# how far man and board swing round the wall's normal at the top, so that what he holds is seen from the bowl (degrees, + the heels to it, - the toes)
SWING = {'indy': -40, 'tail': -44, 'crail': -26, 'mute': -26, 'nose': 26, 'stale': -8, 'melon': 26, 'method': 38, 'lien': 26}
# (the bodies of the airs that come round: found by what they are to look like, work/tricks2/goals.py; a regular's backside and frontside)
K['indy bk'] = [dict(hips=(-0.46, 0.47, 0.03), hr=(53, -10, -16), cr=(-17, -32, 34), hd=(30, 24), board=(3, 4, 37), boff=(0.16, 0.29, 0.02), arm=(0.7, 0.3, 0.6, 0.35, 0.8, 0.5), ku=(0.32, 0.7)),
               dict(hips=(-0.63, 0.32, 0.12), hr=(10, -53, 10), cr=(17, 4, 47), hd=(16, 4), board=(-30, -2, 31), boff=(-0.01, 0.34, -0.02), arm=(0.82, 0.5, 0.05, 0.55, 0.82, 0.25), kn=(4, 24), ku=(0.4, 1.4)),
               dict(hips=(-0.43, 0.54, -0.2), hr=(61, -26, -1), cr=(27, -21, 27), hd=(36, 20), board=(-2, -28, 40), boff=(0.15, 0.38, -0.09), arm=(0.7, 0.3, 0.6, 0.35, 0.8, 0.5), kn=(10, -14))]
K['indy fr'] = [dict(hips=(-0.38, 0.36, 0.09), hr=(50, -12, -25), cr=(21, 15, 25), hd=(-18, 14), board=(0, 7, 30), boff=(0.17, 0.23, 0.05), arm=(0.7, 0.3, 0.6, 0.35, 0.8, 0.5), ku=(0.24, 0.45)),
                dict(hips=(-0.37, 0.65, -0.12), hr=(92, 7, 0), cr=(26, 24, 52), hd=(-22, 6), board=(-10, -13, 33), boff=(0.33, 0.28, -0.03), arm=(0.82, 0.5, 0.05, 0.55, 0.82, 0.25), kn=(4, 24), ku=(0.03, -0.03)),
                dict(hips=(-0.24, 0.666, -0.18), hr=(84, 6, 8), cr=(33, 10, 55), hd=(-6, 16), board=(1, -18, 12), boff=(0.12, 0.25, -0.09), arm=(0.7, 0.3, 0.6, 0.35, 0.8, 0.5), ku=(0.06, 0.45))]
K['method bk'] = [dict(hips=(0.05, 0.56, 0.20), hr=(67, 7, -13), cr=(38, -1, -50), hd=(16, 2), board=(12, 1, -30), boff=(-0.06, 0.13, -0.13), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1)),
                  dict(hips=(0.23, 0.63, -0.03), hr=(86, -57, 16), cr=(63, -53, -35), hd=(26, -22), board=(4, 16, -63), boff=(-0.11, 0.22, 0.01), arm=(0.52, 0.82, -0.2, 0.4, 0.88, 0.3), kn=(-12, 12)),
                  dict(hips=(0.06, 0.39, 0.34), hr=(74, -46, 8), cr=(80, -6, -13), hd=(34, 4), board=(20, 15, -44), boff=(-0.03, 0.21, -0.10), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1), kn=(0, 10))]
K['method fr'] = [dict(hips=(0.02, 0.49, 0.22), hr=(86, 13, -8), cr=(78, 20, -31), hd=(-18, 14), board=(11, 3, -30), boff=(-0.03, 0.17, -0.19), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1), ku=(-0.8, -0.9)),
                  dict(hips=(0.26, 0.24, 0.19), hr=(115, 73, -1), cr=(66, 30, -6), hd=(-22, 6), board=(22, 5, -123), boff=(-0.27, 0.41, 0.01), arm=(0.52, 0.82, -0.2, 0.4, 0.88, 0.3), kn=(-6, 6), ku=(-1.32, -1.43)),
                  dict(hips=(-0.15, 0.34, 0.35), hr=(105, 12, 27), cr=(114, 4, -17), hd=(-6, 16), board=(25, 12, -31), boff=(0.05, 0.17, -0.06), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1), kn=(0, 10), ku=(-0.3, -0.3))]
K['stale bk'] = [dict(hips=(-0.24, 0.4, -0.1), hr=(64, -8, 16), cr=(16, 24, 44), hd=(30, 0), board=(-12, -2, -8), boff=(0.16, 0.19, 0.01), arm=(0.6, 0.35, 0.7, 0.2, 0.85, 0.5), ku=(0.4, 0.4)),
                 dict(hips=(-0.53, 0.27, -0.34), hr=(142, -69, 71), cr=(64, -25, 33), hd=(24, -10), board=(19, -40, 12), boff=(0.02, 0.19, -0.03), arm=(0.72, 0.62, 0.2, 0.35, 0.92, 0.15), kn=(22, 0), ku=(0.94, 1.2)),
                 dict(hips=(-0.21, 0.40, -0.17), hr=(79, -12, -4), cr=(59, -30, 27), hd=(40, 6), board=(-16, -13, -15), boff=(0.11, 0.12, 0.14), arm=(0.6, 0.35, 0.7, 0.2, 0.85, 0.5))]
K['stale fr'] = [dict(hips=(-0.27, 0.45, -0.08), hr=(61, -18, 8), cr=(44, 15, 27), hd=(-18, 14), board=(-11, 3, -13), boff=(0.12, 0.18, 0.02), arm=(0.6, 0.35, 0.7, 0.2, 0.85, 0.5)),
                 dict(hips=(-0.34, 0.44, -0.02), hr=(96, -20, 43), cr=(81, 20, 29), hd=(-22, 6), board=(-18, -30, 32), boff=(0.29, 0.11, 0.19), arm=(0.72, 0.62, 0.2, 0.35, 0.92, 0.15), kn=(22, 0)),
                 dict(hips=(-0.19, 0.65, -0.19), hr=(89, -19, 18), cr=(86, 29, 49), hd=(-6, 16), board=(-13, 9, -8), boff=(-0.05, 0.13, 0.09), arm=(0.6, 0.35, 0.7, 0.2, 0.85, 0.5), ku=(0.25, 0.19))]
K['melon bk'] = [dict(hips=(0.02, 0.52, 0.28), hr=(74, 19, -12), cr=(36, 1, -35), hd=(30, 10), board=(12, 2, -28), boff=(-0.01, 0.20, -0.16), arm=(0.75, 0.4, 0.1, 0.35, 0.9, 0.3)),
                 dict(hips=(0.1, 0.63, 0.19), hr=(7, -12, -2), cr=(33, -10, -51), hd=(10, -4), board=(-6, 31, -42), boff=(-0.2, 0.22, -0.21), arm=(0.55, 0.8, -0.2, 0.25, 0.95, 0.2), kn=(2, 22)),
                 dict(hips=(0.26, 0.31, 0.31), hr=(72, -46, 33), cr=(115, -26, 10), hd=(34, 4), board=(23, 61, -26), boff=(-0.09, 0.11, -0.02), arm=(0.85, 0.3, -0.1, 0.5, 0.85, 0.1), kn=(0, 10))]
K['melon fr'] = [dict(hips=(-0.14, 0.48, 0.22), hr=(93, 4, -2), cr=(65, 23, -32), hd=(-18, 14), board=(8, 5, -24), boff=(0.08, 0.2, -0.13), arm=(0.75, 0.4, 0.1, 0.35, 0.9, 0.3)),
                 dict(hips=(-0.2, 0.46, 0.38), hr=(112, 15, 7), cr=(96, 48, -27), hd=(-22, 6), board=(5, 2, -30), boff=(-0.03, 0.14, -0.06), arm=(0.55, 0.8, -0.2, 0.25, 0.95, 0.2), kn=(2, 10), ku=(0.13, 0.1)),
                 dict(hips=(-0.05, 0.30, 0.46), hr=(94, -22, 20), cr=(110, 4, -20), hd=(-6, 16), board=(22, 20, -15), boff=(-0.00, 0.06, -0.05), arm=(0.75, 0.4, 0.1, 0.35, 0.9, 0.3), ku=(0.33, 0.20))]
K['tail bk'] = [dict(hips=(-0.26, 0.55, 0.08), hr=(46, -18, -18), cr=(48, -6, 52), hd=(30, 8), board=(-30, 6, 7), boff=(0.14, 0.21, -0.05), arm=(0.65, 0.5, 0.5, 0.25, 0.9, 0.35), kn=(6, 4), ku=(0.3, 0.7)),
                dict(hips=(-0.47, 0.38, 0), hr=(42, -68, 5), cr=(67, -16, 14), hd=(30, -2), board=(-1, -17, 23), boff=(0.15, 0.38, -0.05), arm=(0.8, 0.3, 0.5, 0.6, 0.7, 0.4), kn=(2, 14), ku=(1, 1.7)),
                dict(hips=(-0.38, 0.37, 0.01), hr=(33, -32, -24), cr=(79, -7, 28), hd=(36, 6), board=(-30, -8, 5), boff=(0.12, 0.16, 0.03), arm=(0.65, 0.5, 0.5, 0.25, 0.9, 0.35), kn=(6, 4))]
K['tail fr'] = [dict(hips=(-0.17, 0.5, 0.14), hr=(51, -8, -20), cr=(51, 22, 17), hd=(-28, 14), board=(-28, 8, 5), boff=(0.15, 0.18, -0.05), arm=(0.65, 0.5, 0.5, 0.25, 0.9, 0.35), kn=(6, 4)),
                dict(hips=(-0.3, 0.65, 0.02), hr=(82, -21, 12), cr=(72, 27, 40), hd=(-38, 4), board=(-20, -46, 28), boff=(0.19, 0.12, 0.01), arm=(0.8, 0.3, 0.5, 0.6, 0.7, 0.4), kn=(2, 14)),
                dict(hips=(-0.29, 0.53, 0.01), hr=(56, -11, -6), cr=(65, 14, 33), hd=(-6, 16), board=(-26, 5, 9), boff=(0.10, 0.09, 0.04), arm=(0.65, 0.5, 0.5, 0.25, 0.9, 0.35), kn=(6, 4))]
K['mute bk'] = [dict(hips=(-0.27, 0.38, 0.28), hr=(115, -46, -3), cr=(107, -7, -22), hd=(60, 20), board=(14, 8, 17), boff=(0.13, 0.26, -0.11), arm=(0.86, 0.15, -0.35, 0.7, 0.7, -0.05), ku=(0.71, 0.09)),
                dict(hips=(-0.26, 0.21, 0.30), hr=(72, -7, -1), cr=(116, -13, -70), hd=(84, 0), board=(34, -14, 7), boff=(0.11, 0.08, -0.24), arm=(0.72, 0.55, -0.42, 0.35, 0.9, -0.25), kn=(4, 22)),
                dict(hips=(-0.39, 0.25, 0.09), hr=(63, -5, -0), cr=(151, -12, -65), hd=(50, 24), board=(11, 11, 43), boff=(0.16, 0.25, -0.18), arm=(0.86, 0.15, -0.35, 0.7, 0.7, -0.05))]
K['mute fr'] = [dict(hips=(-0.32, 0.45, 0.2), hr=(102, -19, -11), cr=(118, 15, -36), hd=(-18, 14), board=(13, 8, 19), boff=(0.11, 0.22, -0.08), arm=(0.86, 0.15, -0.35, 0.7, 0.7, -0.05)),
                dict(hips=(-0.42, 0.54, 0.07), hr=(120, -3, 1), cr=(154, 31, -46), hd=(-22, 6), board=(10, -19, 12), boff=(0.15, 0.25, -0.14), arm=(0.72, 0.55, -0.42, 0.35, 0.9, -0.25), kn=(4, 22)),
                dict(hips=(-0.41, 0.37, 0.17), hr=(139, -3, 10), cr=(111, 34, -14), hd=(-6, 16), board=(21, 5, 23), boff=(0.14, 0.24, 0.04), arm=(0.86, 0.15, -0.35, 0.7, 0.7, -0.05))]
K['nose bk'] = [dict(hips=(-0.23, 0.61, 0.11), hr=(85, -3, 4), cr=(73, 5, -38), hd=(30, 20), board=(27, 6, 0), boff=(0.05, 0.17, -0.05), arm=(0.8, 0.45, 0, 0.45, 0.85, 0.25)),
                dict(hips=(-0.17, 0.68, 0.26), hr=(59, 3, -29), cr=(60, -14, -37), hd=(-4, 8), board=(41, 21, 15), boff=(0.03, 0.21, -0.18), arm=(0.86, 0.35, -0.36, 0.7, 0.7, 0.05), kn=(18, 6)),
                dict(hips=(-0.32, 0.30, 0.20), hr=(127, -7, 12), cr=(142, -20, -49), hd=(36, 24), board=(30, 9, 3), boff=(0.15, 0.20, -0.11), arm=(0.8, 0.45, 0, 0.45, 0.85, 0.25))]
K['nose fr'] = [dict(hips=(-0.17, 0.63, 0.17), hr=(89, 8, 5), cr=(96, 17, -35), hd=(-18, 14), board=(31, 8, -3), boff=(0, 0.16, -0.09), arm=(0.8, 0.45, 0, 0.45, 0.85, 0.25)),
                dict(hips=(-0.14, 0.72, 0.2), hr=(90, 20, -34), cr=(101, 35, -35), hd=(-22, 6), board=(33, -15, -14), boff=(-0.06, 0.17, -0.1), arm=(0.86, 0.35, -0.36, 0.7, 0.7, 0.05), kn=(18, 6)),
                dict(hips=(-0.36, 0.38, 0.14), hr=(135, 15, 9), cr=(95, 10, -18), hd=(-6, 16), board=(33, 6, 3), boff=(0.17, 0.23, -0.09), arm=(0.8, 0.45, 0, 0.45, 0.85, 0.25))]
K['crail bk'] = [dict(hips=(-0.36, 0.59, 0.01), hr=(68, -5, -10), cr=(5, 29, 30), hd=(16, 24), board=(25, -3, 18), boff=(0.11, 0.29, -0.06), arm=(0.8, 0.4, -0.2, 0.55, 0.8, 0.1)),
                 dict(hips=(-0.29, 0.63, 0.20), hr=(76, -21, -43), cr=(4, 24, 39), hd=(-10, 6), board=(44, 10, 30), boff=(0.18, 0.37, -0.02), arm=(0.62, 0.6, -0.5, 0.55, 0.8, -0.1), kn=(16, 4)),
                 dict(hips=(-0.46, 0.36, -0.15), hr=(93, -6, 0), cr=(41, 46, 26), hd=(26, 26), board=(34, -23, 39), boff=(0.13, 0.23, -0.03), arm=(0.8, 0.4, -0.2, 0.55, 0.8, 0.1))]
K['crail fr'] = [dict(hips=(-0.34, 0.55, 0.07), hr=(68, -4, -15), cr=(27, 28, 27), hd=(-18, 14), board=(23, 3, 18), boff=(0.14, 0.23, -0.04), arm=(0.8, 0.4, -0.2, 0.55, 0.8, 0.1)),
                 dict(hips=(-0.18, 0.65, -0.03), hr=(83, -1, -39), cr=(16, 25, 50), hd=(-22, 6), board=(29, -20, -5), boff=(0.16, 0.1, -0.07), arm=(0.62, 0.6, -0.5, 0.55, 0.8, -0.1), kn=(16, 4)),
                 dict(hips=(-0.47, 0.50, 0.01), hr=(90, -9, -3), cr=(34, 14, 32), hd=(-6, 16), board=(31, -9, 29), boff=(0.10, 0.26, 0.09), arm=(0.8, 0.4, -0.2, 0.55, 0.8, 0.1))]
K['lien bk'] = [dict(hips=(-0.17, 0.54, 0.18), hr=(93, -6, -15), cr=(63, 3, -31), hd=(30, 16), board=(18, 7, -28), boff=(0.08, 0.21, -0.13), arm=(0.88, -0.56, 0.2, 0.82, -0.38, 0.48)),
                dict(hips=(0.1, 0.67, 0.22), hr=(43, -7, -30), cr=(40, -25, -64), hd=(4, -4), board=(34, -9, -12), boff=(0.01, 0.23, -0.13), arm=(0.88, -0.52, -0.2, 0.9, -0.28, 0.22), kn=(2, 12)),
                dict(hips=(-0.08, 0.38, 0.41), hr=(75, -42, -4), cr=(93, -2, -7), hd=(38, 18), board=(35, 16, -28), boff=(0.06, 0.22, -0.06), arm=(0.88, -0.56, 0.2, 0.82, -0.38, 0.48))]
K['lien fr'] = [dict(hips=(-0.25, 0.5, 0.18), hr=(109, -2, 6), cr=(76, 16, -33), hd=(-18, 14), board=(21, 7, -22), boff=(0.07, 0.19, -0.1), arm=(0.88, -0.56, 0.2, 0.82, -0.38, 0.48)),
                dict(hips=(0.03, 0.68, 0.27), hr=(107, 20, -33), cr=(67, 33, -96), hd=(-22, 6), board=(19, -11, -22), boff=(0.06, 0.16, -0.09), arm=(0.88, -0.52, -0.2, 0.9, -0.28, 0.22), kn=(2, 12)),
                dict(hips=(-0.31, 0.42, 0.26), hr=(123, 6, 12), cr=(96, -23, -38), hd=(-6, 16), board=(25, 12, -13), boff=(0.10, 0.24, -0.05), arm=(0.88, -0.56, 0.2, 0.82, -0.38, 0.48))]
# (end of those)
# without a hand on it
K['air'] = [dict(hips=(-.11, .92, .02), hr=(66, 30, -4), cr=(42, 52, -12), hd=(20, 24), board=(0, 0, 0), arm=(.58, .50, .58, .14, .88, .45), arm2=(.80, -.42, -.20, .66, .02, .62)),
            dict(hips=(-.18, .66, .03), hr=(72, 34, -4), cr=(62, 42, -12), hd=(30, 24), board=(0, 0, 0), boff=(0, .04, 0), arm=(.55, -.45, .70, .0, .05, 1.0), arm2=(.86, .12, -.35, .66, .58, .16)),
            dict(hips=(-.13, .68, -.02), hr=(62, 24, 8), cr=(42, 20, 12), hd=(18, 16), board=(0, 0, 0), boff=(0, .06, 0), arm=(.80, .45, .15, .40, .90, .20), arm2=(.85, -.40, -.15, .65, .15, .70)),
            dict(hips=(-.16, .65, .04), hr=(80, 32, -4), cr=(82, 42, -14), hd=(34, 30), board=(0, 0, 0), boff=(0, .04, 0), arm=(.80, .10, .50, .45, .60, .65), arm2=(.86, -.15, .25, .55, .40, .72)),
            dict(hips=(-.10, .952, .02), hr=(74, 20, 0), cr=(66, 30, -2), hd=(28, 30), board=(0, 0, 0), arm=(.88, .16, .32, .54, .66, .50), arm2=(.84, -.46, .0, .68, -.10, .64))]
# ... and three ways to go over the top with it, of two airs after each other not the same (from how he is drawn up off the lip to how his legs reach, as above): opened over the top, the board let down on its
# edge, the arms out, and drawn up once more; drawn up, the front leg poked out at the top, drawn up; drawn up, laid back over the tail on a long back leg with the nose up, one arm up and the other one down, drawn up
K['air 0'] = [dict(hips=(-.22, .55, .04), hr=(72, 34, -4), cr=(62, 44, -12), hd=(30, 24), board=(6, 0, 0), boff=(0, .06, 0), arm=(.80, .45, .15, .40, .90, .20)),
              dict(hips=(-.17, .78, -.05), hr=(60, 10, 10), cr=(38, 22, 20), hd=(18, 14), board=(-10, 10, 24), boff=(0, .0, 0), arm=(.80, .45, .15, .40, .90, .20), kn=(10, 14)),
              dict(hips=(-.24, .53, .04), hr=(76, 26, -4), cr=(70, 34, -12), hd=(34, 26), board=(8, -2, 0), boff=(0, .08, 0), arm=(.80, .10, .50, .45, .60, .65))]
K['air 1'] = [dict(hips=(-.24, .52, .08), hr=(72, 36, -4), cr=(62, 46, -10), hd=(30, 24), board=(10, -4, 0), boff=(0, .08, 0), arm=(.80, .45, .15, .40, .90, .20)),
              dict(hips=(-.24, .74, .16), hr=(52, 2, -12), cr=(26, 22, -18), hd=(10, 12), board=(-36, 18, 12), boff=(.04, .02, -.08), arm=(.80, .45, .15, .40, .90, .20), kn=(2, 24)),
              dict(hips=(-.22, .53, .04), hr=(76, 26, -4), cr=(70, 32, -12), hd=(34, 26), board=(6, 0, 0), boff=(0, .08, 0), arm=(.80, .10, .50, .45, .60, .65))]
K['air 2'] = [dict(hips=(-.24, .51, .02), hr=(70, 34, 0), cr=(58, 46, -2), hd=(26, 20), board=(6, 2, 0), boff=(0, .07, 0), arm=(.80, .45, .15, .40, .90, .20)),
              dict(hips=(-.22, .77, .11), hr=(58, 2, 12), cr=(38, 22, 20), hd=(16, 10), board=(30, -14, -12), boff=(.02, .0, .03), arm=(.80, .45, .15, .40, .90, .20), kn=(22, 4)),
              dict(hips=(-.24, .53, .0), hr=(76, 28, -4), cr=(68, 36, -12), hd=(34, 28), board=(-4, 4, 0), boff=(0, .08, 0), arm=(.80, .10, .50, .45, .60, .65))]
# a turn of his own without a hand on it: wound up and drawn in, then open (the arms: of the side he turns to, of the other one)
K['spin'] = [dict(hips=(-.20, .50, .02), hr=(70, 44, 2), cr=(60, 58, 4), hd=(24, 26), board=(0, 0, 0), boff=(0, .10, 0), arm=(.54, -.82, .22, .10, -.66, .74), arm2=(.40, -.64, .66, -.38, -.50, .78)),
             dict(hips=(-.08, .93, -.02), hr=(70, 16, 0), cr=(56, 18, -8), hd=(26, 22), board=(0, 0, 0), arm=(.86, -.10, .30, .66, .10, .70), arm2=(.88, -.30, -.05, .72, .02, .62))]
# what is left of each of them as the wheels come down: how the trunk is over the legs then, backside, frontside, and to fakie (hips, their turn, the chest's, the head's). Out from the wall with the board
# or a little further, towards the flat (the nose, to fakie the tail), never upright to the sky (three judges, Nov 28: "all ten finish on the same wide A, upright to the horizon and not to the wall")
ENDS = {
    'indy': [((-.12, .94, -0.17), (64, 22, 2), (48, 32, 4), (24, 30)), ((-.06, .95, -0.22), (78, 24, -8), (72, 34, -10), (34, 26)), ((-.12, .94, -0.06), (64, 24, 10), (50, 24, 24), (24, 26))],
    'melon': [((-.02, .95, -0.13), (54, 22, -10), (22, 30, -24), (14, 24)), ((-.06, .96, -0.20), (82, 14, -2), (66, 20, -8), (24, 22)), ((-.08, .95, -0.10), (66, 18, 8), (42, 18, 16), (14, 22))],
    'method': [((.06, .98, 0.16), (86, 4, -6), (70, 6, -14), (40, 18)), ((.02, .99, 0.14), (70, 12, 0), (46, 18, -4), (30, 20)), ((.02, .97, 0.14), (86, 8, 6), (70, 8, 14), (36, 16))],
    'stale': [((-.16, .92, 0.06), (76, 26, 0), (92, 30, -6), (44, 26)), ((-.16, .92, 0.14), (86, 24, -10), (104, 32, -20), (44, 24)), ((-.14, .93, 0.10), (74, 26, 10), (92, 28, 22), (44, 24))],
    'tail': [((-.08, .95, 0.09), (72, 12, 0), (56, 20, -12), (20, 22)), ((-.12, .94, 0.22), (84, 22, -6), (82, 30, -16), (30, 22)), ((-.08, .95, 0.24), (70, 14, 8), (52, 18, 16), (20, 20))],
    'mute':   [((-.12, .95, -.05), (84, 26, -6), (98, 32, -14), (50, 30)), ((-.10, .95, -.05), (78, 22, -6), (84, 26, -10), (44, 26)), ((-.12, .95, .02), (84, 24, 8), (92, 24, 20), (46, 26))],
    'nose':   [((-.10, .95, -.10), (62, 26, -10), (48, 36, -24), (20, 28)), ((-.08, .96, -.08), (76, 20, -4), (60, 26, -10), (24, 24)), ((-.10, .95, -.02), (66, 20, 8), (48, 20, 18), (20, 22))],
    'crail':  [((-.10, .95, -.04), (64, 22, -6), (34, 34, -4), (16, 30)), ((-.10, .95, -.04), (74, 24, -8), (52, 34, -12), (24, 26)), ((-.10, .95, .02), (64, 20, 8), (38, 22, 20), (16, 26))],
    'lien':   [((-.04, .96, -.04), (78, 14, -10), (66, 16, -20), (34, 20)), ((-.06, .96, -.04), (80, 16, -4), (70, 22, -8), (34, 20)), ((-.04, .96, .04), (78, 14, 8), (64, 14, 16), (34, 18))]}
ENDS_KN = {'indy': (28, 14), 'melon': (14, 28), 'method': (24, 24), 'stale': (16, 30), 'tail': (30, 16), 'mute': (14, 4), 'nose': (6, 14), 'crail': (12, 2), 'lien': (4, 12)}
for g in ENDS:
    for sd, (h_, hr_, cr_, hd_) in zip((' bk', ' fr', ''), ENDS[g]):
        if g + sd in K: K[g + sd].append(dict(hips=h_, hr=hr_, cr=cr_, hd=hd_, kn=ENDS_KN[g], board=(0, 0, 0), arm=K[g][2]['arm'] if len(K[g]) > 2 else K['air'][4]['arm']))
for g in K:
    for k in K[g]:
        if g.split()[0] not in ('air', 'spin'): k['grab'] = g.split()[0]


def export(path):
    out = {}
    for g in K:
        out[g] = []
        for k in K[g]:
            a = list(k['arm']); b = list(k.get('arm2', k['arm']))
            d = dict(hips=list(k['hips']), hips_rot=list(k['hr']), chest_rot=list(k['cr']), head_rot=list(k['hd']) + [0], arm_front=a, arm_back=b, knee_front=k.get('kn', (12, 8))[0], knee_back=k.get('kn', (12, 8))[1], board=list(k['board']), off=list(k.get('boff', (0, 0, 0))))
            if 'ku' in k: d['knees_up'] = list(k['ku'])
            if 'ff' in k: d['foot_front'] = list(k['ff'])
            if 'fb' in k: d['foot_back'] = list(k['fb'])
            out[g].append(d)
    out['swing'] = SWING
    out['free'] = {g: [list(x) for x in FREE[g]] for g in FREE}
    open(path, 'w').write(json.dumps(out, indent=1).replace('\n   ', ' ').replace('\n  ]', ']'))
    print(path)


# --- whole airs, without springs
ss = lambda a, b, x: (lambda k: k*k*(3-2*k))(min(1, max(0, (x-a)/(b-a)))) if b > a else 1 - (lambda k: k*k*(3-2*k))(min(1, max(0, (x-b)/(a-b))))
LEAN_FROM, LEAN_ROOM, SKY = .58, .40, .78
def mix(a, b, w):
    o = {}
    for k in ('hips', 'board', 'boff', 'arm', 'arm2'):
        va = np.array(a.get(k, a.get('arm', (0, 0, 0)) if k == 'arm2' else (0, 0, 0)), float); vb = np.array(b.get(k, b.get('arm', (0, 0, 0)) if k == 'arm2' else (0, 0, 0)), float)
        o[k] = va + (vb - va) * w
    for k in ('hr', 'cr'): o['q' + k] = slerp(a.get('q' + k, euler(a[k]) if k in a else None), b.get('q' + k, euler(b[k]) if k in b else None), w)
    o['qhd'] = slerp(a.get('qhd', euler(list(a['hd']) + [0]) if 'hd' in a else None), b.get('qhd', euler(list(b['hd']) + [0]) if 'hd' in b else None), w)
    ka, kb = np.array(a.get('kn', (12, 8)), float), np.array(b.get('kn', (12, 8)), float); o['kn'] = ka + (kb - ka) * w
    ka, kb = np.array(a.get('ku', (0, 0)), float), np.array(b.get('ku', (0, 0)), float); o['ku'] = ka + (kb - ka) * w
    return o
def qmat(x, y, z):
    m = np.array([x, y, z]).T; t = np.trace(m)
    w = math.sqrt(max(0, 1 + t)) / 2
    if w > 1e-3: return np.array([(m[2,1]-m[1,2])/(4*w), (m[0,2]-m[2,0])/(4*w), (m[1,0]-m[0,1])/(4*w), w])
    i = int(np.argmax(np.diag(m))); q = np.zeros(4); j = (i+1)%3; k = (i+2)%3
    r = math.sqrt(1+m[i,i]-m[j,j]-m[k,k]); q[i] = r/2; q[j] = (m[j,i]+m[i,j])/(2*r); q[k] = (m[k,i]+m[i,k])/(2*r); q[3] = (m[k,j]-m[j,k])/(2*r); return q
def course(a, T, L, n=0):
    ks = K['air']; t2 = min(.22, .20*T); t3 = .52*T; t4 = max(T-OPENS, t3+.08); t5 = max(T-LONGEST, t4+.08)
    ts = [0, .05, t2, t3, t4, t5, T]; by = [0, 0, 1, 2, 3, 4, 4]; i = 0
    while i < 5 and a >= ts[i+1]: i += 1
    k = min(1, max(0, (a-ts[i])/max(ts[i+1]-ts[i], .02))); k = k + (ss(0, 1, k)-k)*.75 if i < 4 else .6*k*k + .4*ss(0, 1, k)
    p = mix(ks[by[i]], ks[by[min(i+1, 5)]], k); p['hips'] = p['hips'] - np.array((0, GIVE*ss(LONGEST, 0, T - a), 0))
    return p
def along(q):
    xs = [0, .18, .42, .66, .88, 1]; ys = [.75, 1, .85, .05, -.6, -.4]
    for i in range(5):
        if q <= xs[i+1]: return ys[i] + (ys[i+1]-ys[i])*ss(0, 1, (q-xs[i])/(xs[i+1]-xs[i]))
    return ys[5]
def works(q):
    """how far he works what he holds, over the hold (big_air.gd, tweak)"""
    return .40*ss(.04, .22, q)*(1 - .25*ss(.90, 1.0, q)) + .70*ss(.14, .56, q)*ss(.96, .58, q)
def air(grab, turn, T=1.5, press=.28, n=11, steep=86.0):
    out = []
    tl = math.radians(steep)
    nrm = np.array([0, math.cos(tl), math.sin(tl)])      # the board's up: the wall's normal
    for i in range(n):
        a = T * i / (n - 1); L = T - a; u = a / T
        p = course(a, T, L)
        q = ss(.06, .94, u); th = -math.radians(turn) * q       # + turns right (clockwise seen from over the board)
        nose0 = np.array([0, math.sin(tl), -math.cos(tl)]); nose = nose0*math.cos(th) + np.cross(nrm, nose0)*math.sin(th)
        Kq = qmat(np.cross(nrm, -nose), nrm, -nose)
        g = ss(press, press + .16, a) * ss(.10, .24, L) if grab else 0
        hold = max(T - .24 - press, .3); hq = min(1, max(0, (a-press)/hold)); tw = works(hq)
        sky = qr(qi(Kq), np.array([0, 1.0, 0])); ax = np.cross((0, 1, 0), sky); tr = np.array([0, 0, 0, 1.0])
        if np.linalg.norm(ax) > .05:
            ang = math.acos(max(-1, min(1, sky[1]))); tr = q_ax(ax, math.degrees(min(SKY, .55*ang)*ss(.06, .40, u)*ss(.97, .62, u)))
        Kq = qm(Kq, tr); tr = np.array([0, 0, 0, 1.0]); sky = qr(qi(Kq), np.array([0, 1.0, 0]))
        boff = np.array((0, .07*ss(.1, .26, a)*ss(.1, .34, L), 0))
        if g > .005:
            h = mix(K[grab][0], K[grab][1], tw); p = mix(p, h, g)
            e = np.array(K[grab][0]['board'], float)*(1-tw) + np.array(K[grab][1]['board'], float)*tw
            qg = eul((e[1], e[0], e[2])); tr = qm(tr, slerp(np.array([0, 0, 0, 1.0]), qg, g)); boff = boff*(1-g) + h['boff']*g
        amount = (34 + 16*ss(200, 480, abs(turn)))*ss(40, 150, abs(turn)); st = ss(0, .13, a)
        c = along(q)*amount*-np.sign(turn)*st*(1-.45*g); hh = .48*along(max(0, q-.10))*amount*-np.sign(turn)*st*(1-.45*g)
        qh = qm(q_ax((0, 1, 0), hh), p['qhr']); qc = qm(q_ax((0, 1, 0), c), p['qcr'])
        cu = qr(qc, (0, 1, 0)); an = math.acos(max(-1, min(1, float(np.dot(cu, sky)))))
        lf = LEAN_FROM + .30*g
        if an > lf:
            to = lf + LEAN_ROOM*(1-math.exp(-(an-lf)/LEAN_ROOM)); full = arc(cu, sky); up = slerp(np.array([0, 0, 0, 1.0]), full, (an-to)/an)
            qc = qm(up, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), up, .42), qh)
        k = dict(hips=p['hips'], qh=qh, qc=qc, qd=p['qhd'], boff=boff, qb=tr, grab=grab if g > .6 else None, arm=p['arm'], arm2=p['arm2'], kn=p['kn'])
        J = solve2(k)
        y = 6.0*0.5*T*0 + (9.8*.5*T)*a*.0
        W = {}
        for nm, v in J.items():
            if isinstance(v, np.ndarray) and v.shape == (3,): W[nm] = qr(Kq, v)
            elif isinstance(v, list): W[nm] = [qr(Kq, z) for z in v]
            else: W[nm] = v
        W['t'] = a; W['need'] = k.get('_need', 0); W['len'] = k.get('_len', 0); W['g'] = g
        out.append(W)
    return out
def draw_airs(cases, out, S=70, W=128, H=150):
    from PIL import Image, ImageDraw
    n = 11; im = Image.new('RGB', (n*W, 2*len(cases)*H), (232, 234, 238)); d = ImageDraw.Draw(im)
    for j, (nm, fr) in enumerate(cases):
        for i, J in enumerate(fr):
            for v in (0, 1):
                ox = i*W + W/2; oy = (2*j+v)*H + H*.62
                def P(q): return (ox + (q[0] if v == 0 else -q[2])*S + (0 if v == 0 else 22), oy - q[1]*S)
                dep = (lambda q: q[2]) if v == 0 else (lambda q: -q[0])
                d.polygon([P(q) for q in J['Bt']], fill=(200, 170, 120), outline=(120, 80, 40)); d.line([P(q) for q in J['B']], fill=(120, 80, 40), width=3)
                for a, b, c, w in sorted(BONES, key=lambda t: dep((J[t[0]] + J[t[1]])/2)): d.line([P(J[a]), P(J[b])], fill=c, width=max(2, int(w*.62)))
                x, y = P(J['Head']*.45 + J['Top']*.55); d.ellipse([x-7, y-8, x+7, y+8], fill=(210, 175, 150), outline=(0, 0, 0)); d.line([(x, y), P(J['Nose'])], fill=(0, 0, 0), width=2)
            d.text((i*W+3, 2*j*H+2), '%.2f %s' % (J['t'], ('%.2f>%.2f' % (J['need'], J['len'])) if J['len'] else ''), fill=(90, 90, 90))
        d.text((4, 2*j*H + H - 14), nm, fill=(0, 0, 0)); d.line([0, 2*j*H, n*W, 2*j*H], fill=(150, 150, 155))
    im.save(out, quality=90); print(out, im.size)


# --- whole airs on the frames of a real one (what the simulation and the frame of the animator did, from a dump of game/tests/air_dump.gd), seen from the two cameras that were judged
def qaa(a, v): return qr(np.array(a, float), v)
def sph(el, az):
    """a direction [out, up, forward] by its height over the horizon and how far round to the front (degrees)"""
    e, a = math.radians(el), math.radians(az); return np.array([math.cos(e) * math.cos(a), math.sin(e), math.cos(e) * math.sin(a)])
def minjerk(x): x = min(1, max(0, x)); return x*x*x*(10 - 15*x + 6*x*x)
def clock(gl, hq, lt, long, off=.24):
    """where in its course the free arm is: 0 as he presses, 1 snapped out, 2 settled, 3 and 4 the top of it, 5 as the hand lets go, 6 as the wheels are down (big_air.gd, clock)"""
    h = min(1.0, long / .9); t1, t2 = .28*h, .46*h
    if lt < off: return 5 + min(1, (off - lt)/.18)
    if gl < t1: return gl/t1
    if gl < t2: return 1 + (gl - t1)/(t2 - t1)
    q2 = min(.38, t2/max(long, .3)); xs = [q2, .46, .70, 1.0]
    for i in range(3):
        if hq <= xs[i+1]: return 2 + i + max(0, min(1, (hq - xs[i])/(xs[i+1] - xs[i])))
    return 5
def works3(hq, gl, long):
    """how far he is in the shape of its top, and how far in the one he comes out of it with"""
    k = ss(.14, .46, hq)*ss(.2, .55, long); out = ss(.67, 1.0, hq); return k*(1 - out), out
def free_at(g, c):
    F = FREE[g]; i = min(5, int(c)); k = c - i
    a = [np.array(x, float) for x in F]
    v = a[i] + (a[i+1] - a[i])*k
    return sph(v[0], v[1]), sph(v[2], v[3])
def under_sky(d, qcw, sg):
    """[out, up, forward] of a chest that stood upright -> world, for the chest as it lies (big_air.gd _under_sky)"""
    up = np.array([0, 1.0, 0]); z = qr(qcw, (0, 0, 1)); x = qr(qcw, (1, 0, 0)); z = z - up*z[1]; x = x - up*x[1]
    z = z if np.linalg.norm(z) > np.linalg.norm(x) else np.cross(x, up)
    z = z/np.linalg.norm(z); x = np.cross(up, z)
    return x*(d[0]*sg) + up*d[1] + z*d[2]
LEAN2, ROOM2, FLAT = .62, .42, 1.16
OPENS, LONGEST, GIVE = .405, .08, .02      # (s before the wheels: he begins to open, his legs are longest, and from there they give by so much again (m))
LET_GO = .11
CHEST_LATE, LOOK_Q = .13, (.20, .40)      # (the chest comes out of it so late; from there to there of the turn the eyes go to the coping)
# each grab has its own clock: the hand is on the rail so long after the press, and off it so long before the wheels (three judges, Nov 28: "one clock in all fifteen")
ARRIVE = {'indy': .28, 'melon': .32, 'tail': .33, 'method': .35, 'nose': .33, 'lien': .37, 'mute': .37, 'crail': .38, 'stale': .44}
HOLD_TO = {'indy': .461, 'melon': .46, 'tail': .42, 'method': .53, 'nose': .43, 'lien': .47, 'mute': .45, 'crail': .42, 'stale': .445}
BEND_LEAST = {'lien': .50}
def shape(q, long, arrive=.22):
    """how far he is in the shape of its top (two pulls: to it, and at it), and how far in the one he comes out with; a hand that comes late pulls late"""
    d = min(.16, max(0, (arrive - .22)/max(long, .5)))
    return (.50*ss(.12 + d, .42 + .8*d, q) + .50*ss(.44 + .6*d, .62 + .5*d, q))*ss(.2, .55, long), ss(.80, 1.0, q)
def pulls(q, long, arrive=.22):
    d = min(.16, max(0, (arrive - .22)/max(long, .5))); return ss(.50 + .6*d, .66 + .5*d, q)*ss(.90, .78, q)*ss(.4, .8, long)
PULLS, PULLS_MOST, PULLS_IN, PULLS_ROUND, DIP = .50, 18., .09, (9., 17.), .24
def draft(grab, v, every=6):
    """one air, posed by K and FREE on the dumped frames v; nothing is sprung but the free arm (a first-order lag)"""
    fr = v['frames']; out = []; all_ = max(f['sim'][2] for f in fr); press = next((f['t'] for f in fr if f['down'] > 0), None) if grab else None
    T = fr[-1]['t']; st = [None, None]
    for i, f in enumerate(fr):
        a = f['t']; L = max(f['land_t'], 0.0); Kq = np.array(qm(np.array(f['q'][3]), np.array(f['q'][2])))
        p = course(a, T, L); g = 0; hq = 0; gl = 0; long = 0
        if press is not None and a >= press and grab in SWING and all_ < 40:
            lg = max(T - .24 - press, .3); Kq = qm(Kq, q_ax((0, 1, 0), SWING[grab]*ss(.16, .68, (a - press)/lg)*ss(1.0, .72, (a - press)/lg)))
        if press is not None and a >= press:
            gl = min(a - press, T - .24 - press); long = max(T - .24 - press, .3); g = minjerk((a - press)/.204) if L > .24 else 1 - ss(.24, .06, L); hq = min(1, (a - press)/long)
        boff = np.array((0, .07*ss(.1, .26, a)*ss(.1, .34, L), 0)); tr = np.array([0, 0, 0, 1.0])
        if g > .005:
            k3 = K[grab]; pk, ou = works3(hq, gl, long); h = mix(k3[0], k3[1], pk); e = np.array(k3[0]['board'], float)*(1-pk) + np.array(k3[1]['board'], float)*pk
            if len(k3) > 2: h = mix(h, k3[2], ou); e = e*(1-ou) + np.array(k3[2]['board'], float)*ou
            if len(k3) > 3: p = mix(p, k3[3], .85*ss(.44, .20, L))
            p = mix(p, h, g); tr = slerp(tr, eul((e[1], e[0], e[2])), g); boff = boff*(1-g) + h['boff']*g
        elif grab and press is not None and a > press and len(K[grab]) > 3: p = mix(p, K[grab][3], .85*ss(.44, .20, L))
        if all_ > 40:
            # (a turn that comes by itself: shoulders ahead of it, then open; big_air.gd _wind)
            q_ = 1 - f['sim'][2]/all_ if a > .05 else 0; am = -34*(1 - .55*g)*ss(0, .13, a)*(f['sim'][3] if f['sim'][3] else next(x['sim'][3] for x in fr if x['sim'][3]))
            p['qcr'] = qm(q_ax((0, 1, 0), along(q_)*am), p['qcr']); p['qhr'] = qm(q_ax((0, 1, 0), .48*along(max(0, q_-.10))*am), p['qhr'])
        qh, qc = p['qhr'], p['qcr']; sky = qr(qi(Kq), np.array([0, 1.0, 0])); cu = qr(qc, (0, 1, 0)); an = math.acos(max(-1, min(1, float(np.dot(cu, sky))))); lf = LEAN2 + .10*g
        if an > lf:
            to = lf + ROOM2*(1-math.exp(-(an-lf)/ROOM2)); full = arc(cu, sky); up = slerp(np.array([0, 0, 0, 1.0]), full, (an-to)/an); qc = qm(up, qc); qh = qm(slerp(np.array([0, 0, 0, 1.0]), up, .42), qh)
        hips = np.array(p['hips'], float) + np.array((0, .10*ss(.08, .3, a)*ss(.1, .4, L)*(1 if grab else .5), 0)); boff = boff + np.array((0, .10*ss(.08, .3, a)*ss(.1, .4, L), 0))*0
        arm, arm2 = p['arm'], p['arm2']; free = None
        if g > .005 and grab in FREE:
            s = 1 - GRAB[grab][0]; u, l = free_at(grab, clock(gl, hq, L, long))
            def put(qc_, sg, du, dl, u=u, l=l, g=g, Kq=Kq):
                r = []
                for j, (d, b0) in enumerate(((u, du), (l, dl))):
                    c = qr(qi(Kq), under_sky(d, qm(Kq, qc_), sg)); c = b0 + (c - b0)*ss(.02, .3, g); c = c/np.linalg.norm(c)
                    cw = qr(Kq, c); st[j] = cw if st[j] is None else st[j] + (cw - st[j])*(1 - math.exp(-(1/60)/.05)); st[j] = st[j]/np.linalg.norm(st[j]); r.append(qr(qi(Kq), st[j]))
                return r
            free = (s, put)
        else: st = [None, None]
        k = dict(hips=hips, qh=qh, qc=qc, qd=p['qhd'], boff=boff, qb=tr, grab=grab if g > .6 else None, arm=arm, arm2=arm2, kn=p['kn'], free=free, sky=sky)
        J = solve2(k); W = {}
        if i % every: continue
        for nm, x in J.items():
            if isinstance(x, np.ndarray) and x.shape == (3,): W[nm] = qr(Kq, x)
            elif isinstance(x, list): W[nm] = [qr(Kq, z) for z in x]
            else: W[nm] = x
        W['t'] = a; W['need'] = k.get('_need', 0); W['len'] = k.get('_len', 0); W['g'] = g; W['pk'] = 0 if g < .01 else works3(hq, gl, long)[0]
        out.append(W)
    return out
def draw_draft(cases, out, S=74, W=132, H=150):
    """rows of two: along the coping with the wall to the right (the judged camera), and from the ramp at the wall, a little from below (the game's)"""
    from PIL import Image, ImageDraw
    n = max(len(fr) for _, fr in cases); im = Image.new('RGB', (n*W, 2*len(cases)*H), (206, 218, 232)); d = ImageDraw.Draw(im)
    for j, (nm, fr) in enumerate(cases):
        for i, J in enumerate(fr):
            for v in (0, 1):
                ox = i*W + W/2; oy = (2*j+v)*H + H*.60
                def P(q): return (ox + (-q[2] if v == 0 else q[0])*S, oy - (q[1] if v == 0 else q[1]*.94 + q[2]*.34)*S)
                dep = (lambda q: q[0]) if v == 0 else (lambda q: q[2])
                d.polygon([P(q) for q in J['Bt']], fill=(170, 130, 80), outline=(90, 60, 30)); d.line([P(q) for q in J['B']], fill=(90, 60, 30), width=4)
                for q in J['Wh']: x, y = P(q); d.ellipse([x-3, y-3, x+3, y+3], fill=(60, 60, 60))
                for a, b, c, w in sorted(BONES, key=lambda t: dep((J[t[0]] + J[t[1]])/2)): d.line([P(J[a]), P(J[b])], fill=c, width=max(3, int(w*.8)))
                x, y = P(J['Head']*.45 + J['Top']*.55); d.ellipse([x-8, y-9, x+8, y+9], fill=(210, 175, 150), outline=(0, 0, 0)); d.line([(x, y), P(J['Nose'])], fill=(0, 0, 0), width=2)
            d.text((i*W+3, 2*j*H+2), '%.2f %.2f %s' % (J['t'], J['pk'], ('%.2f' % J['len']) if J['len'] else ''), fill=(60, 60, 60)); d.text((i*W+3, 2*j*H+H-12), 'k %.0f %.0f' % (J['LeftKnee'], J['RightKnee']), fill=(60, 60, 60))
        d.text((4, 2*j*H + 14), nm, fill=(0, 0, 0)); d.line([0, 2*j*H, n*W, 2*j*H], fill=(120, 120, 130))
    im.save(out, quality=90); print(out, im.size)

if __name__ == '__main__':
    what = sys.argv[1] if len(sys.argv) > 1 else ''
    if what == 'export': export(sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, 'game/anim/big_air.json'))
    elif what == 'poses': draw([(g, K[g]) for g in (sys.argv[3:] or K)], sys.argv[2])
    elif what == 'airs': draw_airs([(a, air(None if a.split(':')[0] == 'none' else a.split(':')[0], float(a.split(':')[1]))) for a in sys.argv[3:]], sys.argv[2])
    elif what == 'draft':      # draft OUT.jpg DUMP.json grab ... : on the frames of the dump
        d = json.load(open(sys.argv[3])); draw_draft([(g, draft(None if g.split(':')[0] == 'none' else g.split(':')[0], d['%s %s' % (g.split(':')[0], g.split(':')[1] if ':' in g else '0')])) for g in sys.argv[4:]], sys.argv[2])
    else: print(__doc__)
