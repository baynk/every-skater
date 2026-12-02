# what the tests of t26_falls.gd say about a dump of the lab, without running it again
import json,sys
a=[]
for p in sys.argv[1:]: a+=json.load(open(p))
F=[m for m in a if m['fell'] and not m.get('walked')]
W=[m for m in a if m['fell'] and m.get('walked')]
def med(v):
    v=sorted(v); return v[len(v)//2] if v else -1
def share(L,f): return sum(bool(f(m)) for m in L)/max(1,len(L))
def line(name,ok,txt): print('%-4s %-26s %s'%('ok' if ok else 'NOT',name,txt))
bad=[m['name'] for m in F if not(m['rested'] or m['kind']=='transition')]
line('rest',not bad,'never at rest: %s'%bad)
fl=[(m['name'],m['dist']/(m['v0']**2/(2*.55*9.81))) for m in F if m['kind'] in('flat','flip') and m['v0']>=5.5]
off=[(n,round(k,2)) for n,k in fl if not .7<=k<=1.3]
line('distance',not off and .85<=med([k for n,k in fl])<=1.15,'median %.2f off %s'%(med([k for n,k in fl]),off))
d={m['name']:m['dist'] for m in F}
line('ground',d['smooth 7']>1.12*d['brick 7'] and d['grass 7']<.85*d['smooth 7'],'smooth %.2f brick %.2f grass %.2f'%(d['smooth 7'],d['brick 7'],d['grass 7']))
st=[(m['name'],round(m['end_y'],2)) for m in F if any(m['name'].startswith(w) for w in['down bank','down steep','stairs 5','stairs 7','stairs landed']) and m['end_y']>=.55]
hu=[(m['name'],round(m['along'],2)) for m in F if any(m['name'].startswith(w) for w in['ledge','narrow ledge','kerb','pad','bar']) and m['v0']>5 and m['along']<=.45*m['v0']**2/(2*.55*9.81)]
line('bottom/over',not st and not hu,'%s %s'%(st,hu))
fast=[m for m in F if (m['kind']=='hung' or m['why']=='Went over the nose') and m['kind']!='down' and m['v0']>6.6]
al=[m for m in F if m['v0']>6.6]
line('legs over head',250<=med([m['spun'] for m in fast])<=900 and share(fast,lambda m:m['over']>.1)>=.6 and share(al,lambda m:m['foot_up']>.35)>=.5,'spun %.0f over %.2f tall %.2f of %d'%(med([m['spun'] for m in fast]),share(fast,lambda m:m['over']>.1),share(al,lambda m:m['foot_up']>.35),len(al)))
pl=[(m['name'],round(m['spun'])) for m in F if m['v0']>6.6 and m['kind']!='wall' and m['spun']<=110]
line('no plank',not pl,str(pl))
T=[m for m in F if 'trunk' in m['first'] and m['first']['trunk'][0]>.25 and m['kind']!='wall']
lead=med([m.get('hand_lead',-1) for m in T])
line('hands first',.05<=lead<=.32 and share(T,lambda m:m.get('hand_lead',-1)>.02)>=.75 and share(T,lambda m:m.get('reach',-1)>.12)>=.75 and share(T,lambda m:m.get('give',-1)>20)>=.6,'lead %.3f, first %.2f, reach %.2f, give %.2f of %d'%(lead,share(T,lambda m:m.get('hand_lead',-1)>.02),share(T,lambda m:m.get('reach',-1)>.12),share(T,lambda m:m.get('give',-1)>20),len(T)))
hd=[(m['name'],round(m['head_v'],1)) for m in F if m['head_v']>=3]
line('head',share(F,lambda m:m['head_v']<3)>=.9 and max(m['head_v'] for m in F)<5.5,'<3: %.2f; %s'%(share(F,lambda m:m['head_v']<3),hd))
fg=[(m['name'],round(m['flag'],2),round(m.get('flag_air',-1),2),round(m['flag_lie'],2)) for m in F if m.get('flag_air',m['flag'])>.1 or m['flag_lie']>.17]
line('no flag',not fg,'(flag, not on himself, sliding) %s'%fg)
lo=[(m['name'],round(m['hand_high'],2),round(m['foot_high'],2)) for m in F if m['kind'] in('flat','flip','slow','ground','drop') and 'hand_high' in m and (m['hand_high']>=.3 or m['foot_high']>=.35)]
line('lies low',not lo,str(lo))
j=[(m['name'],round(m['knee'])) for m in F if m['knee']<-3]; s=[(m['name'],m['snap_who'],round(m['snap'])) for m in F if m['snap']>20]
t=[(m['name'],m['twitch_who'],round(m['twitch'],1)) for m in F if m['twitch']>1]
g=[(m['name'],round(m.get('apart',m['gap']),3)) for m in F if m.get('apart',m['gap'])>.02]
line('joints',not(j or s or t or g),'knee %s snap %s twitch %s apart %s (physical gap: med %.3f worst %.3f)'%(j,s,t,g,med([m['gap'] for m in F]),max(m['gap'] for m in F)))
sl=[(m['name'],round(m.get('split',-1)),round(m.get('split_rest',-1))) for m in F if m.get('split',-1)>60 or m.get('split_rest',-1)>50]
line('no splits',not sl,'%s (median %.0f)'%(sl,med([m.get('split',-1) for m in F])))
r=[m.get('rattle',-1) for m in F]
line('nothing rattles',max(r)<=.12 and med(r)<=.04,'median %.3f worst %s'%(med(r),sorted([(round(m.get('rattle',-1),3),m['name']) for m in F])[-5:]))
line('settles',share(F,lambda m:m['settle']<=.6)>=.9 and max(m['settle'] for m in F)<=1.0,'<=0.6: %.2f worst %s'%(share(F,lambda m:m['settle']<=.6),sorted([(round(m['settle'],2),m['name']) for m in F])[-6:]))
dp=[(m['name'],m['deep_who'],round(m['deep'],3)) for m in F if m['deep']>.02]; dr=[(m['name'],m['deep_rise_who'],round(m['deep_rise'],3)) for m in F if m['deep_rise']>.02]
line('in the ground',not(dp or dr),'%s rising %s'%(dp,dr))
sp=[(m['name'],round(m['start_p'],3)) for m in F if m.get('start_p',0)>.03]; sv=[(m['name'],round(m['start_vt'],1)) for m in F if m.get('start_vt',0)>1.3]; sx=[(m['name'],m['start_v_who'],round(m['start_v'],1)) for m in F if m.get('start_v',0)>4.5 and m['kind'] not in('hung','wall')]
line('start',not(sp or sv or sx),'%s %s %s'%(sp,sv,sx))
tr=[m['tried'] for m in F if m['try_time']>.28]
line('tries to save it',len(tr)>=20 and med(tr)>.35,'%.2f of %d'%(med(tr),len(tr)))
R=[m for m in F if m['rise_t']>=0]
lie=[(m['name'],round(m['lie'],2)) for m in R if not .3<=m['lie']<=1.6]; rq=[(m['name'],round(m['rise_quick'])) for m in R if m['rise_quick']>215]
si=[m for m in R if m.get('sit',-1)>0 and m.get('sit0',1)>.05]; sb=[(m['name'],round(m['sit'],2)) for m in si if m['sit']<.6]
soft=[m['lie'] for m in R if max(m['trunk_v'],.45*m['v0'])<2.6]; hard=[m['lie'] for m in R if max(m['trunk_v'],.45*m['v0'])>4]
up=sum(m.get('stand',-1)>0 for m in R)
line('gets up',len(R)>=60 and not lie and not rq and not sb and .7<=med([m['sit'] for m in si])<=1.15 and med(hard)>med(soft)+.2 and up>=.85*len(R),'%d rise; lie %s quick %s sit<.6 %s sit med %.2f soft %.2f hard %.2f up %d; not up %s'%(len(R),lie,rq,sb,med([m['sit'] for m in si]),med(soft),med(hard),up,[m['name'] for m in R if m.get('stand',-1)<=0]))
bk=[(m['name'],round(m['back'],2)) for m in F if 'back' in m and not m['blocked'] and m['back']>1.5]
line('back where he lies',not bk,'%s, med %.2f'%(bk,med([m['back'] for m in F if 'back' in m])))
pk=[m['name'] for m in F if m['parked']]; fb=[m for m in F if m['v0']>5.5 and m['kind'] in('flat','flip','hung')]
line('board',not pk and share(fb,lambda m:m['board_went']>1)>=.8,'parked %s, went %.2f'%(pk,share(fb,lambda m:m['board_went']>1)))
H=[m for m in F if 'hard' in m['first']]
ns=[m['name'] for m in H if 'slam_late' not in m]; ls=[(m['name'],round(m['slam_late'],3)) for m in H if 'slam_late' in m and abs(m['slam_late'])>1/60+.002]
line('slam on time',len(H)>=60 and not ns and not ls,'%d, none %s late %s'%(len(H),ns,ls))
B=[m for m in F if 'board_hard' in m['first'] and 'board_late' in m]; lb=[(m['name'],round(m['board_late'],3)) for m in B if abs(m['board_late'])>2/60+.002]
line('board heard',len(B)>=30 and not lb,'%d late %s'%(len(B),lb))
P=[(m['first']['hard'][1],m['slam_db']) for m in H if m['slam_t']>=0]; n=k=0
for i in range(len(P)):
    for q in range(i):
        if abs(P[i][0]-P[q][0])>.6:
            n+=1; k+=((P[i][0]>P[q][0])==(P[i][1]>P[q][1]) or P[i][1]==P[q][1])
line('louder when harder',k/max(1,n)>.85,'%d of %d'%(k,n))

# --- is it a person (t26_lab._alive)
if F and 'posed' in F[0]:
    def rows(k,f,fmt='%.2f'): return [(m['name'],float(fmt%m[k])) for m in F if k in m and f(m[k])]
    v=[m['posed'] for m in F]; print('     posed       median %.2f worst %.2f; over 0.33: %s'%(med(v),max(v),rows('posed',lambda x:x>.33)))
    v=[m['flip'] for m in F]; print('     trunk/pic   median %.1f worst %.1f; over 18: %s'%(med(v),max(v),[(m['name'],round(m['flip']),m.get('flip_who','')) for m in F if m['flip']>18]))
    print('     face slides %s'%rows('face',lambda x:x>.10)); print('     face lies   %s'%rows('face_rest',lambda x:x>.30))
    v=[m['dead'] for m in F]; print('     dead        median %.2f worst %.2f'%(med(v),max(v)))
    v=[m['behind'] for m in F]; print('     hands behind median %.2f; over .3: %s'%(med(v),rows('behind',lambda x:x>.3)))
    v=[m['faces'] for m in F if 'faces' in m]; print('     chest before/after %d: median %.0f over 45: %d; with room: %s'%(len(v),med(v),sum(x>45 for x in v),[(m['name'],round(m['faces'])) for m in F if m.get('faces',0)>45 and not m['blocked'] and not m.get('tight')]))
    v=[m['rolls'] for m in F if 'rolls' in m]; print('     rolls off chest by: median %.0f'%med(v))
    print('     flags:'); [print('       ',m['name'],m['flag_air'],m['flag_who']) for m in F if m.get('flag_air',0)>.1 and 'flag_who' in m]
    print('     board hangs %s edge %s'%(rows('board_hangs',lambda x:x>.2),[m['name'] for m in F if m.get('board_edge')]))
    import collections
    k=collections.defaultdict(list)
    for m in F: k[m['kind']].append(m['dist']/max(.3,m['v0']**2/(2*.55*9.81)))
    print('     distance by kind: '+', '.join('%s %.2f (%d)'%(a,med(b),len(b)) for a,b in sorted(k.items())))

# --- on foot (t26: test_who_is_slow_steps_off, test_he_gets_on_again_on_foot)
for m in W:
    o=m['off']; print('     off  %-22s v %.1f downs %s low %.2f up %.2f slip %.3f short %.3f still %.2f turn %.0f %s jump %.3f end %.2f start_p %.3f %s deep %.3f/%.3f hop %s'%(m['name'],m['v0'],o['downs'],o['low'],o['up'],o['slip'],o['short'],o['still'],o['turn'],o['turn_who'],o['jump'],o['end'],m.get('start_p',-1),m.get('start_who',''),m['deep'],m['deep_rise'],m.get('hops')))
HP=[m for m in F+W if m.get('hops')]
nr=[m for m in F+W if 'back' in m and (m.get('hops') or m['board_dist']<3)]
for m in HP:
    h=m['hop']; print('     hop  %-22s jump %.3f %s turn %.0f %s board %.3f %.0f deg down %.2f short %.3f rise deep %.3f %s'%(m['name'],h['p'],h['who'],h['turn'],h['turn_who'],h['board'],h['board_turn'],h['down'],h['short'],m['deep_rise'],m['deep_rise_who'])+' walk %.2f s, turn %.0f %s; quick %.0f'%(m.get('walk_t',-1),h.get('walk_turn',-1),h.get('walk_turn_who',''),m.get('rise_quick',-1)))
if F: print('     hops %d of %d with the board near, of %d'%(len(HP),len(nr),len(F+W)))
print('     seconds from the fall to rolling: median %.2f; on foot at the end %.2f'%(med([m['down_t'] for m in F+W]),med([m.get('walk_t',-1) for m in HP])))
print('     board went (fast): %s'%sorted((round(m['board_went'],1),m['name']) for m in fb)[:14])
