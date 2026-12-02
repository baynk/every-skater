#!/usr/bin/env python3
"""Bodies for the airs that come round (bk a regular's backside, fr frontside) and for fakie (fk), found by what they are to look like in the world.

    STEM=DUMP_STEM .venv/bin/python -I tools/anim/big_air_fit.py grab.side[.phase] ...      phase: in, peak, out; DUMP_STEM_bk.json ...: dumps of game/tests/air_dump.gd by side
    (N=3000 evaluations, about 12 s a body; FIT=OUT.json keeps the lines, JPG=OUT.jpg draws them)

Goals are directions in the world at that moment of the air (x along the coping, y up, z out of the wall into the bowl; the nose is at +x at the top of a backside air, at -x of a frontside one):
trunk, chest, deck, nose, the two thighs, the knees' angles; limits: ankles, hips, twist, the arm's reach, chest and ribs off the thighs. What came out was taken over into big_air_keys.py, some of it
changed by hand after the films. Later goals for the same body replace earlier ones; they are left in as the list of what was wished, in order."""
import sys, json, math, os, importlib.util, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import big_air_play as bp
m = bp.m; qr = m.qr
STEM = os.environ.get("STEM", "airs")
TIME = {'in': .42, 'peak': .90, 'out': 1.42}
K = m.K
GOAL = {}
KIN = {'indy': (66, 58), 'method': (60, 66), 'stale': (62, 60), 'melon': (60, 64), 'tail': (70, 52)}
KOUT = {'indy': (72, 64), 'method': (60, 66), 'stale': (74, 66), 'melon': (62, 68), 'tail': (78, 56)}
for g_ in ('indy', 'method', 'stale', 'melon', 'tail'):
    for sd in ('bk', 'fr'):
        sx = 1 if sd == 'bk' else -1
        GOAL[(g_, sd, 'in')] = dict(k0=dict(K[g_][0]), trunk=((0, .80, .60) if g_ != 'method' else (0, .93, .36)), knees=KIN[g_], high=.30, prior=.45, bprior=.3, bend=42)
        GOAL[(g_, sd, 'out')] = dict(k0=dict(K[g_][2]), trunk=(0.0, .80, .60), knees=KOUT[g_], high=.34, prior=.35, bprior=.8, bend=40)
P = lambda g, sd, **kw: GOAL.__setitem__((g, sd, 'peak'), dict(k0=dict(K[g][1]), **kw))
P('indy', 'bk', trunk=(-.05, .80, .60), chest=(.25, -.45, .85), knees=(98, 64), nose=(.92, -.28, .22), deck=(.15, .78, .60), high=.34, over=.10)
P('method', 'bk', trunk=(.20, .97, -.08), chest=(-.1, .12, .98), knees=(64, 58), thighf=(.28, -.82, .5), thighb=(-.22, -.9, .36), nose=(.93, .28, -.05), deck=(-.05, .08, .99), high=.10, bend=62)
P('stale', 'bk', trunk=(.06, .94, .34), chest=(-.40, -.15, .9), knees=(100, 64), nose=(.88, -.05, .45), deck=(-.05, .82, .57), high=.30)
P('melon', 'bk', trunk=(.12, .86, .50), chest=(.1, -.30, .95), knees=(94, 62), nose=(.90, .20, .36), deck=(-.1, .62, .78), high=.28)
P('tail', 'bk', trunk=(-.12, .88, .46), chest=(.15, -.30, .94), knees=(106, 58), nose=(.84, -.50, .20), deck=(.45, .74, .50), high=.30)
P('indy', 'fr', trunk=(.0, .90, .43), chest=(-.35, -.2, -.9), knees=(92, 62), nose=(-.90, .22, -.36), deck=(-.15, .62, .77), high=.30)
P('method', 'fr', trunk=(-.12, .97, .2), chest=(-.35, .05, -.93), knees=(62, 60), thighf=(-.3, -.85, -.4), thighb=(.2, -.9, -.35), nose=(-.92, .25, .25), deck=(-.2, .35, -.9), high=.10, bend=62)
P('stale', 'fr', trunk=(-.05, .93, .36), chest=(.25, -.15, -.95), knees=(98, 62), nose=(-.92, .05, -.38), deck=(.0, .78, .62), high=.30)
P('melon', 'fr', trunk=(-.10, .92, .38), chest=(-.40, -.15, -.9), knees=(90, 60), nose=(-.90, .18, -.4), deck=(-.1, .80, .6), high=.28)
P('tail', 'fr', trunk=(.10, .90, .42), chest=(-.25, -.25, -.93), knees=(106, 58), nose=(-.88, -.16, -.44), deck=(-.25, .80, .55), high=.30)
P('method', 'fr', trunk=(-.22, .96, .12), chest=(-.40, .05, -.91), knees=(62, 60), thighf=(-.3, -.75, -.6), thighb=(.22, -.8, -.55), nose=(-.94, .15, .3), deck=(-.12, .90, -.42), high=.16, bend=58)
P('stale', 'bk', trunk=(-.04, .90, .42), chest=(-.35, -.2, .9), knees=(94, 62), nose=(.90, -.36, .16), deck=(.12, .62, .77), high=.30)
P('melon', 'fr', trunk=(-.14, .93, .34), chest=(-.40, -.1, -.9), knees=(92, 62), nose=(-.93, .10, -.36), deck=(-.05, .92, .38), high=.28)
for g_, kin, kout in (('mute', (60, 62), (62, 66)), ('nose', (58, 78), (60, 78)), ('crail', (58, 78), (60, 76)), ('lien', (58, 74), (60, 72))):
    for sd in ('bk', 'fr'):
        GOAL[(g_, sd, 'in')] = dict(k0=dict(K[g_][0]), trunk=(0, .80, .60), knees=kin, high=.30, prior=.45, bprior=.3, bend=42)
        GOAL[(g_, sd, 'out')] = dict(k0=dict(K[g_][2]), trunk=(0.0, .80, .60), knees=kout, high=.34, prior=.35, bprior=.8, bend=40)
P('mute', 'bk', trunk=(.08, .88, .45), chest=(-.35, -.25, .9), knees=(88, 62), nose=(.86, .10, .5), deck=(-.1, .82, .55), high=.30)
P('mute', 'fr', trunk=(-.05, .92, .40), chest=(.15, -.2, -.95), knees=(88, 60), nose=(-.88, .28, -.4), deck=(-.1, .62, .77), high=.30)
P('nose', 'bk', trunk=(.18, .88, .42), chest=(.35, -.25, .9), knees=(58, 108), nose=(.82, .55, .1), deck=(-.48, .72, .5), high=.30)
P('nose', 'fr', trunk=(-.2, .90, .38), chest=(-.5, -.2, -.85), knees=(58, 108), nose=(-.82, .5, -.25), deck=(.45, .75, .5), high=.30)
P('crail', 'bk', trunk=(.10, .88, .46), chest=(.6, -.25, .75), knees=(60, 104), nose=(.85, .50, .15), deck=(-.42, .72, .55), high=.30, twist=58)
P('crail', 'fr', trunk=(-.12, .90, .42), chest=(-.75, -.15, -.65), knees=(60, 104), nose=(-.85, .42, -.3), deck=(.38, .75, .55), high=.30, twist=58)
P('lien', 'bk', trunk=(.22, .88, .42), chest=(.15, -.2, .95), knees=(58, 98), nose=(.86, .42, .28), deck=(-.35, .60, .72), high=.30)
P('lien', 'fr', trunk=(-.22, .90, .38), chest=(-.5, -.1, -.85), knees=(58, 98), nose=(-.88, .38, -.28), deck=(.3, .84, .45), high=.30)
# second round: by the look of the films of the old bodies in turning airs
P('indy', 'bk', trunk=(.40, .78, .48), chest=(.78, -.50, -.05), knees=(98, 60), thighf=(.86, -.18, .45), thighb=(.50, -.70, .50), nose=(.90, .02, -.42), deck=(.10, .97, .22), high=.34, over=.10)
P('method', 'bk', trunk=(.20, .96, -.20), chest=(.05, .18, .97), knees=(54, 52), thighf=(.25, -.96, .12), thighb=(-.12, -.99, .06), nose=(.84, .40, -.36), deck=(.15, -.28, .95), high=.10, bend=68, feet=-.10)
P('stale', 'bk', trunk=(-.10, .95, .28), chest=(-.48, .02, .88), knees=(94, 64), thighf=(-.05, -.50, .86), thighb=(-.78, -.50, .35), nose=(.86, -.18, .48), deck=(-.30, .55, .78), high=.26)
P('melon', 'bk', trunk=(.20, .92, .34), chest=(.72, -.20, .66), knees=(100, 62), thighf=(.95, -.22, .18), thighb=(.70, -.68, .2), nose=(.86, .18, -.48), deck=(.40, .52, .75), high=.26, feet=-.10)
P('tail', 'bk', trunk=(-.10, .82, .56), chest=(.38, -.52, .76), knees=(110, 54), nose=(.84, -.46, -.26), deck=(.48, .75, .45), high=.30)
P('indy', 'fr', trunk=(-.15, .88, .44), chest=(-.45, -.15, -.88), knees=(96, 60), thighf=(-.55, .35, -.76), thighb=(.15, .45, -.88), nose=(-.92, .18, -.36), deck=(-.18, .62, .77), high=.30)
P('method', 'fr', trunk=(-.25, .92, .28), chest=(-.82, .08, -.56), knees=(60, 74), thighf=(-.70, -.05, -.70), nose=(-.72, -.02, -.70), deck=(.08, .86, .50), high=.22, bend=58)
P('melon', 'fr', trunk=(-.14, .92, .36), chest=(-.60, -.12, -.78), knees=(96, 60), nose=(-.86, .32, -.40), deck=(.10, .84, .52), high=.26)
P('stale', 'fr', trunk=(.05, .90, .44), chest=(.30, .0, -.95), knees=(98, 62), nose=(-.92, .12, -.38), deck=(.0, .78, .62), high=.28)
# third round: the indy and the stale of the straight airs are good pictures in the turning ones: only within reach; the heel edge of a frontside air is low: he sits deep over it
P('indy', 'bk', trunk=(.55, .70, .46), knees=(92, 56), high=.30, prior=1.5, bprior=.6)
P('stale', 'bk', trunk=(-.15, .97, .15), chest=(-.6, .1, .8), thighf=(-.22, -.62, .75), knees=(84, 80), high=.24, prior=.9, bprior=.3, kw=9)
P('method', 'fr', trunk=(-.28, .93, .22), chest=(-.82, .05, -.56), knees=(58, 66), thighf=(-.66, .10, -.74), nose=(-.80, .10, -.58), deck=(.02, .80, .60), high=.16, bend=62, over=.0)
P('melon', 'fr', trunk=(-.16, .94, .30), chest=(-.60, -.05, -.80), knees=(82, 54), nose=(-.88, .26, -.40), deck=(.05, .78, .62), high=.18, over=.0)
for g_ in ('melon', 'method'):
    for sd in ('bk', 'fr'):
        GOAL[(g_, sd, 'out')] = dict(k0=dict(K[g_][2]), trunk=(0, .90, .44), knees=(62, 56) if g_ == 'method' else (68, 58), high=.20, prior=.25, bprior=1.2, bend=44)
    GOAL[(g_, 'fr', 'in')] = dict(k0=dict(K[g_][0]), trunk=(0, .88, .47), knees=(60, 58), high=.22, prior=.35, bprior=.5, bend=44)
P('indy', 'fk', knees=(96, 60), high=.36, over=.12, prior=1.2, bprior=.6, feet=-.14)
P('melon', 'fk', knees=(100, 62), high=.24, over=.20, prior=1.2, bprior=.6, feet=-.10)
P('indy', 'bk', trunk=(.62, .62, .48), chest=(.66, -.52, -.50), knees=(98, 64), high=.36, over=.10, prior=3.5, bprior=1.0, kw=5)
P('melon', 'fr', trunk=(-.16, .95, .26), chest=(-.62, .05, -.78), knees=(78, 56), nose=(-.88, .26, -.40), deck=(.05, .74, .66), high=.16, over=.0)
GOAL[('melon', 'fr', 'out')] = dict(k0=dict(K['melon'][2]), trunk=(0, .95, .30), knees=(60, 54), high=.16, prior=.15, bprior=.6, bend=48)
GOAL[('method', 'fr', 'out')] = dict(k0=dict(K['method'][2]), trunk=(0, .95, .30), knees=(58, 54), high=.16, prior=.15, bprior=.6, bend=48)
P('stale', 'bk', trunk=(-.15, .97, .15), chest=(-.6, .1, .8), thighf=(-.22, -.62, .75), knees=(64, 92), high=.24, prior=.9, bprior=.3, kw=5)
P('indy', 'fr', trunk=(-.15, .88, .44), chest=(-.45, -.15, -.88), knees=(98, 60), thighf=(-.55, .35, -.76), thighb=(.15, .45, -.88), nose=(-.90, .34, -.28), deck=(-.34, .48, .81), high=.30)
# fourth round: frontside tweaked further off the line, the legs of the method together, the tail lower on its front leg
P('method', 'fr', trunk=(-.28, .93, .22), chest=(-.75, .05, -.66), knees=(60, 62), thighf=(-.62, .05, -.78), thighb=(-.20, .0, -.98), nose=(-.80, .16, -.58), deck=(.06, .70, .71), high=.16, bend=62, over=.0, spread=.40)
P('melon', 'fr', trunk=(-.14, .96, .22), chest=(-.50, .02, -.86), knees=(84, 58), nose=(-.86, .36, -.36), deck=(.18, .60, .78), high=.18, over=.0, kw=4, spread=.45)
P('stale', 'fr', trunk=(.05, .90, .44), chest=(.30, .0, -.95), knees=(98, 62), nose=(-.84, .38, -.38), deck=(.24, .62, .75), high=.26)
P('tail', 'fr', trunk=(.10, .90, .42), chest=(-.25, -.25, -.93), knees=(106, 58), nose=(-.80, -.24, -.55), deck=(-.32, .80, .50), high=.28)
P('tail', 'bk', trunk=(-.10, .82, .56), chest=(.38, -.52, .76), knees=(96, 52), nose=(.80, -.46, -.38), deck=(.50, .72, .48), high=.28)
P('indy', 'bk', trunk=(.52, .68, .52), knees=(92, 52), thighf=(.82, -.30, .48), nose=(.90, -.12, -.40), deck=(.16, .96, .2), high=.30, prior=.5, kw=5, spread=.62, bend=60)
P('indy', 'fk', knees=(94, 54), high=.32, over=.14, prior=1.0, bprior=.8, kw=5)
# third pass (the third three judges, Nov 28): six tops again, and the ways out: half open, the trunk up, the chest ahead of the board
def k0_(g, sd, i, **kw): d = dict(K['%s %s' % (g, sd)][i]); d.update(kw); return d
def P3(g, sd, k0=None, **kw): GOAL[(g, sd, 'peak')] = dict(k0=k0 or k0_(g, sd, 1), **kw)
P3('indy', 'bk', trunk=(-.02, .86, .50), chest=(-.20, -.32, .92), knees=(98, 62), thighf=(.62, -.30, .72), thighb=(-.25, -.55, .80), nose=(.72, .12, -.68), deck=(.20, .93, .32), high=.34, over=.08, prior=.25, spread=.5, clear=(.06, .05))
P3('tail', 'bk', trunk=(-.12, .88, .46), chest=(-.22, -.22, .94), knees=(84, 52), thighf=(.40, .05, .90), thighb=(-.05, .25, .95), nose=(.93, .22, -.28), deck=(-.15, .90, .40), high=.28, prior=.25, clear=(.06, .05))
P3('stale', 'bk', trunk=(-.10, .97, .05), chest=(-.50, .06, .86), knees=(92, 62), thighf=(.30, -.05, .95), thighb=(-.45, -.10, .88), nose=(.92, .10, .36), deck=(-.15, .90, .42), high=.22, prior=.2, clear=(.06, .05), spread=.6)
P3('method', 'fr', k0=k0_('method', 'fr', 1, hips=(0.0, .55, .02), hr=(90, -20, 0), cr=(80, -20, -20), board=(0, 10, -118), boff=(-.41, .66, 0)), trunk=(-.22, .97, -.05), chest=(-.62, .18, -.76), knees=(56, 54), thighf=(-.25, -.92, -.30), thighb=(.12, -.96, -.25), nose=(-.90, .34, .25), deck=(-.15, .25, -.95), high=.10, bend=66, feet=-.12, prior=.08)
P3('melon', 'fr', k0=k0_('melon', 'fr', 1, hips=(0.0, .58, .06), hr=(90, -8, 0), cr=(80, -8, -28), board=(0, 14, -84), boff=(-.28, .46, -.04)), trunk=(-.18, .97, .05), chest=(-.62, .06, -.78), knees=(84, 58), thighf=(-.55, -.55, -.62), thighb=(.05, -.80, -.60), nose=(-.90, .30, -.15), deck=(-.05, .88, -.45), high=.14, bend=58, prior=.08)
for g_, kn in (('indy', (72, 62)), ('method', (62, 60)), ('stale', (72, 64)), ('melon', (68, 60)), ('tail', (78, 56)), ('mute', (64, 64)), ('nose', (60, 78)), ('crail', (60, 76)), ('lien', (60, 72))):
    for sd, ch in (('bk', (-.80, -.22, .55)), ('fr', (-.92, .05, -.38))):
        GOAL[(g_, sd, 'out')] = dict(k0=k0_(g_, sd, 2), t=1.28, trunk=(0, .90, .43), chest=ch, knees=kn, high=.24, prior=.15, bprior=.6, bend=42, clear=(.06, .05))
P3('indy', 'bk', trunk=(-.02, .88, .47), chest=(.45, -.30, .84), knees=(100, 62), nose=(.72, .10, -.68), deck=(.20, .93, .32), high=.36, over=.06, prior=.12, spread=.5, clear=(.06, .05))
P3('stale', 'bk', trunk=(-.10, .985, -.04), chest=(-.35, .04, .93), knees=(94, 62), thighf=(.25, .0, .97), thighb=(-.40, -.05, .92), nose=(.93, .06, .34), deck=(-.12, .94, .34), high=.22, prior=.1, clear=(.06, .05), spread=.6)
P3('melon', 'fr', k0=k0_('melon', 'fr', 1, hips=(0.0, .58, .06), hr=(90, -8, 0), cr=(80, -8, -28), board=(0, 14, -84), boff=(-.28, .46, -.04)), trunk=(-.18, .97, .05), chest=(-.62, .06, -.78), knees=(84, 58), thighf=(-.55, -.55, -.62), thighb=(.05, -.80, -.60), nose=(-.90, .30, -.15), deck=(-.05, .88, -.45), high=.14, bend=58, prior=.05)
P3('method', 'fr', k0=k0_('method', 'fr', 1, hips=(0.0, .55, .02), hr=(90, -20, 0), cr=(80, -20, -20), board=(0, 10, -118), boff=(-.41, .66, 0)), trunk=(-.22, .97, -.05), chest=(-.50, .18, -.85), knees=(58, 56), thighf=(-.25, -.92, -.30), thighb=(.12, -.96, -.25), nose=(-.92, .30, .22), deck=(-.12, .30, -.95), high=.10, bend=66, feet=-.14, prior=.04, spread=.45)
GOAL[('melon', 'bk', 'out')] = dict(k0=k0_('method', 'bk', 2), t=1.24, trunk=(0, .95, .31), chest=(-.62, -.10, .78), knees=(66, 54), deck=(-.05, .42, .90), high=.16, prior=.06, bend=44, clear=(.06, .05))
GOAL[('melon', 'fr', 'out')] = dict(k0=k0_('melon', 'fr', 2), t=1.24, trunk=(0, .95, .31), chest=(-.85, .05, -.5), knees=(62, 54), high=.14, prior=.06, bend=40, clear=(.06, .05))
GOAL[('indy', 'bk', 'out')] = dict(k0=k0_('indy', 'bk', 2), t=1.28, trunk=(0, .90, .43), chest=(-.60, -.30, .74), knees=(76, 62), high=.28, prior=.06, bend=44, clear=(.07, .06), over=.10)
# third pass, 2: stale and tail to fakie with the trunk up; the frontside indy and stale grow further; the mute board off the wall
P3('stale', 'fk', k0=dict(K['stale'][1]), trunk=(-.06, .91, .41), knees=(64, 92), high=.26, prior=.25, clear=(.06, .05), kw=8)
P3('tail', 'fk', k0=dict(K['tail'][1]), trunk=(-.10, .86, .50), knees=(100, 54), high=.30, prior=.3, clear=(.06, .05), kw=8)
P3('indy', 'fr', trunk=(-.12, .94, .32), chest=(-.45, -.05, -.89), knees=(112, 56), nose=(-.86, .46, -.22), deck=(-.36, .52, .77), high=.28, prior=.3, clear=(.06, .05))
P3('stale', 'fr', trunk=(.06, .93, .36), chest=(.35, .02, -.94), knees=(120, 52), nose=(-.80, .46, -.38), deck=(.30, .60, .74), high=.26, prior=.3, clear=(.06, .05))
P3('mute', 'bk', trunk=(.05, .92, .38), chest=(-.35, -.2, .91), knees=(88, 62), nose=(.88, .34, .32), deck=(-.25, .92, .30), high=.28, prior=.3, clear=(.06, .05))
P3('stale', 'bk', trunk=(-.14, .97, .18), chest=(-.42, .02, .91), knees=(112, 60), thighf=(.55, -.10, .83), thighb=(-.40, -.02, .92), nose=(.90, .34, .28), deck=(-.36, .86, .36), high=.22, prior=.12, clear=(.06, .05), spread=.6, kw=5)
P3('tail', 'fr', trunk=(.10, .92, .38), chest=(-.30, -.10, -.95), knees=(128, 54), nose=(-.88, .06, -.46), deck=(-.12, .90, .42), high=.28, prior=.3, clear=(.06, .05))
P3('melon', 'fr', trunk=(-.18, .97, .05), chest=(-.62, .06, -.78), knees=(92, 60), thighf=(-.62, -.45, -.62), thighb=(.05, -.80, -.60), nose=(-.90, .30, -.15), deck=(-.05, .88, -.45), high=.14, bend=58, prior=.2, kw=4)
P3('lien', 'bk', trunk=(.46, .82, .34), chest=(.30, -.35, .88), knees=(66, 80), nose=(.88, .36, .30), deck=(-.30, .55, .78), high=.28, prior=.15, clear=(.06, .05))
P3('lien', 'fr', trunk=(-.46, .83, .32), chest=(-.50, -.25, -.83), knees=(66, 80), nose=(-.88, .36, -.30), deck=(.30, .78, .55), high=.28, prior=.15, clear=(.06, .05))
GOAL[('stale', 'fk', 'out')] = dict(k0=dict(K['stale'][2]), t=1.28, trunk=(0, .90, .43), knees=(72, 64), high=.24, prior=.2, bprior=.6, bend=44, clear=(.06, .05))
GOAL[('stale', 'fk', 'in')] = dict(k0=dict(K['stale'][0]), t=.45, trunk=(0, .84, .54), knees=(58, 62), high=.24, prior=.2, bprior=.6, bend=44, clear=(.06, .05))
GOAL[('tail', 'fk', 'out')] = dict(k0=dict(K['tail'][2]), t=1.28, trunk=(0, .88, .47), knees=(78, 56), high=.26, prior=.2, bprior=.6, bend=44, clear=(.06, .05))
# fourth round of the third pass: it is said where the knees are (no pole under .55), from the bodies there are
P3('indy', 'bk', trunk=(-.02, .88, .47), chest=(.45, -.30, .84), knees=(98, 62), nose=(.72, .10, -.68), deck=(.20, .93, .32), high=.34, over=.06, prior=.35, spread=.5, clear=(.06, .05))
P3('stale', 'bk', trunk=(-.14, .97, .18), chest=(-.42, .02, .91), knees=(104, 60), thighf=(.55, -.10, .83), thighb=(-.40, -.02, .92), nose=(.90, .34, .28), deck=(-.36, .86, .36), high=.22, prior=.25, clear=(.06, .05), spread=.6, kw=7)
P3('method', 'fr', trunk=(-.22, .97, -.05), chest=(-.50, .18, -.85), knees=(58, 54), thighf=(-.25, -.92, -.30), thighb=(.12, -.96, -.25), nose=(-.92, .30, .22), deck=(-.12, .30, -.95), high=.10, bend=66, feet=-.14, prior=.12, spread=.45)
P3('melon', 'fr', trunk=(-.18, .97, .05), chest=(-.62, .06, -.78), knees=(90, 60), thighf=(-.62, -.45, -.62), thighb=(.05, -.80, -.60), nose=(-.90, .30, -.15), deck=(-.05, .88, -.45), high=.14, bend=58, prior=.25, kw=6)
# the frontside melon once more: he sits up over the board with the knees up, instead of bending over it
P3('melon', 'fr', k0=k0_('stale', 'fr', 1, arm=(0.55, 0.8, -0.2, 0.25, 0.95, 0.2), kn=(2, 10), hips=(-.10, .50, .10), board=(-6, 8, -20), boff=(0, .24, -.06)), trunk=(-.12, .985, .10), chest=(-.60, .04, -.80), knees=(76, 60), thighf=(-.50, .05, -.86), thighb=(.15, .10, -.98), nose=(-.90, .30, -.32), deck=(-.12, .86, .50), high=.24, bend=58, prior=.06, clear=(.06, .05))
GOAL[('indy', 'bk', 'in')] = dict(k0=k0_('indy', 'bk', 0), t=.36, trunk=(0, .84, .54), knees=(60, 58), high=.26, prior=.12, bprior=.5, bend=44, clear=(.06, .05))
GOAL[('mute', 'bk', 'in')] = dict(k0=k0_('mute', 'bk', 0), t=.42, trunk=(0, .84, .54), knees=(60, 62), high=.26, prior=.2, bprior=.5, bend=44, clear=(.06, .05))
# fifth round: with limits also where the bounce has him and half way in and out (shins crossed, shin on the deck: touch audit of the fourth)
P3('indy', 'bk', trunk=(-.02, .88, .47), chest=(.45, -.30, .84), knees=(98, 62), nose=(.72, .10, -.68), deck=(.20, .93, .32), high=.34, over=.06, prior=.35, spread=.5, clear=(.06, .05))
P3('stale', 'bk', trunk=(-.14, .97, .18), chest=(-.42, .02, .91), knees=(102, 60), thighf=(.55, -.10, .83), thighb=(-.40, -.02, .92), nose=(.90, .34, .28), deck=(-.36, .86, .36), high=.22, prior=.25, clear=(.06, .05), spread=.6, kw=7)
P3('tail', 'bk', trunk=(-.12, .90, .42), chest=(-.22, -.18, .94), knees=(92, 52), thighf=(.40, .02, .90), thighb=(-.05, .20, .95), nose=(.93, .22, -.28), deck=(-.15, .90, .40), high=.28, prior=.25, clear=(.06, .05), kw=8)
P3('indy', 'fr', k0=k0_('indy', 'fr', 1, hips=(-0.36, 0.68, -0.08), hr=(59, -9, 1), cr=(28, 27, 41), board=(-14, -14, 36), boff=(0.26, 0.31, 0.02)), trunk=(-.14, .95, .24), chest=(-.40, .0, -.92), knees=(118, 58), thighf=(-.60, .25, -.76), nose=(-.88, .40, -.24), deck=(-.30, .56, .77), high=.30, prior=.25, clear=(.06, .05), kw=7)
GOAL[('indy', 'fr', 'in')] = dict(k0=k0_('indy', 'fr', 0), t=.38, trunk=(0, .78, .62), knees=(62, 52), high=.26, prior=.2, bprior=.5, bend=48, clear=(.05, .04))
# sixth round: the arm that holds is not where a knee is (the rig turns a knee out of the way of an arm: both backside grabs of the back hand had it crossed over)
P3('indy', 'bk', trunk=(-.02, .88, .47), chest=(.45, -.30, .84), knees=(96, 62), nose=(.72, .10, -.68), deck=(.20, .93, .32), high=.34, over=.06, prior=.3, spread=.6, clear=(.06, .05))
P3('tail', 'bk', trunk=(-.12, .90, .42), chest=(-.22, -.18, .94), knees=(94, 54), thighf=(.40, .02, .90), thighb=(-.05, .20, .95), nose=(.93, .22, -.28), deck=(-.15, .90, .40), high=.28, prior=.25, clear=(.06, .05), kw=8)
P3('method', 'fr', trunk=(-.22, .97, -.05), chest=(-.50, .18, -.85), knees=(58, 54), thighf=(-.25, -.92, -.30), thighb=(.12, -.96, -.25), nose=(-.92, .30, .22), deck=(-.12, .30, -.95), high=.10, bend=66, feet=-.14, prior=.25, spread=.45)
# fourth pass: frontside on the way down he is over his feet and not in a chair behind the board (judges 4: "1.00-1.35 a sack of shirt with the board hidden")
for g_, ch_, kn_ in (('indy', (-.90, -.10, -.42), (70, 60)), ('stale', (-.90, .0, -.42), (70, 62)), ('melon', (-.88, .0, -.47), (64, 58)), ('tail', (-.92, -.05, -.38), (76, 54))):
    GOAL[(g_, 'fr', 'out')] = dict(k0=k0_(g_, 'fr', 2), t=1.20, trunk=(.0, .92, .40), chest=ch_, knees=kn_, deck=(-.05, .74, .67), feet=-.30, high=.26, prior=.08, bprior=.1, bend=44, clear=(.06, .05))
# to fakie ("should not be shown yet"): the backside bodies, seen from the side he faces there (along the coping instead of out of the wall)
P3('method', 'fk', k0=dict(K['method'][1]), trunk=(-.12, .97, .06), chest=(.88, .15, -.15), knees=(60, 56), thighf=(.5, -.80, -.32), thighb=(.36, -.90, .25), deck=(.78, .38, .50), nose=(-.30, .55, -.78), high=.10, bend=64, prior=.06, kw=8)
P3('stale', 'fk', k0=dict(K['stale bk'][1]), trunk=(.18, .97, .16), chest=(.90, .0, .42), knees=(94, 62), thighf=(.83, -.05, -.55), thighb=(.92, .02, .38), deck=(.36, .86, .36), nose=(.20, .34, -.90), high=.24, prior=.08, clear=(.06, .05), spread=.6, kw=8)
P3('tail', 'fk', k0=dict(K['tail bk'][1]), trunk=(.36, .92, .14), chest=(.92, -.18, .30), knees=(94, 54), thighf=(.90, .05, -.42), thighb=(.95, .20, .05), deck=(.36, .92, .16), nose=(-.22, .24, -.94), high=.28, prior=.1, clear=(.06, .05), kw=8)
D = {}
def dump(side):
    if side not in D: D[side] = json.load(open('%s_%s.json' % (STEM, side)))
    return D[side]
def seg(p, q, a, b, n=4): return min(float(np.linalg.norm(p + (q-p)*i/n - (a + (b-a)*j/n))) for i in range(n+1) for j in range(n+1))
def clear(J, qc):
    side = qr(qc, (1, 0, 0)); uc = J['UpperChest'] + qr(qc, (0, 1.37 - m.R['UpperChest'][1], .04 - m.R['UpperChest'][2])); rb = J['Chest']*.5 + J['UpperChest']*.5 + qr(qc, (0, 0, .03)); a = b = 9
    for L in ('Left', 'Right'):
        t0 = J[L+'UpperLeg']*.6 + J[L+'LowerLeg']*.4; t1 = J[L+'LowerLeg']
        a = min(a, seg(uc - side*.075, uc + side*.075, t0, t1) - .162); b = min(b, seg(rb - side*.06, rb + side*.06, t0, t1) - .165)
    sh = min(seg(J['LeftUpperLeg']*.5+J['LeftLowerLeg']*.5, J['LeftLowerLeg'], J['RightUpperLeg']*.5+J['RightLowerLeg']*.5, J['RightLowerLeg']) - .13, 9)
    return a, b, sh
def limits(J, go):
    """what no body may have, wherever the bounce and the springs have him: shins through each other, a shin on the deck, a knee of which it is not said where it is, the chest in the thighs"""
    c = 0
    for S in ('Left', 'Right'):
        shin = unit(J[S + 'LowerLeg'] - J[S + 'Foot']); e = math.degrees(bp.ang(shin, J['deckup'])); c += (max(0, e - 40)/5)**2 + (max(0, .50 - J[S + 'Pole'])/.10)**2 + (max(0, 40 - J[S + 'Knee'])/5)**2
    sh = seg(J['LeftLowerLeg'], J['LeftLowerLeg']*.2 + J['LeftFoot']*.8, J['RightLowerLeg'], J['RightLowerLeg']*.2 + J['RightFoot']*.8, 6) - .12; c += 3000*max(0, .02 - sh)**2
    # (the arm that holds is not where a knee is: the rig would turn the knee out of its way)
    H = 'LR'[J['hand']] if 'hand' in J else None
    if H:
        A_ = {'L': 'Left', 'R': 'Right'}[H]; ua, el, ha = J[A_ + 'UpperArm'], J[A_ + 'LowerArm'], J[A_ + 'Hand']
        for S in ('Left', 'Right'):
            h_, k_, f_ = J[S + 'UpperLeg'], J[S + 'LowerLeg'], J[S + 'Foot']
            d = min(seg(ua*.5 + el*.5, el, h_*.5 + k_*.5, k_), seg(el, el*.3 + ha*.7, h_*.4 + k_*.6, k_), seg(el, el*.3 + ha*.7, k_, k_*.4 + f_*.6)); c += 2500*max(0, .125 - d)**2
    a, b, th = clear(J, J['qcw']); cl = go.get('clear', (.035, .03)); c += 2000*max(0, cl[0] - .02 - a)**2 + 2000*max(0, cl[1] - .02 - b)**2 + 2500*max(0, -th)**2
    return c
def unit(v): v = np.array(v, float); return v/np.linalg.norm(v)
def evaluate(x, case, full=False):
    g, side, ph = case; go = GOAL[case]; v = dump(side)[g + ' 0']['frames']; f = min(v, key=lambda f: abs(f['t'] - go.get('t', TIME[ph]))); T = v[-1]['t']
    P = dict(go['k0']); P.update(hips=tuple(x[:3]), hr=tuple(x[3:6]), cr=tuple(x[6:9]), board=tuple(x[9:12]), boff=tuple(x[12:15]), ku=tuple(x[15:17]))
    J = bp.still(f, T, side, P, g); c = 0; notes = {}
    tr = unit(J['Neck'] - J['Hips']); ch = qr(J['qcw'], (0, 0, 1)); hipf = qr(J['qhw'], (0, 0, 1)); hu = qr(J['qhw'], (0, 1, 0)); cu = qr(J['qcw'], (0, 1, 0))
    deg = lambda a, b: math.degrees(bp.ang(a, b))
    c += 500*max(0, J['need'] - .97)**2 + 4000*max(0, J['left'] - .945)**2
    if 'trunk' in go: e = deg(tr, unit(go['trunk'])); c += (max(0, e - 5)/8)**2; notes['trunk'] = e
    if 'chest' in go: e = deg(ch, unit(go['chest'])); c += .7*(max(0, e - 10)/12)**2; notes['chest'] = e
    if 'deck' in go: e = deg(J['deckup'], unit(go['deck'])); c += (max(0, e - 4)/8)**2; notes['deck'] = e
    if 'nose' in go: e = deg(J['nose'], unit(go['nose'])); c += (max(0, e - 4)/9)**2; notes['nose'] = e
    for S, kk in (('Left', 0), ('Right', 1)):
        if 'knees' in go: c += ((J[S + 'Knee'] - go['knees'][kk])/go.get('kw', 9 if ph != 'peak' else 6))**2
        th = unit(J[S + 'LowerLeg'] - J[S + 'UpperLeg'])
        tg = go.get('thigh' + 'fb'[kk])
        if tg is not None: e = deg(th, unit(tg)); c += .6*(max(0, e - 12)/12)**2; notes['th' + 'fb'[kk]] = e
        c += (max(0, .55 - J[S + 'Pole'])/.10)**2; notes['po' + 'fb'[kk]] = round(J[S + 'Pole'], 2)
        # an ankle: the shin no further than so much from upright on the deck
        shin = unit(J[S + 'LowerLeg'] - J[S + 'Foot']); e = deg(shin, J['deckup']); c += (max(0, e - 38)/6)**2; notes['ank' + 'fb'[kk]] = e
        # a thigh: bent at the hip no further than 125, spread no further than 60
        e = deg(th, -hu); c += (max(0, e - 122)/6)**2
        kn_side = float(np.dot(th, qr(J['qhw'], (1, 0, 0))))*(1 if S == 'Left' else -1); c += (max(0, -.18 - kn_side)/.08)**2 + (max(0, kn_side - go.get('spread', .58))/.08)**2; notes['sp' + 'fb'[kk]] = round(kn_side, 2)
    e = deg(cu, hu); c += (max(0, e - go.get('bend', 55))/6)**2; notes['bent'] = e
    tw = deg(ch - cu*np.dot(ch, cu), hipf - cu*np.dot(hipf, cu)); c += (max(0, tw - go.get('twist', 48))/6)**2; notes['twist'] = tw
    a, b, sh = clear(J, J['qcw']); cl = go.get('clear', (.035, .03)); c += 3000*max(0, cl[0] - a)**2 + 3000*max(0, cl[1] - b)**2; notes['clear'] = (round(a, 3), round(b, 3)); c += 2500*max(0, .0 - sh)**2
    hb = qr(m.qi(J['qbl']), J['hipsl']); c += (max(0, go.get('high', .30) - hb[1])/.03)**2; notes['hb'] = np.round(hb, 2)
    if 'over' in go: c += (max(0, abs(hb[2] - go['over']) - .06)/.05)**2
    if 'feet' in go: e = float(((J['LeftFoot'] + J['RightFoot'])/2 - J['Hips'])[1]); c += (max(0, abs(e - go['feet']) - .04)/.05)**2; notes['feet'] = round(e, 2)
    # (the shape holds the hand's elbow off the body; the palm's shoulder not over the top of the other)
    c += go.get('prior', .12)*float(np.sum(((x - go['x0'])/SC)**2)) + (go.get('bprior', 0))*float(np.sum(((x[9:12] - go['x0'][9:12])/np.array([6, 8, 8]))**2))
    c += .25*float(np.sum((np.array(x[12:15])/.16)**2))
    if ph == 'peak':
        c += limits(J, go)
        for d in ((0, -.09, -.06), (0, .07, .08)):
            P2 = dict(P); P2['hips'] = tuple(np.array(P['hips']) + d); c += .6*limits(bp.still(f, T, side, P2, g), go)
        nm = g + ' ' + side if g + ' ' + side in K else g
        for other, w_, t_ in ((0, .50, .53), (0, .78, .70), (2, .5, 1.17)):
            Q = m.mix(K[nm][other], P, w_); Q['boff'] = bp.led_round([K[nm][other], P, P], (w_, 0), Q); f2 = min(v, key=lambda f: abs(f['t'] - t_)); c += .5*limits(bp.still(f2, T, side, Q, g), go)
    return (c, notes, J, P) if full else c
SC = np.array([.12, .10, .12, 18, 20, 18, 18, 22, 22, 9, 12, 12, .10, .10, .10, .35, .35])
def fit(case, n=2400, seed=3, starts=2):
    go = GOAL[case]; k0 = go['k0']; go['x0'] = np.array(list(k0['hips']) + list(k0['hr']) + list(k0['cr']) + list(k0['board']) + list(k0.get('boff', (0, 0, 0))) + list(k0.get('ku', (0, 0))), float); best = (1e9, None); N = 17
    for s in range(starts):
        rng = np.random.default_rng(seed + s); mean = np.zeros(N) + (rng.normal(size=N)*.5 if s else 0); sig = .6; lam = 16; mu = 8; w = np.log(mu + .5) - np.log(np.arange(1, mu + 1)); w /= w.sum(); mueff = 1/np.sum(w**2)
        cc = (4 + mueff/N)/(N + 4 + 2*mueff/N); cs = (mueff + 2)/(N + mueff + 5); c1 = 2/((N + 1.3)**2 + mueff); cmu = min(1 - c1, 2*(mueff - 2 + 1/mueff)/((N + 2)**2 + mueff)); damps = 1 + 2*max(0, math.sqrt((mueff - 1)/(N + 1)) - 1) + cs
        pc = np.zeros(N); ps = np.zeros(N); C = np.eye(N); chiN = math.sqrt(N)*(1 - 1/(4*N) + 1/(21*N*N))
        for it in range(n//lam//starts):
            d, B = np.linalg.eigh(C); d = np.sqrt(np.maximum(d, 1e-12)); Z = rng.normal(size=(lam, N)); Y = (Z*d) @ B.T; X = mean + sig*Y
            f = np.array([evaluate(go['x0'] + x*SC, case) for x in X]); o = np.argsort(f)
            if f[o[0]] < best[0]: best = (f[o[0]], go['x0'] + X[o[0]]*SC)
            yw = w @ Y[o[:mu]]; mean = mean + sig*yw; ps = (1 - cs)*ps + math.sqrt(cs*(2 - cs)*mueff)*(B @ ((B.T @ yw)/d)); hs = np.linalg.norm(ps)/math.sqrt(1 - (1 - cs)**(2*(it + 1)))/chiN < 1.4 + 2/(N + 1)
            pc = (1 - cc)*pc + hs*math.sqrt(cc*(2 - cc)*mueff)*yw; C = (1 - c1 - cmu)*C + c1*np.outer(pc, pc) + cmu*(Y[o[:mu]].T*w) @ Y[o[:mu]]; sig *= math.exp((cs/damps)*(np.linalg.norm(ps)/chiN - 1))
    return best[1]
def line(P, extra=('arm',)):
    r = lambda v, d: '(' + ', '.join(('%.'+str(d)+'f') % z for z in v) + ')'
    return "dict(hips=%s, hr=%s, cr=%s, hd=%s, board=%s, boff=%s, arm=%s%s)" % (r(P['hips'], 2), r(P['hr'], 0), r(P['cr'], 0), P['hd'], r(P['board'], 0), r(P['boff'], 2), P['arm'], (', kn=%s' % (P['kn'],) if 'kn' in P else '') + ', ku=(%.2f, %.2f)' % tuple(P['ku']))
SHOW = []
if __name__ == '__main__':
    path = os.environ.get('FIT', 'fit.json'); keep = json.load(open(path)) if os.path.exists(path) else {}
    for a in sys.argv[1:]:
        q = a.split('.'); cases = [c for c in GOAL if (q[0] in ('all', c[0])) and (len(q) < 2 or q[1] in ('all', c[1])) and (len(q) < 3 or q[2] == c[2])]
        for case in cases:
            x = fit(case, int(os.environ.get('N', 1500))); c, nt, J, P = evaluate(x, case, True)
            print('%-18s cost %.2f knees %.0f %.0f need %.2f left %.2f  %s' % ('.'.join(case), c, J['LeftKnee'], J['RightKnee'], J['need'], J['left'], {k: (round(v) if isinstance(v, float) else str(v)) for k, v in nt.items()})); keep['.'.join(case)] = line(P); sys.stdout.flush()
            SHOW.append(('.'.join(case), J))
    json.dump(keep, open(path, 'w'), indent=0)
    if os.environ.get('JPG'):
        for nm, J in SHOW: J.update(lp=0)
        # one row per case: the two cameras
        from PIL import Image
        bp.draw([(nm, [J]) for nm, J in SHOW], '/tmp/x.jpg' if False else os.environ['JPG'], 150, 250, 300, 1)
        im = Image.open(os.environ['JPG']); n = len(SHOW); out = Image.new('RGB', (250*min(n, 9), 600*((n + 8)//9)))
        for i in range(n): out.paste(im.crop((0, i*600, 250, (i + 1)*600)), (250*(i % 9), 600*(i//9)))
        out.save(os.environ['JPG'], quality=90)
