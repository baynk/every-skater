import json,sys
a=[]
for p in sys.argv[1:]: a+=json.load(open(p))
print('%-18s %4s %5s %5s %4s %5s %5s %5s %5s %5s | %5s %5s %5s | %5s %5s %5s %5s | %s'%('name','v','dist','k','spun','over','ftup','rest','lie','down','flag','fl_l','twit','gap','deep','drise','head','who'))
for m in a:
    if not m['fell']: print(m['name'],'did not fall'); continue
    w=m['v0']**2/(2*0.55*9.81)
    print('%-18s %4.1f %5.2f %5.2f %4.0f %5.2f %5.2f %5.2f %5.2f %5.2f | %5.2f %5.2f %5.1f | %5.3f %5.3f %5.3f %5.1f | %s %s@%.2f(%d) start %.3f%s vt %.1f v %.1f%s sit %.2f stand %.2f q %.0f back %.2f lead %s reach %.2f give %.0f knee %.0f snap %.0f slam %s %s'%(m['name'],m['v0'],m['dist'],m['dist']/max(w,.01),m['spun'],m['over'],m['foot_up'],m['rest_t'],m['lie'],m['down_t'],m['flag'],m['flag_lie'],m['twitch'],m['gap'],m['deep'],m['deep_rise'],m['head_v'],m['twitch_who'],m['deep_who'],m['deep_t'],m['deep_n'],m.get('start_p',-1),m.get('start_who',''),m.get('start_vt',-1),m.get('start_v',-1),m.get('start_v_who',''),m.get('sit',-1),m.get('stand',-1),m.get('rise_quick',-1),m.get('back',-1),('%.2f'%m['hand_lead']) if 'hand_lead' in m else '-',m.get('reach',-1),m.get('give',-1),m['knee'],m['snap'],('%.3f'%m['slam_late']) if 'slam_late' in m else '-','PARKED' if m['parked'] else ''))
import statistics as st
F=[m for m in a if m['fell']]
def q(k,f=lambda x:x): 
    v=sorted(f(m[k]) for m in F if k in m) or [0]
    return 'med %.3f p90 %.3f max %.3f'%(v[len(v)//2],v[int(len(v)*.9)],v[-1])
for k in ['flag','flag_lie','twitch','settle','late_turn','gap','deep','deep_rise','head_v','start_p','start_vt','rise_quick','back','snap','lie','down_t']:
    print('  ',k,q(k))
print('   head<3: %.2f'%(sum(m['head_v']<3 for m in F)/len(F)), 'stand %d of %d'%(sum(m.get('stand',-1)>0 for m in F),sum(m['rise_t']>=0 for m in F)), 'parked',sum(m['parked'] for m in F))
