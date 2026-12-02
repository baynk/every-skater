"""How fast people who fall fold and how far (research/track/*.json, the eleven falls of real_loose.py; degrees a second over a tenth of a second, the mean of both legs).
  python3 tools/falls/real_fold.py
hip: the angle neck - hip - knee (180 straight); knee: hip - knee - ankle; both: their sum. fast: the most it closes in a tenth of a second; least: how small the hip's angle gets (the nearer leg)."""
import json, math
from real_loose import NAMES, sub, ln
def ang(u, v): return math.degrees(math.acos(max(-1, min(1, sum(a * b for a, b in zip(u, v)) / max(1e-9, ln(u) * ln(v))))))
out = []
for n in NAMES:
    try: d = json.load(open('research/track/%s.json' % n))
    except Exception: continue
    F = d['frames']
    rows = []
    for f in F:
        j = f['joints']
        h = [ang(sub(j['neck'], j['pelvis']), sub(j['knee_' + s], j['hip_' + s])) for s in 'lr']
        k = [ang(sub(j['hip_' + s], j['knee_' + s]), sub(j['ankle_' + s], j['knee_' + s])) for s in 'lr']
        rows.append((f['t'], sum(h) / 2, sum(k) / 2, min(h)))
    fast = [0, 0, 0]
    for i in range(len(rows)):
        for m in range(i + 1, len(rows)):
            dt = rows[m][0] - rows[i][0]
            if dt < 0.095: continue
            for c, g in enumerate((lambda r: r[1], lambda r: r[2], lambda r: r[1] + r[2])):
                fast[c] = max(fast[c], (g(rows[i]) - g(rows[m])) / dt)
            break
    least = min(r[3] for r in rows)
    out.append((fast, least))
    print('%-14s hip %4.0f knee %4.0f both %4.0f | least %3.0f' % (n, *fast, least))
m = lambda v: sorted(v)[len(v) // 2]
print('middle hip %.0f knee %.0f both %.0f least %.0f | most hip %.0f knee %.0f both %.0f least %.0f' % (*[m([o[0][c] for o in out]) for c in range(3)], m([o[1] for o in out]), *[max(o[0][c] for o in out) for c in range(3)], min(o[1] for o in out)))
