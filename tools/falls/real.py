"""What people do with their legs, arms and heads in falls that were filmed and tracked (research/track/*.json): for the limits of tests/cases/t26_falls.gd.
  python3 tools/falls/real.py
posed: the longest time in which the angles of both hips and both knees stay within 4 degrees of what they were (seconds), while he falls
turn:  how fast a thigh, shin, upper arm, forearm, trunk turns (degrees a second): median and most
hand:  how far the nearer hand is from the head when the trunk is lowest (m); hands behind the hips (share of the pictures before the body is down)"""
import json, math, sys, glob
NAMES = ['may_slam_bail', 'br4_fall', 'gos_fall', 'gos_fall_body', 'ilo_j1_fall', 'ilo_j2_fall', 'ilo_j3_fall', 'ilo_nb_fall', 'nis5_fall', 'nis_sit', 'br4_hands', 'ilo_j1_getup', 'ilo_j2_getup', 'ilo_j3_getup', 'ilo_nb_getup', 'bak_getup']
def sub(a, b): return [x - y for x, y in zip(a, b)]
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def ln(a): return math.sqrt(dot(a, a))
def ang(u, v):
    c = dot(u, v) / max(1e-9, ln(u) * ln(v))
    return math.degrees(math.acos(max(-1, min(1, c))))
print('%-14s %5s %6s | %6s | %s' % ('', 'fps', 'secs', 'posed', 'deg/s median (most): thigh shin upper-arm forearm trunk | still: longest time in which nothing turns faster than 20 deg/s'))
for n in NAMES:
    d = json.load(open('research/track/%s.json' % n))
    F = d['frames']
    rows = []
    for f in F:
        j = f['joints']
        rows.append([f['t'], *[ang(sub(j['spine' if 0 else 'neck'], j['pelvis']), sub(j['knee_' + s], j['hip_' + s])) for s in 'lr'], *[ang(sub(j['hip_' + s], j['knee_' + s]), sub(j['ankle_' + s], j['knee_' + s])) for s in 'lr']])
    best = 0
    for a in range(len(rows)):
        b = a
        while b + 1 < len(rows) and all(abs(rows[b + 1][k] - rows[a][k]) <= 4 for k in range(1, 5)):
            b += 1
        best = max(best, rows[b][0] - rows[a][0])
    seg = {'thigh': [('hip_l', 'knee_l'), ('hip_r', 'knee_r')], 'shin': [('knee_l', 'ankle_l'), ('knee_r', 'ankle_r')], 'uarm': [('shoulder_l', 'elbow_l'), ('shoulder_r', 'elbow_r')], 'farm': [('elbow_l', 'wrist_l'), ('elbow_r', 'wrist_r')], 'trunk': [('pelvis', 'neck')]}
    out = []
    most_all = [0] * (len(F) - 1)
    for k, L in seg.items():
        v = []
        for i in range(1, len(F)):
            dt = F[i]['t'] - F[i - 1]['t']
            for a, b in L:
                w = ang(sub(F[i]['joints'][b], F[i]['joints'][a]), sub(F[i - 1]['joints'][b], F[i - 1]['joints'][a])) / max(dt, 1e-3)
                v.append(w)
                most_all[i - 1] = max(most_all[i - 1], w)
        v.sort()
        out.append('%s %.0f (%.0f)' % (k, v[len(v) // 2], v[-1]))
    still = cur = 0
    for i, w in enumerate(most_all):
        cur = cur + F[i + 1]['t'] - F[i]['t'] if w < 20 else 0
        still = max(still, cur)
    print('%-14s %5.1f %6.2f | %6.2f | %s | still %.2f' % (n, d['fps'], F[-1]['t'] - F[0]['t'], best, '  '.join(out), still))
