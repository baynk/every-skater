"""Faults of game/tests/motion_audit.gd --fuzz 9 --seed S [--level] --json F, of several states of the game beside one another: as incidents (faults of one play no more than
12 pictures apart), by what came before them, and by kind and moment.
  python3 tools/measure/fuzz_beside.py DIR M,P,T 1,2,3,1000      (DIR/fz_M1.json and so on; what they are called is up to you)
The classes say what the hands had done just before. They say nothing about the cause (a push always begins in the picture a revert ends, and it was not the push)."""
import json,sys,collections,os,re
def load(p):
    d=json.load(open(p)); out=[]
    for m in d['plays']:
        ev=[]
        for e in m.get('events',[]):
            a=re.match(r'(.*)@([\d.]+)$',str(e))
            if a: ev.append((float(a.group(2)),a.group(1)))
        fs=sorted(m['faults'],key=lambda f:f[1]); inc=[]
        for f in fs:
            if inc and f[1]-inc[-1][-1][1]<=12: inc[-1].append(f)
            else: inc.append([f])
        out.append((m['name'],ev,fs,inc))
    return out


def cls(I,ev):
    t0=I[0][1]/60.0
    b=[(t,e) for t,e in ev if t0-1.3<=t<=t0+0.03]
    last={e:t for t,e in b}
    def ago(e): return t0-last[e] if e in last else 9
    if 'wall' in last and ago('wall')<0.9 or I[0][4].startswith('WALL'): return 'a wallride, or a hop off a wall'
    if min(ago('drop_in'),9)<0.8: return 'a drop-in'
    if min(ago('knock'),ago('bail'),ago('brush'),ago('bump'))<0.35 : return 'a knock, a brush or a bump'
    if ago('revert_end')<0.6: return 'the quarter of a second after a revert'
    if I[0][4].startswith('RIDE after stumble') or ago('stumble')<0.4: return 'a stumble'
    if 'flip' in last and 'pop' in last and -0.001<=last['flip']-last['pop']<0.03 and t0-last['pop']<0.5:
        return 'a flick that pops by itself%s'%(', out of a push' if 'push' in last and last['pop']-last['push']<1.25 else '')
    if 'flip' in last and 'pop' in last and t0-last['pop']<0.8: return 'a flick just after a pop'
    if 'grab' in last and ago('grab')<0.5: return 'a grab just after a pop'
    if I[0][4].startswith('AIR'): return 'an air with nothing in it yet'
    if I[0][4].startswith('RIDE after pop_start') or I[0][4].startswith('RIDE after load'): return 'a crouch, or the pop as it begins'
    if I[0][4].startswith('RIDE after land') or ago('land')<0.3: return 'a landing'
    return 'rolling and pushing'
def table(names,sets):
    R={}
    for n in names:
        c=collections.Counter(); f=collections.Counter(); pl=0; none=0; tot=0
        for s in sets:
            for name,ev,fs,inc in load(os.path.join(sys.argv[1],'fz_%s%s.json'%(n,s))):
                pl+=1; none+=not fs; tot+=len(fs)
                for I in inc:
                    k=cls(I,ev); c[k]+=1; f[k]+=len(I)
        R[n]=(c,f,pl,none,tot)
    print('%-44s'%'incidents (faults)'+'  '.join('%-12s'%n for n in names))
    for k in sorted(set().union(*[R[n][0] for n in names]),key=lambda k:-max(R[n][1][k] for n in names)):
        print('%-44s'%k+'  '.join('%-12s'%('%d (%d)'%(R[n][0][k],R[n][1][k])) for n in names))
    print('%-44s'%'all'+'  '.join('%-12s'%('%d (%d)'%(sum(R[n][0].values()),R[n][4])) for n in names))
    print('%-44s'%'plays, of them with no fault'+'  '.join('%-12s'%('%d, %d'%(R[n][2],R[n][3])) for n in names))


def kinds(names,sets):
    T={n:[f for s in sets for x in load(os.path.join(sys.argv[1],'fz_%s%s.json'%(n,s))) for f in x[2]] for n in names}
    for what,key in (('by the moment (state, last event before)',lambda f:f[4]),('by the kind',lambda f:f[0])):
        print('\n'+what); C={n:collections.Counter(map(key,T[n])) for n in names}
        for k in sorted(set().union(*C.values()),key=lambda k:-max(C[n][k] for n in names)): print('  %-30s'%k+'  '.join('%-6d'%C[n][k] for n in names))


if __name__=='__main__':
    n,s=sys.argv[2].split(','),sys.argv[3].split(',')
    table(n,s); kinds(n,s)
