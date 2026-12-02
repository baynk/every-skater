import json,sys,re
from collections import Counter
C=Counter(); n=h=0
for p in sys.argv[1:]:
    d=json.load(open(p)); d=d if isinstance(d,list) else d.get('falls',d)
    for x in d:
        if x.get('began',x.get('fell')) and (x.get('rose',x.get('rise_t',-1)>=0)):
            n+=1
            if x.get('hop') is True or x.get('hops'): h+=1; continue
            w=x.get('why_not','?'); C[re.sub(r'\(.*','',w).strip()+(' '+re.sub(r"[^a-z: 0-9,]",'',w[w.find('('):]) if 'no way' in w else '')]+=1
print(n,'stand up, on foot to the board',h)
D=Counter()
for k,v in C.items(): D[k.split('  ')[0] if 'no way' not in k else 'no way']+=v
print(D.most_common()); print(C.most_common(14))
