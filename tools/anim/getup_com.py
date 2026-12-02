#!/usr/bin/env python3
"""Where the body is over the feet in the squats of CMU's get-ups (the test of getting up takes from it what is a squat and what is sitting): .venv/bin/python tools/anim/getup_com.py"""
import os,sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0,ROOT+'/tools/char'); sys.path.insert(0,ROOT+'/tools/anim')
from bvh import load, fk
import build_getups as bg
for clip in ['139_16','139_17','139_18','140_01','140_02','140_03','140_04','140_08','140_09']:
    p=os.path.join(bg.SRC,clip+'.bvh')
    if not os.path.exists(p): print(clip,'no file'); continue
    b=load(p); X,R=fk(b,1); N=b['names']; ix=N.index
    leg=np.linalg.norm(X[0,ix('LeftUpLeg')]-X[0,ix('LeftLeg')])+np.linalg.norm(X[0,ix('LeftLeg')]-X[0,ix('LeftFoot')])
    k=bg.LEG/leg; step=max(1,int(round(1/30/b['dt']))); P=X[1:][::step]*k
    g=lambda n:P[:,ix(n)]
    floor=np.percentile(np.minimum(g('LeftToeBase')[:,1],g('RightToeBase')[:,1]),5)-.03
    mid=.5*(g('LeftUpLeg')+g('RightUpLeg')); H=mid[:,1]-floor
    lr=g('LeftUpLeg')-g('RightUpLeg'); lr[:,1]=0; lr/=np.linalg.norm(lr,axis=1,keepdims=True); fw=np.cross(lr,[0,1,0])
    knee=np.abs(np.sum((g('LeftLeg')-g('RightLeg'))*lr,1))
    lowf=np.maximum(np.minimum(g('LeftFoot')[:,1]-.097,g('LeftToeBase')[:,1]-.052),np.minimum(g('RightFoot')[:,1]-.097,g('RightToeBase')[:,1]-.052))-floor
    hand=np.minimum(g('LeftHand')[:,1],g('RightHand')[:,1])-floor
    kn=np.minimum(g('LeftLeg')[:,1],g('RightLeg')[:,1])-floor
    ch=g('Spine1'); 
    try: ch=g('Neck')
    except Exception: pass
    c=ch*.55+mid*.45
    an=.5*(g('LeftFoot')+g('RightFoot'))
    d=np.sum((c-an)*fw,1)
    m=(lowf<.06)&(hand>.13)&(H>.22)&(H<.55)&(kn>.16)&(knee>.34)
    print(clip,'squat pictures',m.sum(),'body before the ankles: min %.2f med %.2f max %.2f'%((d[m].min(),np.median(d[m]),d[m].max()) if m.any() else (0,0,0)))
