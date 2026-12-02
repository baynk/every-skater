"""What players of every skill make of two minutes, beside the one who skates round (the middle run and the mean of all places).
  python3 tools/measure/low_skill.py TAPES.jsonl...
TAPES: rows of game/tests/prove/bots_tapes.gd (one a whole run: bot, place, points by the game's own score, its hands)."""
import json,sys,collections,statistics as st
R=collections.defaultdict(list)
for p in sys.argv[1:]:
    for l in open(p):
        if not l.startswith('{'): continue
        try: r=json.loads(l)
        except Exception: continue
        R[r['bot'] if 'skill' not in r or '@' in r['bot'] else r['bot']].append(r)
def med(x): return st.median(x)
v=[r['total'] for r in R['varied']]
vb=[r.get('bank',0) for r in R['varied']]
print('varied: %d runs, middle %d, mean %d'%(len(v),med(v),st.mean(v)))
for b in sorted(R,key=lambda b:-med([r['total'] for r in R[b]])):
    t=[r['total'] for r in R[b]]
    print('%-46s %3d runs  middle %7d  %4.0f%% of varied middle   mean %7d  %4.0f%%   best %7d'%(b,len(t),med(t),100*med(t)/med(v),st.mean(t),100*st.mean(t)/st.mean(v),max(t)))
