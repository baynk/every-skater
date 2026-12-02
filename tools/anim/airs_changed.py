#!/usr/bin/env python3
"""Which airs are another picture in two states (folders written by game/tests/tape_airs.gd), and which of the kinds named most.

    airs_changed.py OLD_DIR NEW_DIR [flat,round,fakie,spin,flip,bare]

An air's change is the greatest mean change of the distances of seventeen points from each other (tools/anim/airs_hang.py) in any of its pictures.
"""
import glob
import json
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import airs_hang as H
A,B=sys.argv[1:3]; only=sys.argv[3] if len(sys.argv)>3 else ''
L=[]
for f in sorted(glob.glob(A+'/*.json')):
    g=B+'/'+os.path.basename(f)
    if not os.path.exists(g): continue
    b={round(x['t0'],2):x for x in json.load(open(g))['airs']}
    for a in json.load(open(f))['airs']:
        x=b.get(round(a['t0'],2))
        if not x: continue
        t=max(abs(a['spin']),a['auto'])
        k='flat' if not a['va'] else (('spin' if t>250 else ('round' if t>100 else 'fakie')) if a['grab'] else ('flip' if a['flip'] else 'bare'))
        n0=a['n0']; n=int(a['T']*60)
        d=[float(np.abs(H.pose(a['frames'][i])-H.pose(x['frames'][i])).mean()) for i in range(max(n0-20,0),min(n0+n+15,len(a['frames']),len(x['frames'])),4)]
        L.append((max(d),np.mean(d),k,os.path.basename(f)[:-5],round(a['t0'],2),round(a['T'],2),a['grab'],a['flip'],int(t),round((max(n0-20,0)+4*int(np.argmax(d))-n0)/60,2)))
for k in ('flat','round','fakie','spin','flip','bare'):
    s=[l for l in L if l[2]==k]; print(k,len(s),'changed over 0.02:',sum(l[0]>0.02 for l in s),'mean of max %.3f'%np.mean([l[0] for l in s]))
for l in sorted([l for l in L if l[2] in only.split(',')],reverse=True)[:14]: print('%.3f %.3f'%l[:2],l[2:])
