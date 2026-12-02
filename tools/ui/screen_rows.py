import sys, json, numpy as np
sys.path.insert(0,'tools/measure')
import ours_all as O
recs=sys.argv[1:]
class Box(dict):
    def add(self,k,v):
        if v is None: return
        self.setdefault(k,[]).append(float(v))
B=Box()
for p in recs:
    r=O.load(p)
    O.screen(r,B)
    O.manuals(r,B)
    # touchdown to what the line is worth, when it is the sum that is paid: the last landing (or end of a grind or manual) of a line to the picture in which the figure of the line first says what is paid
    W=[e for e in r.ev if e['e']=='hud_worth']
    lands=[e['t'] for e in r.ev if e['e'] in ('land','grind_end','manual_end')]
    for e in r.ev:
        if e['e']=='score' and e.get('k')=='bank' and float(e.get('value') or 0)>0:
            L=[t for t in lands if t<=e['t']+1e-6]
            if not L: continue
            w=[x for x in W if x['t']<=e['t']+0.02]
            # the last time it changed to the paid value before the pay
            hit=None
            for x in w:
                if x['value']==int(e['value']): hit=x['t']
                elif x['value']>=0 : hit=None if x['value']!=int(e['value']) else hit
            if hit is not None: B.add('touchdown_to_worth',max(0.0,hit-L[-1]))
            else: B.add('never_shown_before_pay',1)
for k in sorted(B):
    if k.startswith(('hud.','manual.meter_to_name','touch','never')):
        v=np.array(B[k]); print('%-40s n=%3d  median %.3f  p10 %.3f  p90 %.3f'%(k,len(v),np.median(v),np.percentile(v,10),np.percentile(v,90)))
