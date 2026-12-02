"""How people lie and slide after a fall that was filmed and tracked (research/track/*.json): how bent they are.
  python3 tools/falls/real_rest.py
Per picture from when the trunk is down (pelvis and neck within 0.45 m of the lowest joint): the knees (180: straight), the hips (180: straight), how long he is from crown to the
further ankle over how long he is stood up (1: laid out), the elbows. `laid`: share of those pictures in which both knees and both hips are over 150 and the trunk is straight."""
import json, math
NAMES = ['may_slam_bail', 'may_bowl_slam', 'br4_fall', 'gos_fall', 'gos_fall_body', 'ilo_j1_fall', 'ilo_j2_fall', 'ilo_j3_fall', 'ilo_nb_fall', 'nis5_fall', 'nis_sit', 'br4_hands', 'bak_getup', 'gos_slip']
def sub(a, b): return [x - y for x, y in zip(a, b)]
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def ln(a): return math.sqrt(dot(a, a))
def ang(u, v): return math.degrees(math.acos(max(-1, min(1, dot(u, v) / max(1e-9, ln(u) * ln(v))))))
print('%-14s %5s %5s | %s' % ('', 'fps', 'pics', 'median of: lower knee, higher knee, lower hip, higher hip (degrees, 180 straight), length share (1 laid out), nearer elbow | laid out (share) | last picture'))
for n in NAMES:
    try: d = json.load(open('research/track/%s.json' % n))
    except Exception: continue
    F = d['frames']
    J0 = F[0]['joints']
    leg = sum(ln(sub(F[0]['joints']['hip_' + s], F[0]['joints']['knee_' + s])) + ln(sub(F[0]['joints']['knee_' + s], F[0]['joints']['ankle_' + s])) for s in 'lr') / 2
    tr = ln(sub(J0['pelvis'], J0['neck']))
    tall = leg + tr + 0.28
    rows = []
    for f in F:
        j = f['joints']
        low = min(v[2 if abs(v[2]) < 9 else 1] for v in j.values()) if False else min(v[1] for v in j.values())
        kn = []; hp = []; el = []
        for s in 'lr':
            kn.append(ang(sub(j['hip_' + s], j['knee_' + s]), sub(j['ankle_' + s], j['knee_' + s])))
            hp.append(ang(sub(j['neck'], j['pelvis']), sub(j['knee_' + s], j['hip_' + s])))
            el.append(ang(sub(j['shoulder_' + s], j['elbow_' + s]), sub(j['wrist_' + s], j['elbow_' + s])))
        far = max(ln(sub(j['head'] if 'head' in j else j['neck'], j['ankle_' + s])) for s in 'lr')
        down = j['pelvis'][1] < low + 0.45 and j['neck'][1] < low + 0.60
        rows.append((f['t'], down, min(kn), max(kn), min(hp), max(hp), far / tall, min(el)))
    D = [r for r in rows if r[1]]
    if len(D) < 3:
        print('%-14s %5.0f %5d | never down' % (n, d.get('fps', 0) or 0, len(F))); continue
    med = lambda k: sorted(r[k] for r in D)[len(D) // 2]
    laid = sum(1 for r in D if r[2] > 150 and r[4] > 150) / len(D)
    print('%-14s %5.0f %5d | %4.0f %4.0f %4.0f %4.0f  %.2f %4.0f | %.2f | %4.0f %4.0f %4.0f %4.0f %.2f' % ((n, d.get('fps', 0) or 0, len(D)) + tuple(med(k) for k in range(2, 8)) + (laid,) + tuple(D[-1][2:7])))
