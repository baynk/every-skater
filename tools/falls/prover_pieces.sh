#!/bin/zsh
# the falls of the prover on every square metre of the Gatehouse, its wall, the van, the Undercroft wall and the Upper Haul Gap.  prover_pieces.sh NAME
cd ${0:h}/../..
V=$1; rm -rf work/falls2/pr25; timeout 145 /Applications/Godot.app/Contents/MacOS/Godot --headless --path work/falls2/g/$V -s res://tests/prove/prove_falls.gd -- --out $PWD/work/falls2/pr25 --only "Gatehouse|Works Van|Undercroft wall|Upper Haul Gap" < /dev/null > work/falls2/z/po_$V.log 2>&1
python3 - <<'P'
import json,glob,collections
n=0;f=collections.Counter()
for p in glob.glob('work/falls2/pr25/falls_*.jsonl'):
    for l in open(p):
        r=json.loads(l); n+=r['falls']
        for k,v in r['faults'].items(): f[k]+=v['n']
print(n,'falls',dict(f))
P
