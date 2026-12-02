"""How fast hands and feet go past the hips of people who fall (research/track/*.json; m/s, pelvis-relative, body scaled to 1.75 m).
  python3 tools/falls/real_loose.py
before: the 0.35 s before the trunk is at its lowest speed-down (the pelvis first under 0.35 m); after: the 0.5 s from then on."""
import json, math
NAMES = ['may_slam_bail', 'may_bowl_slam', 'br4_fall', 'gos_fall', 'gos_fall_body', 'ilo_j1_fall', 'ilo_j2_fall', 'ilo_j3_fall', 'ilo_nb_fall', 'nis5_fall', 'gos_slip']
def sub(a, b): return [x - y for x, y in zip(a, b)]
def ln(a): return math.sqrt(sum(x * x for x in a))
def q(v, p):
    v = sorted(v); return v[min(len(v) - 1, int(p * len(v)))] if v else float('nan')
print('%-14s %5s | hands before: median 90%%  most | after | feet before | after' % ('', 'fps'))
allb = {'hb': [], 'ha': [], 'fb': [], 'fa': []}
for n in NAMES:
    try: d = json.load(open('research/track/%s.json' % n))
    except Exception: continue
    F = d['frames']
    down = None
    for f in F:
        low = min(v[1] for v in f['joints'].values())
        if f['joints']['pelvis'][1] - low < 0.42:
            down = f['t']; break
    if down is None: down = F[-1]['t'] - 0.2
    r = {'hb': [], 'ha': [], 'fb': [], 'fa': []}
    for i in range(1, len(F)):
        a, b = F[i - 1], F[i]
        dt = b['t'] - a['t']
        if dt <= 0: continue
        t = b['t'] - down
        for k, names in (('h', ('wrist_l', 'wrist_r')), ('f', ('ankle_l', 'ankle_r'))):
            for j in names:
                v = ln(sub(sub(b['joints'][j], b['joints']['pelvis']), sub(a['joints'][j], a['joints']['pelvis']))) / dt
                if -0.35 <= t < 0: r[k + 'b'].append(v)
                elif 0 <= t < 0.5: r[k + 'a'].append(v)
    for k in r: allb[k] += r[k]
    s = ' | '.join('%.1f %.1f %.1f' % (q(r[k], .5), q(r[k], .9), q(r[k], 1.0)) for k in ('hb', 'ha', 'fb', 'fa'))
    print('%-14s %5.0f | %s' % (n, d.get('fps', 0) or 0, s))
print('%-14s %5s | %s' % ('all', '', ' | '.join('%.1f %.1f %.1f' % (q(allb[k], .5), q(allb[k], .9), q(allb[k], 1.0)) for k in ('hb', 'ha', 'fb', 'fa'))))
