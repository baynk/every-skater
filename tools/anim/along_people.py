#!/usr/bin/env python3
"""along_people.py [OURS.json]   how far the trunk of tracked people leans along the board (+ to the nose) and to the toe side, and how high their hips are, at the moments of ollies and flips; and ours (a dump of tests/_stick2.gd)."""
import json,math,sys
import os
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'research', 'track') + '/'
cuts=json.load(open(T+'moves.json'))['moves']
def ang(a,b):
    d=[b[i]-a[i] for i in range(3)]
    return math.degrees(math.atan2(d[0],d[1])), math.degrees(math.atan2(d[2],d[1]))
rows=[]
seen=set()
TAGS=['crouch_low','pop','pop+.05','pop+.10','apex','catch','touchdown','td+.10','td+.20','td+.35']
def tm(ev,tag):
    if tag in ev: return ev[tag]
    if tag.startswith('pop+') and 'pop' in ev: return ev['pop']+float(tag[4:])
    if tag.startswith('td+') and 'touchdown' in ev: return ev['touchdown']+float(tag[3:])
res={}
for mv in ['ollie','kickflip','heelflip','tre_flip','shoveit','varial_kickflip','bs_flip','fs_flip','fs180','shoveit_360','inward_heelflip']:
    for c in cuts[mv]:
        ev=c['events']
        if 'pop' not in ev: continue
        s=json.load(open(T+c['segment']+'.json'))
        o=[]
        for tag in TAGS:
            t=tm(ev,tag)
            if t is None: o.append(None); continue
            t+=c['t0']
            f=min(s['frames'],key=lambda f:abs(f['t']-t))
            if abs(f['t']-t)>0.06: o.append(None); continue
            j=f['joints']; a=ang(j['pelvis'],j['neck'])
            hip=f['angles'].get('hip_height')
            kn=(f['angles']['knee_l'],f['angles']['knee_r'])
            o.append((round(a[0]),round(a[1]),round(hip,2) if hip else None,round(kn[0]),round(kn[1])))
        print('%-10s %-14s'%(mv,c['segment']),' '.join('%14s'%(('%d/%d %.2f'%(x[0],x[1],x[2])) if x else '-') for x in o))
        for tag,x in zip(TAGS,o):
            if x: res.setdefault(tag,[]).append(x)
print()
for tag in TAGS:
    v=res.get(tag,[])
    def q(k,p):
        w=sorted(x[k] for x in v if x[k] is not None); return w[int(p*(len(w)-1))]
    print('%-10s n %d along: %d %d %d | fwd %d %d %d | hip %.2f %.2f %.2f | knee f %d b %d'%(tag,len(v),q(0,.1),q(0,.5),q(0,.9),q(1,.1),q(1,.5),q(1,.9),q(2,.1),q(2,.5),q(2,.9),q(3,.5),q(4,.5)))
# ours
if len(sys.argv)>1:
    for m,d in json.load(open(sys.argv[1])).items():
        ev=d['ev']; fr=d['fr']
        o=[]
        for tag in TAGS:
            t={'crouch_low':ev['pop']-0.03,'apex':(ev['pop']+ev['touch'])/2,'touchdown':ev['touch']}.get(tag) or tm({**ev,'touchdown':ev['touch']},tag)
            if t is None: o.append('-'); continue
            f=min(fr,key=lambda f:abs(f['t']-t))
            a=ang(f['HIPS'],f['NECK'])
            h=(f['LUL'][1]+f['RUL'][1])/2/0.946
            o.append('%d/%d %.2f'%(round(a[0]),round(a[1]),h))
        print('OURS %-18s'%m,' '.join('%14s'%x for x in o))
