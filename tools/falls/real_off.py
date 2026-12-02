"""How people step off a board and run it out: five that were filmed and tracked (research/track/*.json, thirty pictures a second), for the
limits of t26: test_who_is_slow_steps_off.   python3 tools/falls/real_off.py
feet:   when a foot comes down after the touch or the slip (events of the track; s)
hips:   how low the hips come, as a share of how high they are when he stands (the last third of the clip)
lean:   how far the trunk (hips to neck) leans at most (degrees), and when it is within 15 degrees of upright for good (s)
turns:  how fast a thigh, shin, upper arm or forearm turns at most (degrees in a sixtieth of a second; nine of ten are below the second number)
hands:  how far out from the trunk the hands go at most (m)"""
import json, math
N = ['man_side_off', 'man_step_off', 'man_sketchy_off', 'man_kf_off', 'gos_stumble']
def sub(a, b): return [x - y for x, y in zip(a, b)]
def ln(a): return math.sqrt(sum(x * x for x in a))
def ang(u, v): return math.degrees(math.acos(max(-1, min(1, sum(x * y for x, y in zip(u, v)) / max(1e-9, ln(u) * ln(v))))))
for n in N:
    d = json.load(open('research/track/%s.json' % n)); F = d['frames']; ev = d['events']
    t0 = min([e['t'] for k, e in ev.items() if k in ('touchdown', 'slip')] or [0.0])
    feet = sorted((round(e['t'] - t0, 2), k) for k, e in ev.items() if e['t'] >= t0)
    low = lambda f: min(f['joints'][k][1] for k in ('ankle_l', 'ankle_r', 'toe_l', 'toe_r'))
    hips = [f['joints']['pelvis'][1] - low(f) for f in F]
    last = sorted(hips[-len(hips) // 3:]); stand = last[len(last) // 2]
    lean = [ang(sub(f['joints']['neck'], f['joints']['pelvis']), [0, 1, 0]) for f in F]
    up = next((F[i]['t'] - t0 for i in range(len(F)) if F[i]['t'] >= t0 and all(a <= 15 for a in lean[i:])), None)
    turns = []
    for i in range(1, len(F)):
        dt = max(1e-3, F[i]['t'] - F[i - 1]['t'])
        for a, b in [('hip_l', 'knee_l'), ('hip_r', 'knee_r'), ('knee_l', 'ankle_l'), ('knee_r', 'ankle_r'), ('shoulder_l', 'elbow_l'), ('shoulder_r', 'elbow_r'), ('elbow_l', 'wrist_l'), ('elbow_r', 'wrist_r')]:
            turns.append(ang(sub(F[i]['joints'][b], F[i]['joints'][a]), sub(F[i - 1]['joints'][b], F[i - 1]['joints'][a])) / dt / 60)
    turns.sort()
    out = max(ln(sub(f['joints'][h], f['joints']['chest'])[::2]) for f in F for h in ('wrist_l', 'wrist_r'))
    print('%-16s %s | hips %.2f | lean %.0f upright %s | turns %.1f (%.1f) | hands %.2f' % (n, feet, min(hips) / stand, max(lean), None if up is None else round(up, 2), turns[-1], turns[int(len(turns) * .9)], out))
