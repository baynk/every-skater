"""compare_landings.py OLD NEW   two outputs of tools/film/tape_landings.gd: the knees and hands before the wheels touch, medians of all flips, all grabs and all plain airs, and a line for each of the judged flips."""
import re, sys, statistics as st
R=''
def load(f):
    out=[]
    for l in open(R+f):
        m=re.match(r'LAND +([0-9.]+) T +([0-9.]+) (\S+) +(\S+)(.*)',l)
        if not m: continue
        k=[(int(a),float(b),float(c)) for a,b,c in re.findall(r'knees +(\d+) hands ([+-][0-9.]+) ([+-][0-9.]+)',m.group(5))]
        out.append((float(m.group(1)),float(m.group(2)),m.group(3),m.group(4),k))
    return out
a,b=load(sys.argv[1]),load(sys.argv[2])
print(len(a),len(b),'landings; same times:',sum(abs(x[0]-y[0])<0.011 for x,y in zip(a,b)))
def stat(rows,name):
    for i,t in enumerate((-0.4,-0.3,-0.2,-0.1,0.0)):
        kn=[r[4][i][0] for r in rows]; hi=[r[4][i][1] for r in rows]; lo=[r[4][i][2] for r in rows]
        d=[abs(r[4][i][1]-r[4][i][2]) for r in rows]
        print('%-10s %+.1f s: knees %3.0f   higher hand %+.2f lower %+.2f   apart %.2f (median of %d)'%(name,t,st.median(kn),st.median(hi),st.median(lo),st.median(d),len(rows)))
for nm,sel in (('flips',lambda r:r[2]!='-'),('vert/grab',lambda r:r[3]!='-'),('plain',lambda r:r[2]=='-' and r[3]=='-')):
    print('==',nm)
    stat([r for r in a if sel(r)],'old'); stat([r for r in b if sel(r)],'new')
print('== the judged three')
for x,y in zip(a,b):
    if x[0] in (92.31,95.22,97.82) or abs(x[0]-92.31)<.02 or abs(x[0]-95.22)<.02 or abs(x[0]-97.82)<.02:
        for nm,r in (('old',x),('new',y)):
            print(nm, '%.2f %s'%(r[0],r[2]), ' '.join('%d/%.2f/%.2f'%q for q in r[4]))
