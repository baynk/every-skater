"""Of a log of play (rounds/NN/*/log/log.json): the jumps with L while "now" stood (0.36 s before or less), and what came of them; those that failed are written out.
  python3 tools/ui/now_pressed.py rounds/06 player last_critic"""
import collections
import json
import os
import sys

S = os.path.join(os.path.abspath(sys.argv[1]), '')
tot=collections.Counter()
for who in sys.argv[2:]:
    ev=json.load(open(S+who+'/log/log.json'))['events']
    print('==',who)
    for i,e in enumerate(ev):
        if e['e']!='air' or e.get('kind')!='pop' or not e['said'].get('lock'): continue
        # grind pop? skip if previous pop had grind
        if any(x['e']=='pop' and x['frame']==e['frame'] and x.get('grind') for x in ev[max(0,i-2):i]): continue
        # press = last load before
        load=None; between=[]
        for j in range(i-1,max(-1,i-14),-1):
            x=ev[j]
            if x['t']>e['t']: break
            if x['e']=='load': load=x; break
            between.append(x['e'])
        lt=load['t'] if load else None
        now_press=load['said']['now'] if load else 9
        now_pop=e['said']['now']
        out=None; after=[]
        for x in ev[i+1:i+14]:
            if x['t']<e['t'] or x['t']>e['t']+1.6: break
            if x['e'] in('lock',): out='lock '+x['type']; break
            if x['e'] in('land','bail','wall','grab') and x['e']!='grab': out=x['e']; 
            if x['e']=='missed': out=(out or '')+' missed '+x['why']+' %.2f'%x.get('off',0); break
            if x['e']=='meant': after.append('meant')
            if x['e'] in('brush','bump','aim','stumble','flip','manual','clip'): after.append(x['e']+(' %.2f'%x['off'] if x['e']=='aim' else ''))
            if out and x['t']>e['t']+0.05 and x['e'] in('load','push'): break
            if out=='bail': break
        ok = out and out.startswith('lock')
        key='now' if min(now_press,now_pop)<0.36 else 'none'
        tot[who,key,bool(ok)]+=1
        if key=='now' and not ok:
            print(e['frame'],'t %.2f'%e['t'],'hold %.2f'%(e['t']-lt) if lt is not None else 'noload','now@press %.2f @pop %.2f'%(now_press,now_pop),'prompt',e['said']['prompt'] or (load or e)['said']['prompt'],'pow %.2f'%next((x['pow'] for x in ev[max(0,i-3):i+1] if x['e']=='pop' and x['frame']==e['frame']),-1),'| before:',[b for b in between if b not in('pop_start','pop')],'| after:',after,'|',out)
print(dict(tot))
