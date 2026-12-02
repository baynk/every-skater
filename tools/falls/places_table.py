# before and after: python3 places_table.py BEFORE.json[,..] AFTER.json[,..]
import json,sys
def load(p):
    out=[]
    for f in p.split(','): out+=json.load(open(f))
    return [x for x in out if x['began']]
def tab(L,name):
    n=len(L); fr=sum(x['frames'] for x in L)
    print('%s: %d falls, %d pictures (%.1f s)'%(name,n,fr,fr/60))
    print('  deeper than 3 cm in %.2f %% of the pictures, than 8 cm in %.2f %%'%(100*sum(x['over3'] for x in L)/fr,100*sum(x['over8'] for x in L)/fr))
    print('  falls with more than 3 cm for over 0.1 s: %d (%.1f %%), 8 cm at any time: %d (%.1f %%)'%(sum(x['over3']>6 for x in L),100*sum(x['over3']>6 for x in L)/n,sum(x['over8']>0 for x in L),100*sum(x['over8']>0 for x in L)/n))
    print('  gone through something: %d falls; lies in something (3 cm): %d; hangs in the air at rest: %d; out of the place: %d; got up %d'%(sum(len(x['through'])>0 for x in L),sum(x['end_lie'][0]>.03 for x in L),sum(x['floats']>0 for x in L),sum(bool(x.get('out')) for x in L),sum(x['rose'] for x in L)))
    T=[x for x in L if 'turned' in x]
    if T:
        v=sorted(x['turned'] for x in T); bad=[x for x in T if x['turned']>45 and not x['tight']]
        print('  stood and rolled again: %d; chest turned by (median) %.0f degrees, over 45: %d, of them with room: %d %s; less than 3.5 m free before him: %d; where he stood (within 0.3 m): %d'%(len(T),v[len(v)//2],sum(x['turned']>45 for x in T),len(bad),[(x['id'],round(x['turned'])) for x in bad][:12],sum(x['free']<3.5 for x in T),sum(x['back']<=.3 for x in T)))
    S={}
    for x in L: S[x.get('stays','')]=S.get(x.get('stays',''),0)+1
    print('  steps off and does not fall: %d; goes to his board and on to it, no cut: %d'%(sum(bool(x.get('walked')) for x in L),sum(bool(x.get('hop')) for x in L)))
    print('  stays: %s; seconds (median of those that rose) %.2f'%(S,sorted(x['secs'] for x in L if x['rose'])[sum(x['rose'] for x in L)//2]))
    P={}
    for x in L:
        for k,w in x['worst'].items():
            kk=k.replace(' rising','')
            p=P.setdefault(kk,[0,0,0,''])
            if w[0]>p[0]: p[0]=w[0]; p[3]='%d %s (%s) at %s, %.2f s'%(x['id'],x['name'],x['way'],w[4],w[3])
            p[1]+=w[1]; p[2]+=w[2]
    for k in ['head','chest','hips','upper arm','forearm','hand','thigh','shin','foot','board']:
        if k in P: print('   %-10s deepest %5.1f cm, over 3 cm %5d, over 8 cm %5d pictures (samples); worst %s'%(k,P[k][0]*100,P[k][1],P[k][2],P[k][3]))
    print('  worst falls:')
    for x in sorted(L,key=lambda x:-(x['over8']*3+x['over3']+20*len(x['through'])))[:14]:
        w=max(x['worst'].items(),key=lambda kv:kv[1][0]) if x['worst'] else ('',[0,0,0,0,[]])
        print('    %3d %-26s %-9s %-8s v %4.1f %-24s >3: %3d >8: %3d of %3d through %d  %s %.1f cm at %s  before the fall %.1f cm %s'%(x['id'],x['name'],x['kind'],x['way'],x['v'],x['why'],x['over3'],x['over8'],x['frames'],len(x['through']),w[0],w[1][0]*100,w[1][4],100*x.get('before',[0,''])[0],x.get('before',[0,''])[1]))
A=load(sys.argv[1])
if len(sys.argv)<3:
    tab(A,'BEFORE')
else:
    B=load(sys.argv[2])
    st={x['id'] for x in B if x.get('staged')}
    ids={x['id'] for x in B}-st
    print('%d falls left out of both: the test itself put him where he fell at once (%s)'%(len(st),' '.join(map(str,sorted(st)))))
    A=[x for x in A if x['id'] in ids]; B=[x for x in B if x['id'] in ids]
    tab(A,'BEFORE'); print(); tab(B,'AFTER')
    R=[x for x in B if x.get('before',[0])[0]>.03]
    print('\n  already more than 3 cm in something on the last picture on the board (the rider, not the fall): %d'%len(R))
    for x in sorted(R,key=lambda x:-x['before'][0])[:25]:
        print('    %3d %-26s %-9s %-8s %s %.1f cm at %s'%(x['id'],x['name'],x['kind'],x['way'],x['before'][1],x['before'][0]*100,x['before'][2]))
    rid={x['id'] for x in R}
    print(); tab([x for x in B if x['id'] not in rid],'AFTER, without those')
