import json,sys,statistics as s
for v in sys.argv[1:]:
    r=[]
    for p in range(7):
        try: r+=[m for m in json.load(open(f'work/falls2/lab/{v}p{p}_0.json')) if m.get('fell')]
        except Exception: pass
    f=[(m['rise_t']+m['stand']) if m.get('rise_t',-1)>=0 and m.get('stand',-1)>0 else m['down_t'] for m in r if (m.get('rise_t',-1)>=0 and m.get('stand',-1)>0) or m.get('down_t',-1)>0]
    d=[m['down_t'] for m in r if m.get('down_t',-1)>0]
    print(v,len(r),'falls; on his feet (stands, or is on his board): median %.2f mean %.2f most %.2f, over 3.5 s %d of %d; on his board: median %.2f mean %.2f most %.2f; hops %d'%(s.median(f),s.mean(f),max(f),sum(x>3.5 for x in f),len(f),s.median(d),s.mean(d),max(d),sum(bool(m['hops']) for m in r)))
