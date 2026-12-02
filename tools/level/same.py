"""Two exports of the level beside each other: same.py OLD_DIR NEW_DIR. Every old triangle must still be there (to a tenth of a millimetre); says what is gone and what is new, by object, and what differs in edges and meta."""
import json, sys, numpy as np
def rd(d):
    t=np.fromfile(d+"/col.bin","<f4").reshape(-1,3,3); c=json.load(open(d+"/col.json")); who=np.empty(len(t),object)
    for o in c["objects"]:
        for a,n in o["ranges"]: who[a:a+n]="%s/%s [%s] g%d"%(o["zone"],o["name"],o["surf"],o["group"])
    return t,who,c
A,wa,ca=rd(sys.argv[1]); B,wb,cb=rd(sys.argv[2])
def key(t,who,with_who=False):
    q=np.round(t.astype(float)*10000).astype(np.int64)
    out=[]
    for k in range(len(q)):
        p=[tuple(x) for x in q[k]]; i=p.index(min(p)); out.append(tuple(p[i:]+p[:i]))
    return out
ka,kb=key(A,wa),key(B,wb)
sb={}
for k,w in zip(kb,wb): sb.setdefault(k,[]).append(w)
sa={}
for k,w in zip(ka,wa): sa.setdefault(k,[]).append(w)
from collections import Counter
gone=Counter(w for k,w in zip(ka,wa) if k not in sb); new=Counter(w for k,w in zip(kb,wb) if k not in sa)
print("old",len(A),"new",len(B)); print("gone:",dict(gone)); print("new:",dict(new))
moved=Counter((sa[k][0],w) for k,w in zip(kb,wb) if k in sa and sa[k][0]!=w)
print("other owner:",{str(k):v for k,v in moved.items()})
ea,eb=open(sys.argv[1]+"/edges.json").read(),open(sys.argv[2]+"/edges.json").read()
print("edges", "same" if ea==eb else "DIFFER", len(json.loads(ea)),len(json.loads(eb)))
ma,mb=json.load(open(sys.argv[1]+"/meta.json")),json.load(open(sys.argv[2]+"/meta.json"))
for k in sorted(set(ma)|set(mb)):
    if ma.get(k)!=mb.get(k): print("meta",k,"differs", len(ma[k]),len(mb[k]))
