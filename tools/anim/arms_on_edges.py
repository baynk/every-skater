#!/usr/bin/env python3
"""arms_on_edges.py [OURS.json]   elbows, upper arms and forearms over the level, and wrists over the hips, of tracked people on edges (front and back arm, the middle of the time on it), and of ours (a dump of tests/_stick2.gd)."""
import os
import json,math,sys
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'research', 'track') + '/'
cuts=json.load(open(T+'moves.json'))['moves']
def ang(a,b,c):
    u=[a[i]-b[i] for i in range(3)]; v=[c[i]-b[i] for i in range(3)]
    return math.degrees(math.acos(max(-1,min(1,sum(x*y for x,y in zip(u,v))/(math.dist(a,b)*math.dist(c,b))))))
def elev(a,b): return math.degrees(math.asin((b[1]-a[1])/math.dist(a,b)))
def out(a,b): # direction in plan: along (+nose) / toe side, degrees from the nose, + to the toe side
    return math.degrees(math.atan2(b[2]-a[2],b[0]-a[0]))
R=[]
for mv in ['fifty_fifty','five_o','nosegrind','crooked','feeble','boardslide','noseslide','tailslide']:
    for c in cuts[mv]:
        s=json.load(open(T+c['segment']+'.json')); ev=c['events']
        a=ev.get('lock_in',ev.get('coping',ev.get('slide',ev.get('nose_lift',0)))); b=ev.get('off')
        if b is None: continue
        fr=[f for f in s['frames'] if c['t0']+a+0.03<=f['t']<=c['t0']+b-0.02]
        if not fr: continue
        m=lambda g:sorted(g(f) for f in fr)[len(fr)//2]
        o=[]
        for side,sh in (('l','front'),('r','back')):
            bad=c['arms'].get('wrist_'+side,0)>0.45 or c['arms'].get('elbow_'+side,0)>0.45
            J=lambda f,n: f['joints'][n+'_'+side]
            o.append((bad,m(lambda f:ang(J(f,'shoulder'),J(f,'elbow'),J(f,'wrist'))),m(lambda f:elev(J(f,'shoulder'),J(f,'elbow'))),m(lambda f:elev(J(f,'elbow'),J(f,'wrist'))),m(lambda f:J(f,'wrist')[1]-f['joints']['pelvis'][1]),m(lambda f:J(f,'wrist')[1]-J(f,'shoulder')[1]),m(lambda f:out(J(f,'shoulder'),J(f,'wrist')))))
        R.append((mv,o))
        print('%-11s %-15s'%(mv,c['segment']),' | '.join('%s elbow %3.0f upper %4.0f fore %4.0f wrist-hip %.2f wrist-sh %.2f dir %4.0f'%((('?' if x[0] else ' '),)+x[1:]) for x in o))
def q(v,p): v=sorted(v); return v[int(p*(len(v)-1))]
for i,n in ((0,'front'),(1,'back')):
    v=[o[i] for _,o in R if not o[i][0]]
    print(n,len(v),'elbow %.0f %.0f %.0f upper %.0f %.0f %.0f fore %.0f %.0f %.0f wrist-hip %.2f %.2f %.2f'%tuple(sum(([q([x[k] for x in v],.15),q([x[k] for x in v],.5),q([x[k] for x in v],.85)] for k in (1,2,3,4)),[])))
d=json.load(open(sys.argv[1])) if len(sys.argv)>1 else {}
for k,x in d.items():
    if 'lock_in' not in x['ev']: continue
    a,b=x['ev']['lock_in'],x['ev']['off']
    fr=[f for f in x['fr'] if a+.1<=f['t']<=b-.05]
    m=lambda g:sorted(g(f) for f in fr)[len(fr)//2]
    print('OURS %-10s'%k,' | '.join('elbow %3.0f upper %4.0f fore %4.0f wrist-hip %.2f wrist-sh %.2f dir %4.0f'%(m(lambda f:ang(f[s+'UA'],f[s+'LA'],f[s+'H'])),m(lambda f:elev(f[s+'UA'],f[s+'LA'])),m(lambda f:elev(f[s+'LA'],f[s+'H'])),m(lambda f:f[s+'H'][1]-f['HIPS'][1]),m(lambda f:f[s+'H'][1]-f[s+'UA'][1]),m(lambda f:out(f[s+'UA'],f[s+'H']))) for s in ('L','R')))
