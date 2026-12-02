#!/usr/bin/env python3
"""What is red in t26, per throw of the lab's dice: rates.py LAB.json ... [--list OUT.txt]  (one line a limit: how many falls of how many are over it, and
which; with --list every one of them with its throw, so that it can be thrown again: T26_THROW=K)"""
import json, re, sys
files = sys.argv[1:]
out = None
if '--list' in files:
    i = files.index('--list'); out = files[i + 1]; del files[i:i + 2]
L = [json.load(open(f)) for f in files]
T, A, now = {}, [], ''
def put(k, m, v):
    T.setdefault(k, []).append((m['name'], v))
    A.append((now, m['name'], k, v))
n = 0
for now, a in zip([f.split('/')[-1][:-5] for f in files], L):
    F = [m for m in a if m['fell'] and not m.get('walked')]
    n += len(F)
    for m in F:
        if m['flag_air'] > .10: put('flag', m, round(m['flag_air'], 2))
        if m['flag_lie'] > .17: put('flag sliding', m, round(m['flag_lie'], 2))
        if m['twitch'] > 1: put('twitch', m, (m['twitch_who'], round(m['twitch'], 1)))
        if m['knee'] < -3: put('knee', m, m['knee'])
        if m['snap'] > 20: put('snap', m, m['snap'])
        if m['apart'] > .02: put('apart', m, m['apart'])
        if m['deep'] > .02: put('deep', m, (m['deep_who'], round(m['deep'], 3), round(m['deep_t'], 2), round(m['rest_t'], 2)))
        if m['deep_rise'] > .02: put('deep rising', m, (m['deep_rise_who'], round(m['deep_rise'], 3)))
        if m['head_v'] >= 5.5: put('head', m, round(m['head_v'], 1))
        if m['split'] > 60 or m['split_rest'] > 50: put('split', m, round(m['split']))
        if m['rattle'] > .12: put('rattle', m, round(m['rattle'], 2))
        if m['settle'] > 1: put('settle', m, round(m['settle'], 2))
        # (who is not hurt gets up out of the slide: the test says why)
        if m['rise_t'] >= 0 and not (.3 if m.get('hard', 9) > 4.8 else 0) <= m['lie'] <= 1.6: put('lie', m, round(m['lie'], 2))
        if m.get('leg_up', 0) > .27: put('a leg stands up', m, (round(m['leg_up'], 2), m['leg_up_at']))
        if m.get('leg_stiff', 0) > .17: put('a foot in the air, still', m, (round(m['leg_stiff'], 2), m['leg_stiff_at']))
        if m.get('upside', 0) > .20: put('on his hands, legs up', m, (round(m['upside'], 2), m['upside_at']))
        if m['rise_t'] >= 0 and m['rise_quick'] > 215: put('quick', m, (round(m['rise_quick']), m.get('quick_at')))
        if m['posed'] > .32 + 1 / 60 + .001: put('posed', m, round(m['posed'], 2))
        if m['flip'] > 18: put('flip', m, round(m['flip']))
        if m['dead'] > .35: put('dead', m, round(m['dead'], 2))
        if not m['rested'] and m['kind'] != 'transition': put('never rests', m, '')
        if m.get('back', 0) > 1.5 and not m['blocked']: put('back', m, round(m['back'], 1))
        if m.get('faces', 0) > 45 and not m['blocked'] and not m.get('tight'): put('faces', m, round(m['faces']))
        if m['parked'] and not m.get('hops'): put('parked', m, '')
        if m['board_hangs'] > .2 or m.get('board_edge'): put('board', m, '')
        if m['kind'] in ('flat', 'flip', 'slow', 'ground', 'drop') and 'hand_high' in m and (m['hand_high'] >= .3 or m['foot_high'] >= .35): put('lies low', m, (round(m['hand_high'], 2), round(m['foot_high'], 2)))
        if m.get('start_p', 0) > .03: put('start p', m, round(m['start_p'], 3))
        if 'hard' in m['first'] and ('slam_late' not in m or abs(m['slam_late']) > 1 / 60 + .002): put('slam', m, m.get('slam_late'))
        if 'hard' in m['first'] and ('contact_late' not in m or abs(m['contact_late']) > 2.5 / 120 or not .5 <= m.get('contact_v', 1) <= 2): put('contact', m, (m.get('contact_late'), m.get('contact_v')))
        if m['kind'] in ('flat', 'flip') and m['v0'] >= 5.5 and not .7 <= m['dist'] / (m['v0'] ** 2 / (2 * .55 * 9.81)) <= 1.3: put('distance', m, round(m['dist'] / (m['v0'] ** 2 / (2 * .55 * 9.81)), 2))
    for m in a:
        g = m.get('got_up')
        if g and m.get('rise_t', -1) >= 0:
            if g['squat']: put('getting up: a squat', m, (g['squat'], g['squat_at']))
            if 0 <= g['fore'] < .26: put('getting up: feet side by side', m, round(g['fore'], 2))
            if g['hand'] >= 0 and g['upright'] >= 0 and g['upright'] - g['hand'] > .901: put('getting up: slow from the hand', m, round(g['upright'] - g['hand'], 2))
            if g['knee_off'] > 25: put('getting up: knee off its foot', m, (round(g['knee_off']), g['knee_who']))
            if g['lean'] > .4: put('getting up: trunk off the foot', m, round(g['lean'], 2))
            if g['held'] > .25: put('getting up: held', m, round(g['held'], 2))
        if m.get('plank', 0) > 1.25: put('like a plank', m, round(m['plank'], 2))
        if m.get('board_in', 0) > 3: put('board in him', m, (m['board_in_who'], m['board_in'], round(m['board_in_d'], 3)))
        if m.get('hover', 0) > 12: put('palms', m, m['hover'])
        if m.get('told_wrong'): put('told', m, m['told_wrong'][0])
        if 'board_hard' in m.get('first', {}) and 'board_late' in m and abs(m['board_late']) > 2 / 60 + .002: put('board heard', m, round(m['board_late'], 3))
        if m.get('walked') and 'off' in m:
            o = m['off']
            if o['low'] <= .55 or o['up'] <= .70 or o['slip'] > .012 or o['short'] > .02 or o['turn'] > 40: put('steps off', m, {k: (round(o[k], 3)) for k in ('low', 'up', 'slip', 'short', 'turn')})
        if m.get('hops'):
            h = m['hop']
            if h['p'] > (.10 if h['who'].endswith(('Foot', 'Toes', 'LowerLeg')) else .06) or h['turn'] > 40 or h['walk_turn'] > 40 or h['board'] > .08 or h['board_turn'] > 8 or h['short'] > .03:
                put('hop', m, (round(h['p'], 3), h['who'], round(h['turn']), round(h['walk_turn']), round(h['short'], 3), round(h['board'], 2)))
med = lambda v: sorted(v)[len(v) // 2] if v else -1
for f, a in zip(files, L):
    F = [m for m in a if m['fell'] and not m.get('walked')]
    fast = [m for m in F if (m['kind'] == 'hung' or m['why'] == 'Went over the nose') and m['kind'] != 'down' and m['v0'] > 6.6]
    al = [m for m in F if m['v0'] > 6.6]; fb = [m for m in F if m['v0'] > 5.5 and m['kind'] in ('flat', 'flip', 'hung')]
    s = lambda L, g: sum(map(bool, map(g, L))) / max(1, len(L))
    print('%-28s spun %.0f (250) over %.2f (.6) tall %.2f (.5) head<3 %.2f (.9) board %.2f (.8) face %.2f (.9) %.2f (.95) %.2f (.95) hops %d rise %d down %.2f' % (f.split('/')[-1], med([m['spun'] for m in fast]), s(fast, lambda m: m['over'] > .1), s(al, lambda m: m['foot_up'] > .35), s(F, lambda m: m['head_v'] < 3), s(fb, lambda m: m['board_went'] > 1), s(F, lambda m: m['face'] <= .1), s(F, lambda m: m['face'] <= .2), s(F, lambda m: m['face_rest'] <= .3), sum(bool(m.get('hops')) for m in a), sum(m['rise_t'] >= 0 for m in F), med([m['down_t'] for m in a])))
bad = len({(a[0], a[1]) for a in A})
G = [m['got_up'] for a in L for m in a if 'got_up' in m and m.get('rise_t', -1) >= 0]
if G: print('%d get up: last hand to upright, median %.2f s; one foot before the other as the hips pass 0.45 m, median %.2f m; like a plank for over half a second %d of %d' % (len(G), med([g['upright'] - g['hand'] for g in G if g['hand'] >= 0 and g['upright'] >= 0]), med([g['fore'] for g in G if g['fore'] >= 0]), sum(m.get('plank', 0) > .5 for a in L for m in a), sum('plank' in m for a in L for m in a)))
print('%d falls; over a limit: %d (%.1f %%), of them not only for the board in him: %d; limits passed: %d' % (n, bad, 100 * bad / max(1, n), len({(a[0], a[1]) for a in A if a[2] != 'board in him'}), len(A)))
if out:
    with open(out, 'w') as f:
        for a in A: f.write('%-16s %-20s %-30s %s\n' % a)
for k, v in sorted(T.items(), key=lambda t: -len(t[1])): print('  %-30s %d  %s' % (k, len(v), v[:9]))
